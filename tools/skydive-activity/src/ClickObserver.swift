import AppKit
import ApplicationServices

struct ObservedClick: Identifiable {
  let id = UUID()
  let time: Date
  let app: String
  let kind: String
  let label: String?

  static let roles = [
    "AXLink": "Link", "AXButton": "Button", "AXRadioButton": "Radio button",
    "AXCheckBox": "Checkbox", "AXPopUpButton": "Menu", "AXSwitch": "Switch",
    "AXTab": "Tab", "AXMenuItem": "Menu item",
  ]
  static func shortLabel(_ text: String?) -> String? {
    guard let text else { return nil }
    let s = text.split(whereSeparator: { $0.isWhitespace }).joined(separator: " ")
    guard !s.isEmpty, !s.contains("://"), !s.contains("@") else { return nil }
    return s.count > 64 ? String(s.prefix(63)) + "…" : s
  }

  static func skydive(_ app: NSRunningApplication?) -> Bool {
    guard let app, !app.isTerminated, let path = app.executableURL?.path else { return false }
    switch app.bundleIdentifier {
    case "com.openai.sky.dive": return path.hasSuffix("/Skydive.app/Contents/MacOS/Skydive")
    case "com.openai.sky.dive.agent":
      return path.hasSuffix(
        "/Skydive.app/Contents/SharedSupport/SkydiveHelper.app/Contents/MacOS/SkydiveHelper")
    default: return false
    }
  }
}

private func attribute(_ e: AXUIElement, _ key: String) -> CFTypeRef? {
  var result: CFTypeRef?
  AXUIElementCopyAttributeValue(e, key as CFString, &result)
  return result
}

private func element(_ e: AXUIElement, _ key: String) -> AXUIElement? {
  guard let v = attribute(e, key), CFGetTypeID(v) == AXUIElementGetTypeID() else { return nil }
  return (v as! AXUIElement)
}

private func role(_ e: AXUIElement) -> String {
  attribute(e, "AXRole") as? String ?? ""
}

extension ObservedClick {
  static func lookup(pid: pid_t, name: String, point: CGPoint, at time: Date) -> Self {
    func result(_ kind: String, _ label: String? = nil) -> Self {
      Self(time: time, app: name, kind: kind, label: label)
    }
    let root = AXUIElementCreateApplication(pid)
    AXUIElementSetMessagingTimeout(root, 0.12)
    var hit: AXUIElement?
    guard AXUIElementCopyElementAtPosition(root, Float(point.x), Float(point.y), &hit) == .success,
      var node = hit
    else { return result("Click") }
    for _ in 0..<10 {
      var owner: pid_t = 0
      guard AXUIElementGetPid(node, &owner) == .success, owner == pid else { break }
      let r = role(node)
      if ["AXTextArea", "AXTextField", "AXComboBox", "AXSecureTextField", "AXSearchField"].contains(
        r)
      {
        return result("Input field")
      }
      if let kind = roles[r] {
        let label = shortLabel(
          attribute(node, "AXTitle") as? String ?? attribute(node, "AXDescription") as? String)
        return result(kind, label)
      }
      guard !["AXWindow", "AXApplication", "AXWebArea"].contains(r),
        let parent = element(node, "AXParent")
      else { break }
      node = parent
    }
    return result("Click")
  }
}

// A single mouse-down can arrive more than once. Preserve distinct rapid clicks.
struct ClickDeliveries {
  private struct Key: Equatable {
    let sender: pid_t
    let target: pid_t
    let timestamp: UInt64
    let number: Int64
  }
  private var recent = [Key]()

  mutating func accept(sender: pid_t, target: pid_t, timestamp: UInt64, number: Int64) -> Bool {
    guard timestamp > 0 else { return true }
    let key = Key(sender: sender, target: target, timestamp: timestamp, number: number)
    guard !recent.contains(key) else { return false }
    recent.append(key)
    if recent.count > 32 { recent.removeFirst() }
    return true
  }
}

