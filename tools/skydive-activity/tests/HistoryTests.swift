import Foundation
import SQLite3

@main struct HistoryTests {
  static func main() throws {
    let temporary = FileManager.default.temporaryDirectory.path
    guard let resolved = realpath(temporary, nil) else { fatalError("Missing temp folder") }
    defer { free(resolved) }
    let root = URL(fileURLWithPath: String(cString: resolved)).appendingPathComponent(UUID().uuidString)
    let profile = root.appendingPathComponent("profile")
    let file = profile.appendingPathComponent("primary.sqlite3")
    precondition(!LocalHistory.read(root).message.isEmpty)
    try FileManager.default.createDirectory(at: profile, withIntermediateDirectories: true)
    var db: OpaquePointer?
    precondition(sqlite3_open(file.path, &db) == SQLITE_OK)
    defer {
      sqlite3_close(db)
      try? FileManager.default.removeItem(at: root)
    }
    func exec(_ query: String) { precondition(sqlite3_exec(db, query, nil, nil, nil) == SQLITE_OK) }
    exec(
      """
      PRAGMA journal_mode=WAL;
      CREATE TABLE tasks (id INTEGER PRIMARY KEY, record BLOB);
      CREATE TABLE history_items(id TEXT PRIMARY KEY, kind TEXT, created REAL, expires_at REAL, record BLOB);
      INSERT INTO tasks VALUES
      (10,'{"hidden":false,"title":"Demo title","reason":"paused","source":"spoken_summary","request":"Show the weather","state":"done","activated":100,"deactivated":149}'),
      (11,'{"hidden":true,"title":"","state":"done","activated":99,"deactivated":102,"reason":"success","source":"spoken_summary","request":"Check today’s calendar"}'),
      (12,'{"hidden":false,"title":"No records","state":"done","created":90,"activated":90,"deactivated":99}'),
      (13,'{"hidden":true,"source":"spoken_summary","request":"Keep the same duration","created":88,"state":"done"}'),
      (14,'{"created":87,"request":"Missing visibility"}');
      INSERT INTO history_items VALUES
      ('a','command',101,4102444800,'{"task_ids":[10,10]}'),
      ('b','command',105,4102444800,'{"task_ids":[]}'),
      ('c','command_result',103,4102444800,'{"task_ids":[11,10]}'),
      ('d','reasoning',109,1,'{"task_ids":[10]}'),
      ('e','reasoning',107,4102444800,'{"task_ids":[10]}');
      """)
    do {
      _ = try LocalHistory.latestSignal(root.appendingPathComponent("missing.sqlite3"), now: 109, window: 60)
      preconditionFailure("An unreadable database must not look idle")
    } catch LocalHistory.ReadError.unreadable {}
    let signal109 = try LocalHistory.latestSignal(file, now: 109, window: 60)
    precondition(signal109 == 107)
    let signal209 = try LocalHistory.latestSignal(file, now: 209, window: 60)
    precondition(signal209 == nil)
    exec("INSERT INTO history_items VALUES ('noise','reasoning',210,NULL,'{\"task_ids\":[]}')")
    let signal211 = try LocalHistory.latestSignal(file, now: 211, window: 60)
    precondition(signal211 == nil)
    let result = LocalHistory.read(root)
    precondition(result.entries.map { $0.first.taskID } == [10, 12, 13])
    precondition(result.entries[2].first.hidden && result.entries[2].events.isEmpty)
    precondition(result.entries[1].additional.map { $0.taskID } == [11])
    precondition(result.entries[1].counts == [0, 1, 0])
    precondition(result.entries[0].counts == [1, 1, 1])
    precondition(result.entries[0].duration == 49)
    precondition(result.entries[2].events.isEmpty)
    precondition(result.entries[0].displayTitle == "Demo title")
    precondition(!result.entries[0].dateLabel.isEmpty)
    let request = try LocalHistory.request(for: result.entries[0].first)
    let missing = try LocalHistory.request(for: result.entries[1].first)
    precondition(request == "Show the weather" && missing == nil)
    precondition(result.entries[0].first.statusLabel == "Paused" && result.entries[0].first.spoken)
    precondition(result.entries[1].first.summaryLabel == "Saved request")
    let hidden = result.entries[1].additional[0]
    precondition(hidden.hidden && hidden.activated && hidden.spoken)
    precondition(hidden.statusLabel == "Success")
    precondition(hidden.savedTitle == nil)
    let summary = try LocalHistory.request(for: hidden)
    precondition(summary == "Check today’s calendar")
    let inactive = result.entries[2].first
    precondition(inactive.hidden && !inactive.activated)
    let followUp = try LocalHistory.request(for: inactive)
    precondition(followUp == "Keep the same duration")
    var wrongFlag = hidden
    wrongFlag.hidden = false
    let mismatch = try LocalHistory.request(for: wrongFlag)
    precondition(mismatch == nil && wrongFlag.id != hidden.id)
    var wrongSource = hidden
    wrongSource.spoken = false
    let changed = try LocalHistory.request(for: wrongSource)
    precondition(changed == nil)
    let reused = Entry(
      database: result.entries[0].first.database, taskID: 10, title: nil, status: "done", start: 99,
      end: nil, spoken: true)
    let stale = try LocalHistory.request(for: reused)
    precondition(stale == nil)
    exec(
      "BEGIN; INSERT INTO history_items VALUES('f','command',109,4102444800,'{\"task_ids\":[10]}');"
    )
    precondition(LocalHistory.read(root) == result)
    exec("COMMIT;")
    precondition(LocalHistory.read(root).entries[0].counts == [2, 1, 1])
    exec(
      """
      WITH RECURSIVE ids(n) AS (SELECT 20 UNION ALL SELECT n+1 FROM ids WHERE n<40)
      INSERT INTO tasks SELECT n,json_object('hidden',1,'created',n+100) FROM ids;
      """)
    let many = LocalHistory.read(root)
    precondition(many.entries.count == 3 && many.entries[0].requests.count == 22)
    var timeline = Timeline()
    timeline.update(result)
    timeline.select(result.entries[1])
    timeline.update(many)
    precondition(timeline.current?.first.taskID == 10 && timeline.current?.additional.count == 21)
    precondition(timeline.current?.dateLabel == many.entries[0].additional.last?.timestamp)
    precondition(timeline.current?.displayTitle == "Demo title")
    precondition(timeline.current?.id == result.entries[0].id)
    timeline.select(many.entries[1])
    timeline.update(many)
    precondition(timeline.current?.first.taskID == 12)
    exec(
      """
      INSERT INTO tasks VALUES
      (41,'{"hidden":false,"created":250,"activated":251,"state":"active"}'),
      (42,'{"hidden":true,"created":250,"request":"Keep it short."}'),
      (43,'{"hidden":true,"created":7500.5,"activated":7500.5,"deactivated":7508.5}');
      INSERT INTO history_items VALUES
      ('g','command',251,4102444800,'{"task_ids":[41,42,42]}'),
      ('h','reasoning',7501.2,4102444800,'{"task_ids":[43]}'),
      ('i','command_result',7502.7,4102444800,'{"task_ids":[43,41]}');
      """)
    timeline.update(LocalHistory.read(root))
    let active = timeline.current!
    precondition(active.requests.map { $0.taskID } == [41, 42, 43])
    precondition(active.events == [[1, 1, 0, 0], [7251, 0, 0, 1], [7252, 0, 1, 0]])
    precondition(active.counts == [1, 1, 1] && active.span == 7259)
    precondition(active.bins.flatMap { $0 }.reduce(0, +) == 3)
    exec(
      """
      UPDATE tasks SET record='{"hidden":false,"created":250,"activated":251,"state":"done","deactivated":7508.5}' WHERE id=41;
      UPDATE tasks SET record='{"hidden":false,"created":90,"activated":7520,"state":"done"}' WHERE id=12;
      INSERT INTO tasks VALUES (44,'{"hidden":true,"created":7508.5,"activated":7508.5,"deactivated":7513,"state":"done"}');
      """)
    let finished = LocalHistory.read(root)
    timeline.update(finished)
    precondition(timeline.current?.key == active.key && timeline.current?.first.end == 7508.5)
    precondition(timeline.current?.requests.map { $0.taskID } == [41, 42, 43, 44])
    timeline.update(many)
    precondition(timeline.lastSeen && timeline.current?.key == active.key)
    timeline.update(Snapshot(message: "Busy"))
    precondition(timeline.current?.key == active.key)
    timeline.update(finished)
    precondition(!timeline.lastSeen && timeline.current?.key == active.key)
    exec(
      """
      UPDATE tasks SET record='{"hidden":false,"created":7500.5,"activated":7500.5,"deactivated":7508.5}' WHERE id=43;
      """)
    timeline.update(LocalHistory.read(root))
    precondition(timeline.current?.requests.map { $0.taskID } == [43, 44])
    precondition(timeline.snapshot.entries[1].requests.map { $0.taskID } == [41, 42])
    exec(
      """
      UPDATE tasks SET record='{"hidden":true,"created":7500.5,"activated":7500.5,"deactivated":7508.5}' WHERE id=43;
      """)
    timeline.update(LocalHistory.read(root))
    precondition(timeline.current?.first.taskID == 41 && !timeline.lastSeen)
    let other = root.appendingPathComponent("other")
    try FileManager.default.createDirectory(at: other, withIntermediateDirectories: true)
    var second: OpaquePointer?
    precondition(
      sqlite3_open(other.appendingPathComponent("primary.sqlite3").path, &second) == SQLITE_OK)
    precondition(
      sqlite3_exec(
        second,
        """
        CREATE TABLE tasks(id INTEGER PRIMARY KEY,record BLOB);
        CREATE TABLE history_items(id TEXT PRIMARY KEY,kind TEXT,created REAL,expires_at REAL,record BLOB);
        INSERT INTO tasks VALUES (44,'{"hidden":true,"created":7511}');
        """, nil, nil, nil) == SQLITE_OK)
    sqlite3_close(second)
    let accounts = LocalHistory.read(root)
    precondition(accounts.entries.count == finished.entries.count + 1)
    precondition(accounts.entries[0].first.hidden && accounts.entries[0].requests.count == 1)
    precondition(accounts.entries[1].requests.count == 4)
    var acrossAccounts = Timeline()
    acrossAccounts.update(accounts)
    exec(#"INSERT INTO tasks VALUES (45,'{"hidden":true,"created":7512}');"#)
    let updated = LocalHistory.read(root)
    precondition(updated.entries[0].first.taskID == 41)
    precondition(updated.entries[0].dateLabel == updated.entries[0].additional.last?.timestamp)
    acrossAccounts.update(updated)
    precondition(acrossAccounts.current?.first.taskID == 41)
    acrossAccounts.update(accounts)
    precondition(acrossAccounts.lastSeen && acrossAccounts.current?.additional.last?.taskID == 45)
    acrossAccounts.update(updated)
    precondition(!acrossAccounts.lastSeen)
    acrossAccounts.select(updated.entries[1])
    exec(#"UPDATE tasks SET record='{"hidden":true,"created":7512,"state":"done","deactivated":7514}' WHERE id=45;"#)
    acrossAccounts.update(LocalHistory.read(root))
    precondition(acrossAccounts.current?.first.taskID == 44)
    exec(#"INSERT INTO tasks VALUES (46,'{"hidden":true,"created":7512}');"#)
    acrossAccounts.update(LocalHistory.read(root))
    precondition(acrossAccounts.current?.additional.last?.taskID == 46)
    exec(
      """
      INSERT INTO tasks VALUES
      (50,'{"hidden":false,"title":"Old topic","created":8000,"deactivated":8005}'),
      (51,'{"hidden":true,"created":8800,"activated":8800,"deactivated":8815,"state":"done"}'),
      (52,'{"hidden":true,"created":8802,"activated":8815,"deactivated":8816}'),
      (53,'{"hidden":true,"created":8804,"activated":8816,"deactivated":8817}'),
      (54,'{"hidden":true,"created":9600,"state":"done","source":"spoken_summary","request":"Pause here."}'),
      (55,'{"hidden":true,"created":10200,"state":"done"}');
      INSERT INTO history_items VALUES
      ('j','command',8803,4102444800,'{"task_ids":[51,52]}'),
      ('k','command_result',8817,4102444800,'{"task_ids":[53]}');
      """)
    let split = LocalHistory.read(root)
    let recent = split.entries.prefix(4).map { $0.requests.map { $0.taskID } }
    precondition(recent == [[55], [54], [51, 52, 53], [50]])
    precondition(split.entries[1].displayTitle == "Pause here.")
    let untitled = TaskHistory(first: inactive, additional: [hidden])
    precondition(untitled.displayTitle == "Check today’s calendar")
    precondition(split.entries[0].displayTitle == "Untitled task #55")
    precondition(result.entries[1].displayTitle == "No records")
    exec(
      """
      UPDATE tasks SET record=json_set(record,'$.title','   ','$.request','  A  '||char(10)||'B '||printf('%090d',0))
      WHERE id=54;
      """)
    let preview = LocalHistory.read(root).entries[1]
    precondition(preview.displayTitle.hasPrefix("A B ") && preview.displayTitle.hasSuffix("…"))
    precondition(preview.displayTitle.count == 81)
    let fullText = try LocalHistory.request(for: preview.first)
    precondition((fullText?.count ?? 0) > 90)
    exec("UPDATE tasks SET record=json_set(record,'$.title','Final title') WHERE id=54;")
    precondition(LocalHistory.read(root).entries[1].displayTitle == "Final title")
    precondition(split.entries[2].counts == [1, 1, 0])
    precondition(split.entries[2].span == 18 && split.entries[3].events.isEmpty)
    acrossAccounts.update(split)
    precondition(acrossAccounts.current?.first.taskID == 55)
    exec(
      """
      INSERT INTO tasks VALUES (56,'{"hidden":false,"title":"New topic","created":10900,"activated":10900,"state":"active"}');
      """)
    acrossAccounts.update(LocalHistory.read(root))
    let beforeCompletion = acrossAccounts.current!
    exec(
      """
      UPDATE tasks SET record='{"hidden":true,"title":"New topic","created":10900,"activated":10900,"deactivated":10910,"state":"done"}' WHERE id=56;
      """)
    acrossAccounts.update(LocalHistory.read(root))
    let afterCompletion = acrossAccounts.current!
    precondition(afterCompletion.id == beforeCompletion.id && afterCompletion.first.hidden)
    precondition(afterCompletion.displayTitle == "New topic" && afterCompletion.requests.count == 1)
    exec(
      """
      INSERT INTO tasks VALUES
      (60,'{"hidden":false,"created":12000,"deactivated":12030}'),
      (61,'{"hidden":true,"title":"First follow-up","created":12629.99,"deactivated":12635}'),
      (62,'{"hidden":true,"created":13234.99}'),
      (63,'{"hidden":true,"created":13834.99}'),
      (64,'{"hidden":true,"created":14435}'),
      (65,'{"hidden":false,"created":14436}'),
      (66,'{"hidden":true,"created":15050}'),
      (67,'{"hidden":true,"created":15650.001,"state":"active"}'),
      (68,'{"hidden":true,"created":16300}');
      INSERT INTO history_items VALUES
      ('m','command_result',14451,4102444800,'{"task_ids":[65]}'),
      ('n','command_result',16300,1,'{"task_ids":[67]}');
      """)
    let gaps = LocalHistory.read(root)
    let groups = gaps.entries.prefix(6).map { $0.requests.map { $0.taskID } }
    precondition(groups == [[68], [67], [65, 66], [64], [63], [60, 61, 62]])
    precondition(gaps.entries[5].displayTitle == "First follow-up")
    precondition(gaps.entries[2].counts == [0, 1, 0] && gaps.entries[1].events.isEmpty)
    acrossAccounts.update(gaps)
    precondition(acrossAccounts.current?.first.taskID == 68)
    exec("DROP TABLE tasks;")
    precondition(!LocalHistory.read(root).message.isEmpty)
    print(
      "Passed grouping, time boundaries, shared records, profile isolation, tracking, privacy and WAL tests."
    )
  }
}
