import Combine
import SwiftUI

@main struct ActivityApp: App {
  @NSApplicationDelegateAdaptor(ActivityDelegate.self) private var delegate
  init() {
    // Copies opened from different folders should share a single menu bar item.
    let me = NSRunningApplication.current
    if let id = Bundle.main.bundleIdentifier,
      let older = NSRunningApplication.runningApplications(withBundleIdentifier: id).first(where: {
        ($0.launchDate ?? .distantPast, $0.processIdentifier) < (
          me.launchDate ?? .distantPast, me.processIdentifier
        )
      })
    {
      older.activate(options: [])
      exit(0)
    }
  }

  var body: some Scene {
    WindowGroup("Skydive Activity", id: "activity") {
      Widget(model: delegate.model)
        .onAppear { NSApp.activate(ignoringOtherApps: true) }
    }
    .defaultSize(width: 620, height: 560)
    .windowResizability(.contentSize)
    .windowStyle(.hiddenTitleBar)
    .defaultPosition(.center)
  }
}

@MainActor
final class ActivityDelegate: NSObject, NSApplicationDelegate {
  let model = Model()
  private var item: NSStatusItem?
  private var icon: AnyCancellable?
  private let popover = NSPopover()

  func applicationShouldTerminateAfterLastWindowClosed(_ sender: NSApplication) -> Bool { false }

  func applicationDidFinishLaunching(_ notification: Notification) {
    let item = NSStatusBar.system.statusItem(withLength: NSStatusItem.squareLength)
    self.item = item
    guard let button = item.button else { return }
    button.target = self
    button.action = #selector(click(_:))
    button.sendAction(on: [.leftMouseUp, .rightMouseUp])
    button.toolTip = "Skydive Activity · Right-click to quit"
    icon = model.session.$state.map { state in
      if case .live = state { return true }
      return false
    }.removeDuplicates().sink { [weak button] live in
      let image = NSImage(
        systemSymbolName: live ? "cursorarrow.click" : "waveform.path.ecg",
        accessibilityDescription: live ? "Skydive clicks live" : "Skydive Activity")
      image?.isTemplate = true
      button?.image = image
    }
    popover.behavior = .transient
  }

  @objc private func click(_ button: NSStatusBarButton) {
    let event = NSApp.currentEvent
    if event?.type == .rightMouseUp || event?.modifierFlags.contains(.control) == true {
      popover.close()
      let menu = NSMenu()
      menu.addItem(
        withTitle: "Quit Skydive Activity",
        action: #selector(NSApplication.terminate(_:)), keyEquivalent: "q"
      ).target = NSApp
      menu.popUp(
        positioning: nil, at: NSPoint(x: button.bounds.minX, y: button.bounds.minY), in: button)
    } else if popover.isShown {
      popover.close()
    } else {
      let content = NSHostingController(rootView: Widget(model: model, isPopover: true))
      content.sizingOptions = [.preferredContentSize]
      popover.contentViewController = content
      popover.show(relativeTo: button.bounds, of: button, preferredEdge: .minY)
    }
  }
}
