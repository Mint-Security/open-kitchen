import SwiftUI

@MainActor
final class Model: ObservableObject {
  @Published var timeline = Timeline()
  var snapshot: Snapshot { timeline.snapshot }
  @Published var loading = false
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

  func refresh() {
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
