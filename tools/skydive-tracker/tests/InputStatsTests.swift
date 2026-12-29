import Foundation
import SQLite3

@main struct InputStatsTests {
  static func main() throws {
    guard let path = realpath(FileManager.default.temporaryDirectory.path, nil) else { fatalError("Missing temp folder") }
    defer { free(path) }
    let dir = URL(fileURLWithPath: String(cString: path))
      .appendingPathComponent(UUID().uuidString)
    try FileManager.default.createDirectory(at: dir, withIntermediateDirectories: true)
    defer { try? FileManager.default.removeItem(at: dir) }
    let file = dir.appendingPathComponent("activity.sqlite3")
    precondition((try? InputStats.read(file)) == nil)
    precondition(!FileManager.default.fileExists(atPath: file.path))
    var db: OpaquePointer?
    precondition(sqlite3_open(file.path, &db) == SQLITE_OK)
    defer { sqlite3_close(db) }
    func exec(_ query: String) { precondition(sqlite3_exec(db, query, nil, nil, nil) == SQLITE_OK) }
    precondition((try? InputStats.read(file)) == nil)
    exec("""
      CREATE TABLE activity(local_hour TEXT, metric TEXT, total REAL, PRIMARY KEY(local_hour,metric)) WITHOUT ROWID;
      INSERT INTO activity VALUES
      ('2025-05-12T00','clicks',11),('2025-05-12T00','millimeters',847.7),
      ('2025-05-12T00','activeSeconds',9.25),('2025-05-12T00','unknown',1000),
      ('2025-05-12T01','clicks',2),('2025-05-11T23','clicks',3),
      ('2025-05-12T25','clicks',1000),('bad','words',20),('2025-05-12T00','drags',-2);
      """)
    let stats = try InputStats.read(file)
    let d = ISO8601DateFormatter().date(from: "2025-05-11T22:08:00Z")!
    let zone = TimeZone(secondsFromGMT: 7200)!
    let hour = stats.summary(.hour, at: d, zone: zone)
    precondition(hour.totals == [.clicks:11, .millimeters:847.7, .activeSeconds:9.25])
    precondition(hour.label.contains("00:00–00:59"))
    precondition(stats.summary(.day, at: d, zone: zone).totals[.clicks] == 13)
    precondition(stats.summary(.all, at: d, zone: zone).totals[.clicks] == 16)
    precondition(stats.summary(.hour, at: d.addingTimeInterval(7200), zone: zone).totals.isEmpty)
    precondition(InputMetric.activeSeconds.display(4020) == "1h 7m")
    precondition(InputMetric.millimeters.display(847.7) == "848 mm")
    let link = dir.appendingPathComponent("link")
    try FileManager.default.createSymbolicLink(at: link, withDestinationURL: file)
    precondition((try? InputStats.read(link)) == nil)
    exec("""
      CREATE TABLE tasks(id INTEGER PRIMARY KEY,record BLOB);
      CREATE TABLE history_items(id TEXT PRIMARY KEY,kind TEXT,created REAL,expires_at REAL,record BLOB);
      INSERT INTO tasks VALUES (1,'{"hidden":false,"created":1234,"state":"done","source":"typed","request":"Example"}');
      """)
    let profile = dir.appendingPathComponent("profile")
    try FileManager.default.createDirectory(at: profile, withIntermediateDirectories: true)
    try FileManager.default.copyItem(at: file, to: profile.appendingPathComponent("primary.sqlite3"))
    let entry = LocalHistory.read(dir).entries[0].first
    precondition(entry.summaryLabel == "Typed request")
    let text = try LocalHistory.request(for: entry)
    precondition(text == "Example")
    print("Input stats and typed request tests passed")
  }
}