// Skydive can post directly to a destination PID. Listen only during a live request window.
private func onClick(
  _ proxy: CGEventTapProxy, _ type: CGEventType, _ event: CGEvent,
  _ context: UnsafeMutableRawPointer?
) -> Unmanaged<CGEvent>? {
  guard type == .leftMouseDown, let context else { return nil }
  let pid = pid_t(clamping: event.getIntegerValueField(.eventSourceUnixProcessID))
  guard pid > 0, ObservedClick.skydive(NSRunningApplication(processIdentifier: pid)) else {
    return nil
  }
  let route = Unmanaged<ClickWatch.Route>.fromOpaque(context).takeUnretainedValue()
  guard let watch = route.watch else { return nil }
  let now = Date()
  guard now < watch.until, AXIsProcessTrusted() else { return nil }
  let target = pid_t(clamping: event.getIntegerValueField(.eventTargetUnixProcessID))
  guard target == route.pid, let app = watch.targets[target]?.app, !app.isTerminated,
    watch.deliveries.accept(
      sender: pid, target: target, timestamp: event.timestamp,
      number: event.getIntegerValueField(.mouseEventNumber))
  else { return nil }
  let point = event.location
  let name = app.localizedName ?? "Unknown app"
  watch.until = now.addingTimeInterval(ClickWindow.duration)
  watch.queue.async { [weak watch] in
    guard watch != nil, !app.isTerminated, AXIsProcessTrusted() else { return }
    let click = ObservedClick.lookup(pid: target, name: name, point: point, at: now)
    DispatchQueue.main.async { [weak watch] in watch?.received?(click) }
  }
  return nil
}

final class ClickWatch {
  fileprivate var deliveries = ClickDeliveries()

  fileprivate final class Route {
    weak var watch: ClickWatch?
    let pid: pid_t
    init(_ watch: ClickWatch, _ pid: pid_t) {
      self.watch = watch
      self.pid = pid
    }
  }

  fileprivate final class Target {
    let route: Route
    let app: NSRunningApplication
    let port: CFMachPort
    let source: CFRunLoopSource
    init(_ app: NSRunningApplication, _ port: CFMachPort, _ route: Route) {
      self.route = route
      self.app = app
      self.port = port
      source = CFMachPortCreateRunLoopSource(nil, port, 0)
      CFRunLoopAddSource(CFRunLoopGetMain(), source, .commonModes)
    }
    deinit {
      CFRunLoopRemoveSource(CFRunLoopGetMain(), source, .commonModes)
      CFMachPortInvalidate(port)
    }
  }

  fileprivate var targets = [pid_t: Target]()
  fileprivate let queue = DispatchQueue(label: "local.skydiveactivity.hit-test")
  var until = Date.distantPast
  var received: ((ObservedClick) -> Void)?
  var active: Bool { !targets.isEmpty }

  private var activation: NSObjectProtocol?

  func updateTargets() {
    if activation == nil {
      activation = NSWorkspace.shared.notificationCenter.addObserver(
        forName: NSWorkspace.didActivateApplicationNotification, object: nil, queue: .main
      ) { [weak self] _ in
        guard let self, Date() < self.until, AXIsProcessTrusted() else { return }
        self.updateTargets()
      }
    }
    targets = targets.filter {
      !$0.value.app.isTerminated && CGEvent.tapIsEnabled(tap: $0.value.port)
    }
    let front = NSWorkspace.shared.frontmostApplication
    let apps = [front].compactMap { $0 } + NSWorkspace.shared.runningApplications
    for app in apps where !app.isTerminated && (app.activationPolicy != .prohibited || app == front)
    {
      let pid = app.processIdentifier
      guard pid > 0, targets[pid] == nil, !ObservedClick.skydive(app) else { continue }
      let route = Route(self, pid)
      guard
        let port = CGEvent.tapCreateForPid(
          pid: pid, place: .tailAppendEventTap, options: .listenOnly,
          eventsOfInterest: CGEventMask(1) << CGEventType.leftMouseDown.rawValue,
          callback: onClick, userInfo: Unmanaged.passUnretained(route).toOpaque()
        )
      else { continue }
      targets[pid] = Target(app, port, route)
    }
  }

  func stop() {
    if let activation { NSWorkspace.shared.notificationCenter.removeObserver(activation) }
    activation = nil
    until = .distantPast
    targets.removeAll()
    received = nil
  }
  deinit { stop() }
}
