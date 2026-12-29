import ApplicationServices
import SwiftUI

struct ClickWindow {
  static let duration: TimeInterval = 60
  private(set) var until = Date.distantPast

  mutating func note(_ signal: Date, now: Date) {
    guard signal <= now, now.timeIntervalSince(signal) < Self.duration else { return }
    until = max(until, signal.addingTimeInterval(Self.duration))
  }

  func seconds(at now: Date) -> Int {
    guard now < until, until.timeIntervalSince(now) <= Self.duration else { return 0 }
    return Int(ceil(until.timeIntervalSince(now)))
  }
}

struct RequestClicks {
  private(set) var clicks = [ObservedClick]()
  mutating func append(_ click: ObservedClick) {
    clicks.append(click)
    if clicks.count > 100 { clicks.removeFirst() }
  }

  // Recompute on database updates. A follow-up may be saved after its click.
  func grouped(in snapshot: Snapshot) -> [String: [ObservedClick]] {
    guard !clicks.isEmpty else { return [:] }
    let groups = snapshot.entries
    var result = [String: [ObservedClick]]()
    for click in clicks {
      let t = click.time.timeIntervalSince1970
      var candidates = [Entry]()
      for group in groups where group.key.created <= t {
        let requests = group.requests
        let last = requests.map { max($0.key.created, $0.end ?? $0.start) }.max() ?? 0
        let linked = group.key.created + Double(group.events.last?.first ?? 0)
        guard t <= max(last, linked) + ClickWindow.duration else { continue }
        let possible = requests.filter { entry in
          guard entry.key.created <= t, entry.start <= t else { return false }
          if entry.activated { return (entry.end ?? t) >= t }
          return t - entry.key.created < ClickWindow.duration
        }
        if let closest = possible.max(by: { ($0.start, $0.key) < ($1.start, $1.key) }) {
          candidates.append(closest)
        }
      }
      guard Set(candidates.map(\.database)).count == 1,
        let owner = candidates.max(by: { ($0.start, $0.key) < ($1.start, $1.key) })
      else { continue }
      result[owner.requestID, default: []].append(click)
    }
    return result
  }
}

private final class StoreChanges {
  private var sources = [String: DispatchSourceFileSystemObject]()
  func monitor(_ files: [URL], changed: @escaping () -> Void) {
    let paths = Set(files.flatMap { [$0.path, $0.path + "-wal"] })
    for path in sources.keys where !paths.contains(path) {
      sources.removeValue(forKey: path)?.cancel()
    }
    for path in paths where sources[path] == nil {
      let fd = open(path, O_EVTONLY | O_NOFOLLOW)
      guard fd >= 0 else { continue }
      let source = DispatchSource.makeFileSystemObjectSource(
        fileDescriptor: fd, eventMask: [.write, .rename, .delete], queue: .main)
      source.setCancelHandler { close(fd) }
      source.setEventHandler { [weak self] in
        guard let self, let current = self.sources[path] else { return }
        if !current.data.intersection([.rename, .delete]).isEmpty {
          self.sources.removeValue(forKey: path)?.cancel()
        }
        changed()
      }
      sources[path] = source
      source.activate()
    }
  }
  deinit { for source in sources.values { source.cancel() } }
}

@MainActor
final class LiveSession: ObservableObject {
  enum State: Equatable {
    case permission, paused, ready, checking, unavailable
    case live(Int)
    case blocked
    var title: String {
      switch self {
      case .permission: return "Live click labels off"
      case .checking: return "Checking clicks…"
      case .unavailable: return "Click capture waiting"
      case .paused: return "Clicks paused"
      case .ready: return "Clicks enabled"
      case .live(let seconds): return "Listening · \(seconds)s"
      case .blocked: return "Click capture blocked"
      }
    }
  }
  @Published private(set) var state = State.checking
  @Published private(set) var sessionCount: Int?
  private var historyReady: Bool?
  var detail: String {
    let count = sessionCount ?? 0
    let label = count == 1 ? "1 click" : "\(count) clicks"
    switch state {
    case .permission: return "Allow Accessibility"
    case .checking: return "Checking access"
    case .paused: return "Resume"
    case .ready: return sessionCount == nil ? "Waiting for Skydive" : "Last session · " + label
    case .live: return label + " detected"
    case .blocked: return "Check access"
    case .unavailable: return "No readable history"
    }
  }
  @Published private(set) var log = RequestClicks()
  var updated: (() -> Void)?
  private let changes = StoreChanges()
  private var window = ClickWindow()
  private var watch: ClickWatch?
  private var stores = [URL]()
  private var checking = false
  private var pending = false
  private var paused = UserDefaults.standard.bool(forKey: "pauseClickCapture")
  private var lastTargetScan = Date.distantPast
  private var enabled: Bool { !paused && AXIsProcessTrusted() }
  private func show(_ value: State) { if state != value { state = value } }

