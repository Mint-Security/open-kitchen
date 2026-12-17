import AppKit
import UniformTypeIdentifiers

@main struct ShareTests {
  @MainActor static func main() {
    _ = NSApplication.shared
    func example(_ name: String, start: Double) -> ActivityChart {
      let entry = Entry(
        database: URL(fileURLWithPath: "/tmp/" + name), taskID: 1, title: name,
        status: "done", start: start, end: start + 120, requestPreview: "Summary " + name)
      return ActivityChart(TaskHistory(first: entry, events: [[0, 1, 2, 3], [119, 2, 3, 4]]))
    }
    let first = example("Private title", start: 10)
    let other = example("Another title", start: 10000)
    precondition(first.bins.count == 52 && first.span == 120)
    precondition(first.counts == [3, 5, 7])
    precondition(first.caption == other.caption)
    precondition(first.caption.contains("15 events, including 3 commands"))
    for site in Destination.allCases {
      let url = site.composer(first.caption)!
      let parts = URLComponents(url: url, resolvingAgainstBaseURL: false)!
      precondition(parts.scheme == "https")
      var expected = [URLQueryItem(name: "text", value: first.caption)]
      switch site {
      case .linkedIn:
        precondition(parts.host == "www.linkedin.com" && parts.path == "/feed/")
        expected.insert(URLQueryItem(name: "shareActive", value: "true"), at: 0)
      case .x:
        precondition(parts.host == "x.com" && parts.path == "/intent/tweet")
      }
      precondition(parts.queryItems == expected)
    }

    let data = first.png()!
    let image = NSBitmapImageRep(data: data)!
    precondition(image.pixelsWide == 960 && image.pixelsHigh > 500)
    precondition(data == other.png())
    precondition(first.dragImage().registeredTypeIdentifiers == [UTType.png.identifier])
    print("Sharing tests passed")
  }
}
