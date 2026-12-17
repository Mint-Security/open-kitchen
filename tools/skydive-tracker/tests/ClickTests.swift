import AppKit
import ApplicationServices

@main struct ClickTests {
  @MainActor static func main() throws {
    var deliveries = ClickDeliveries()
    let duplicated = [100, 100, 100, 200, 200, 200].filter {
      deliveries.accept(sender: 11, target: 22, timestamp: UInt64($0), number: 0)
    }
    precondition(duplicated == [100, 200])
    precondition(!deliveries.accept(sender: 11, target: 22, timestamp: 100, number: 0))
    precondition(deliveries.accept(sender: 11, target: 22, timestamp: 201, number: 0))
    precondition(deliveries.accept(sender: 11, target: 22, timestamp: 201, number: 1))
    precondition(deliveries.accept(sender: 11, target: 23, timestamp: 201, number: 1))
    precondition(deliveries.accept(sender: 12, target: 23, timestamp: 201, number: 1))
    let labels = ObservedClick.self
    precondition(labels.shortLabel("   \n  ") == nil)
    precondition(labels.shortLabel(" Use   compact\nlayout  ") == "Use compact layout")
    precondition(labels.shortLabel("https://example.org/private") == nil)
    precondition(labels.shortLabel("name@example.org") == nil)
    precondition(labels.shortLabel(String(repeating: "b", count: 100))?.count == 64)
    precondition(labels.roles["AXTextField"] == nil && labels.roles["AXStaticText"] == nil)
    precondition(labels.roles["AXButton"] == "Button" && labels.roles["AXLink"] == "Link")
    precondition(!labels.skydive(nil))
    precondition(!labels.skydive(NSRunningApplication.current))
    func date(_ seconds: Double) -> Date { Date(timeIntervalSince1970: seconds) }
    var window = ClickWindow()
    window.note(date(12), now: date(100))
    window.note(date(110), now: date(100))
    precondition(window.seconds(at: date(100)) == 0)
    window.note(date(99.9), now: date(100))
    precondition(window.seconds(at: date(100)) == 60)
    window.note(date(120), now: date(120))
    window.note(date(110), now: date(150))
    precondition(window.seconds(at: date(179.999)) == 1)
    precondition(window.seconds(at: date(180)) == 0)

    let base = Entry(
      database: URL(fileURLWithPath: "/a"), taskID: 1, title: nil, status: "done", start: 100,
      end: 109, activated: true)
    let next = Entry(
      database: base.database, taskID: 2, title: nil, status: "done", start: 104, end: nil,
      hidden: true)
    let newTask = Entry(
      database: base.database, taskID: 3, title: nil, status: "done", start: 111, end: 116,
      activated: true)
    let other = Entry(
      database: URL(fileURLWithPath: "/b"), taskID: 1, title: nil, status: "done", start: 100,
      end: 102, activated: true)
    var log = RequestClicks()
    func add(_ t: Double) {
      log.append(ObservedClick(time: date(t), app: "Preview", kind: "Button", label: "Zoom in"))
    }
    for t in [99, 100.03, 104.05, 111.25, 185] { add(t) }
    var snapshot = Snapshot(entries: [TaskHistory(first: base), TaskHistory(first: newTask)])
    precondition(log.grouped(in: snapshot)[base.requestID]?.count == 2)
    snapshot.entries[0].additional.append(next)
    let matches = log.grouped(in: snapshot)
    precondition(matches[base.requestID]?.count == 1 && matches[next.requestID]?.count == 1)
    precondition(matches[newTask.requestID]?.count == 1)
    snapshot.entries.append(TaskHistory(first: other))
    precondition(log.grouped(in: snapshot)[base.requestID] == nil)
    for t in 0...100 { add(Double(t)) }
    precondition(log.clicks.count == 100 && log.clicks.first?.time == date(1))
    print(
      "Passed duplicate delivery, rapid clicks, click timing, follow-up matching, ambiguous stores, source filtering, labels and memory limits."
    )
  }
}