  func tick() {
    guard enabled else {
      changes.monitor([]) {}
      stores = []
      historyReady = nil
      stop()
      window = ClickWindow()
      if !paused && (!log.clicks.isEmpty || sessionCount != nil) { clear() }
      show(paused ? .paused : .permission)
      return
    }
    let files = LocalHistory.stores(in: LocalHistory.folder)
    if files != stores { historyReady = nil }
    stores = files
    if files.isEmpty { historyReady = false }
    changes.monitor(stores) { [weak self] in self?.check() }
    reconcile()
    check()
  }

  private func check() {
    guard !stores.isEmpty else { return }
    if checking {
      pending = true
      return
    }
    checking = true
    let files = stores
    Task {
      let result = await Task.detached(priority: .userInitiated) {
        let now = Date().timeIntervalSince1970
        var stamps = [Double]()
        var readable = true
        for file in files {
          do {
            if let stamp = try LocalHistory.latestSignal(
              file, now: now, window: ClickWindow.duration)
            {
              stamps.append(stamp)
            }
          } catch { readable = false }
        }
        return (readable, stamps.max())
      }.value
      checking = false
      if enabled && stores == files {
        historyReady = result.0
        if let stamp = result.1 {
          let old = window.until
          window.note(Date(timeIntervalSince1970: stamp), now: Date())
          if window.until > old && watch == nil { updated?() }
        }
        reconcile()
      }
      if pending {
        pending = false
        check()
      }
    }
  }

  private func reconcile() {
    let now = Date()
    if let watch { window.note(watch.until.addingTimeInterval(-ClickWindow.duration), now: now) }
    let seconds = window.seconds(at: now)
    guard seconds > 0 else {
      stop()
      show(historyReady.map { $0 ? .ready : .unavailable } ?? .checking)
      return
    }
    if watch == nil {
      let listener = ClickWatch()
      listener.received = { [weak self] click in
        guard let self, self.enabled else { return }
        self.sessionCount = (self.sessionCount ?? 0) + 1
        self.log.append(click)
        self.updated?()
      }
      sessionCount = nil
      watch = listener
    }
    watch?.until = window.until
    if now.timeIntervalSince(lastTargetScan) >= 0.4 {
      lastTargetScan = now
      watch?.updateTargets()
    }
    if watch?.active == true && sessionCount == nil { sessionCount = 0 }
    show(watch?.active == true ? .live(seconds) : .blocked)
  }

  private func stop() {
    watch?.stop()
    watch = nil
    lastTargetScan = .distantPast
  }
  func clear() {
    log = RequestClicks()
    sessionCount = watch?.active == true ? 0 : nil
  }
  func togglePause() {
    paused.toggle()
    UserDefaults.standard.set(paused, forKey: "pauseClickCapture")
    tick()
  }

  func settings() {
    let pane = AXIsProcessTrusted() ? "Privacy_ListenEvent" : "Privacy_Accessibility"
    if !AXIsProcessTrusted() {
      let key = kAXTrustedCheckOptionPrompt.takeUnretainedValue() as String
      _ = AXIsProcessTrustedWithOptions([key: true] as CFDictionary)
    }
    if let url = URL(string: "x-apple.systempreferences:com.apple.preference.security?" + pane) {
      NSWorkspace.shared.open(url)
    }
  }
}
