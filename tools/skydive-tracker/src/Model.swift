import SwiftUI

@MainActor
final class Model: ObservableObject {
  @Published var timeline = Timeline()
  var snapshot: Snapshot { timeline.snapshot }
  @Published var loading = false
  enum ActivityState: Equatable {
    case loading, available(InputStats), unavailable
  }
  @Published private(set) var activity = ActivityState.loading
  private var readingActivity = false
  private var lastRead = Date.distantPast
  let session = LiveSession()

  init() {
    session.updated = { [weak self] in self?.refresh() }
    Task { [weak self] in
      while self != nil && !Task.isCancelled {
        self?.session.tick()
        try? await Task.sleep(for: .milliseconds(500))
      }
    }
  }

  func refreshActivity(force: Bool = false) {
    guard !readingActivity, force || (activity != .unavailable && Date().timeIntervalSince(lastRead) > 4) else { return }
    readingActivity = true
    if force { activity = .loading }
    Task {
      let data = await Task.detached(priority: .utility) { try? InputStats.read() }.value
      let next = data.map(ActivityState.available) ?? .unavailable
      if next != activity { activity = next }
      lastRead = Date()
      readingActivity = false
    }
  }

  func refresh() {
    refreshActivity()
    guard !loading else { return }
    loading = true
    Task {
      let next = await Task.detached(priority: .utility) { LocalHistory.read(LocalHistory.folder) }
        .value
      if snapshot != next { timeline.update(next) }
      loading = false
    }
  }
}
