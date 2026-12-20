import Foundation
import SQLite3

struct Entry: Identifiable, Equatable {
  let database: URL
  let taskID: Int64
  var created: Double?
  var key: TaskKey { TaskKey(created: created ?? start, taskID: taskID, store: database.path) }
  var requestID: String { database.path + "#" + String(taskID) + "@" + String(key.created) }
  var id: String { requestID + (hidden ? "-hidden" : "-visible") }
  let title: String?
  let status: String
  let start: Double
  let end: Double?
  var hidden = false
  var activated = false
  var spoken = false
  var typed = false
  var reason: String?
  var requestPreview: String?
  var summaryLabel: String { spoken ? "Spoken summary" : typed ? "Typed request" : "Saved request" }
  var statusLabel: String {
    if let reason, !reason.isEmpty { return reason.capitalized }
    return status.capitalized
  }
  var savedTitle: String? {
    guard let label = title?.trimmingCharacters(in: .whitespacesAndNewlines), !label.isEmpty else {
      return nil
    }
    return label
  }
  var dateLabel: String {
    Date(timeIntervalSince1970: start).formatted(date: .abbreviated, time: .standard)
  }
  var timestamp: String {
    Date(timeIntervalSince1970: key.created).formatted(date: .abbreviated, time: .standard)
  }
}

struct TaskHistory: Identifiable, Equatable {
  let first: Entry
  var additional: [Entry] = []
  var events: [[Int]] = []
  var key: TaskKey { first.key }
  var id: String { first.requestID }
  var requests: [Entry] { [first] + additional }
  var displayTitle: String {
    first.savedTitle ?? additional.reversed().lazy.compactMap(\.savedTitle).first
      ?? additional.reversed().lazy.compactMap(\.requestPreview).first
      ?? first.requestPreview ?? "Untitled task #\(first.taskID)"
  }
  var latest: Entry { additional.last ?? first }
  var dateLabel: String { latest.timestamp }
  var counts: [Int] { (1...3).map { i in events.reduce(0) { $0 + $1[i] } } }
  var duration: Double {
    requests.reduce(0) { max($0, max($1.end ?? $1.start, $1.key.created) - key.created) }
  }
  var span: Int { max(1, Int(ceil(duration - 0.01)), (events.last?.first ?? 0) + 1) }
  var bins: [[Int]] {
    var output = Array(repeating: [0, 0, 0], count: min(52, span))
    for row in events {
      let bin = min(output.count - 1, max(0, row[0] * output.count / span))
      for i in 0..<3 { output[bin][i] += row[i + 1] }
    }
    return output
  }
}

struct Snapshot: Equatable {
  var entries: [TaskHistory] = []
  var message = ""
}

// Visibility and activation can change after the task is created.
struct TaskKey: Comparable {
  let created: Double
  let taskID: Int64
  let store: String
  static func < (lhs: Self, rhs: Self) -> Bool {
    (lhs.created, lhs.taskID, lhs.store) < (rhs.created, rhs.taskID, rhs.store)
  }
}

struct Timeline: Equatable {
  private(set) var snapshot = Snapshot()
  private(set) var current: TaskHistory?
  private var newest: TaskKey?

  var lastSeen: Bool {
    guard let current else { return false }
    return !snapshot.entries.contains { $0.latest.key == current.latest.key }
  }

  mutating func update(_ next: Snapshot) {
    snapshot = next
    if let group = next.entries.first, newest.map({ group.latest.key > $0 }) ?? true {
      newest = group.latest.key
      select(group)
    } else if let key = current?.latest.key,
      let updated = next.entries.first(where: {
        $0.key == key || $0.additional.contains { $0.key == key }
      })
    {
      select(updated)
    }
    // If a read is incomplete, keep the last selection until it returns or a newer task appears.
  }

  mutating func select(_ entry: TaskHistory) {
    current = entry
  }
}

enum LocalHistory {
  private static let inactivityLimit: TimeInterval = 10 * 60
  enum ReadError: Error { case unreadable }
  static let folder = FileManager.default.homeDirectoryForCurrentUser
    .appendingPathComponent("Library/Application Support/com.openai.sky.dive/Tasks")
  static func read(_ folder: URL) -> Snapshot {
    let fm = FileManager.default
    guard fm.fileExists(atPath: folder.path) else {
      return Snapshot(
        message: "No Skydive history found. Try a task in ChatGPT’s Skydive on this Mac.")
    }
    guard
      let dirs = try? fm.contentsOfDirectory(
        at: folder, includingPropertiesForKeys: nil, options: [.skipsHiddenFiles])
    else {
      return Snapshot(message: "Couldn’t read the Skydive folder on this Mac.")
    }
    var snapshot = Snapshot()
    var failures = 0
    for dir in dirs {
      let db = dir.appendingPathComponent("primary.sqlite3")
      guard fm.fileExists(atPath: db.path) else { continue }
      guard
        db.resolvingSymlinksInPath().deletingLastPathComponent().deletingLastPathComponent().path
          == folder.resolvingSymlinksInPath().path
      else {
        failures += 1
        continue
      }
      do { snapshot.entries += try rows(db) } catch { failures += 1 }
    }
    snapshot.entries.sort { $0.latest.key > $1.latest.key }
    if failures > 0 {
      snapshot.message =
        "Some history is unavailable. Skydive may be busy or its format may have changed."
    } else if snapshot.entries.isEmpty {
      snapshot.message = "No tasks yet. Try asking Skydive to open Calculator."
    }
    return snapshot
  }
  static func withDB<T>(_ file: URL, _ body: (OpaquePointer?) throws -> T) throws -> T {
    var db: OpaquePointer?
    defer { sqlite3_close(db) }
    guard
      sqlite3_open_v2(file.path, &db, SQLITE_OPEN_READONLY | SQLITE_OPEN_NOFOLLOW, nil) == SQLITE_OK
    else { throw ReadError.unreadable }
    sqlite3_busy_timeout(db, 350)
    guard
      sqlite3_exec(
        db, "PRAGMA trusted_schema=OFF; PRAGMA query_only=ON; PRAGMA temp_store=MEMORY;", nil, nil,
        nil) == SQLITE_OK
    else { throw ReadError.unreadable }
    return try body(db)
  }
  static func request(for entry: Entry) throws -> String? {
    try withDB(entry.database) { db in
      let sql = """
        SELECT json_extract(r,'$.request') FROM
          (SELECT cast(record AS text) r FROM tasks WHERE id=?1)
        WHERE json_extract(r,'$.hidden')=?3 AND json_type(r,'$.request')='text'
          AND CASE json_extract(r,'$.source') WHEN 'spoken_summary' THEN 1 WHEN 'typed' THEN 2 ELSE 0 END=?4
          AND coalesce(json_extract(r,'$.created'),json_extract(r,'$.activated'))=?2
        """
      var stmt: OpaquePointer?
      defer { sqlite3_finalize(stmt) }
      guard sqlite3_prepare_v2(db, sql, -1, &stmt, nil) == SQLITE_OK,
        sqlite3_bind_int64(stmt, 1, entry.taskID) == SQLITE_OK,
        sqlite3_bind_double(stmt, 2, entry.key.created) == SQLITE_OK,
        sqlite3_bind_int(stmt, 3, entry.hidden ? 1 : 0) == SQLITE_OK,
        sqlite3_bind_int(stmt, 4, entry.spoken ? 1 : entry.typed ? 2 : 0) == SQLITE_OK
      else { throw ReadError.unreadable }
      let result = sqlite3_step(stmt)
      if result == SQLITE_DONE { return nil }
      guard result == SQLITE_ROW, let value = sqlite3_column_text(stmt, 0) else {
        throw ReadError.unreadable
      }
      let text = String(cString: value)
      return text.isEmpty ? nil : text
    }
  }
  static func rows(_ file: URL) throws -> [TaskHistory] {
    try withDB(file) { db in
      // Only explicit task links count. Timestamps alone can include unrelated records.
      let query = """
        WITH info AS (
          SELECT id, CAST(record AS TEXT) AS r FROM tasks
        ), known AS MATERIALIZED (
          SELECT id, substr(json_extract(r,'$.title'),1,240) AS label,
                 CASE WHEN json_type(r,'$.request')='text'
                      THEN substr(trim(json_extract(r,'$.request')),1,160) END AS preview,
                 json_extract(r,'$.state') AS state,
                 coalesce(json_extract(r,'$.activated'),json_extract(r,'$.created')) AS started,
                 json_extract(r,'$.deactivated') AS ended,
                 json_extract(r,'$.hidden') AS hidden,
                 json_extract(r,'$.activated') IS NOT NULL AS activated,
                 CASE json_extract(r,'$.source') WHEN 'spoken_summary' THEN 1 WHEN 'typed' THEN 2 ELSE 0 END AS source,
                 json_extract(r,'$.reason') AS reason,
                 coalesce(json_extract(r,'$.created'),json_extract(r,'$.activated')) AS created
          FROM info WHERE json_extract(r,'$.hidden') IN (0,1)
        ), linked AS (
          SELECT DISTINCT h.id AS item, j.value AS task, h.created, h.kind
          FROM history_items h, json_each(CAST(h.record AS TEXT),'$.task_ids') j
          WHERE h.kind IN ('command','command_result','reasoning')
            AND (h.expires_at IS NULL OR h.expires_at > unixepoch())
            AND j.type IN ('integer','text')
        )
        SELECT t.id,t.label,t.state,t.started,t.ended,t.hidden,t.activated,t.source,t.reason,
               t.created,h.item,h.created,h.kind,t.preview
        FROM known t LEFT JOIN linked h ON t.id=h.task
        ORDER BY t.created,t.id
        """
      var stmt: OpaquePointer?
      defer { sqlite3_finalize(stmt) }
      guard sqlite3_prepare_v2(db, query, -1, &stmt, nil) == SQLITE_OK else {
        throw ReadError.unreadable
      }
      func string(_ i: Int32) -> String? {
        guard let p = sqlite3_column_text(stmt, i) else { return nil }
        return String(cString: p)
      }
      var groups = [TaskHistory]()
      var seen = Set<String>()
      var seconds = [Int: [Int]]()
      var previous: Int64?
      var lastActivity = 0.0
      func finish() {
        guard !groups.isEmpty else { return }
        groups[groups.count - 1].events = seconds.values.sorted { $0[0] < $1[0] }
        seconds.removeAll(keepingCapacity: true)
        seen.removeAll(keepingCapacity: true)
      }
      while true {
        let result = sqlite3_step(stmt)
        if result == SQLITE_DONE {
          finish()
          return groups
        }
        guard result == SQLITE_ROW else { throw ReadError.unreadable }
        let id = sqlite3_column_int64(stmt, 0)
        if previous != id {
          previous = id
          let start = sqlite3_column_double(stmt, 3)
          let end = sqlite3_column_double(stmt, 4)
          let created = sqlite3_column_double(stmt, 9)
          guard start > 0, start < 32_503_680_000, end < 32_503_680_000,
            created > 0, created < 32_503_680_000
          else { throw ReadError.unreadable }
          let preview = string(13)?.split(whereSeparator: { $0.isWhitespace }).joined(separator: " ") ?? ""
          let entry = Entry(
            database: file, taskID: id, created: created, title: string(1),
            status: string(2) ?? "unknown", start: start, end: end >= start ? end : nil,
            hidden: sqlite3_column_int(stmt, 5) == 1,
            activated: sqlite3_column_int(stmt, 6) == 1,
            spoken: sqlite3_column_int(stmt, 7) == 1, typed: sqlite3_column_int(stmt, 7) == 2, reason: string(8),
            requestPreview: preview.isEmpty ? nil : String(preview.prefix(80)) + (preview.count > 80 ? "…" : ""))
          let activity = max(created, entry.end ?? entry.start)
          if groups.isEmpty || !entry.hidden || created >= lastActivity + inactivityLimit {
            finish()
            lastActivity = activity
            groups.append(TaskHistory(first: entry))
          } else {
            lastActivity = max(lastActivity, activity)
            groups[groups.count - 1].additional.append(entry)
          }
        }
        // The same history item may reference more than one request in this group.
        guard let item = string(10), seen.insert(item).inserted, let group = groups.last else {
          continue
        }
        let time = sqlite3_column_double(stmt, 11)
        guard time > 0, time < 32_503_680_000 else { continue }
        lastActivity = max(lastActivity, time)
        let sec = Int(max(0, time - group.key.created))
        let column: Int
        switch string(12) {
        case "command": column = 1
        case "command_result": column = 2
        case "reasoning": column = 3
        default: continue
        }
        seconds[sec, default: [sec, 0, 0, 0]][column] += 1
      }
    }
  }
}

extension LocalHistory {
  static func stores(in folder: URL) -> [URL] {
    let fm = FileManager.default
    let dirs = (try? fm.contentsOfDirectory(at: folder, includingPropertiesForKeys: nil, options: [.skipsHiddenFiles])) ?? []
    return dirs.map { $0.appendingPathComponent("primary.sqlite3") }.filter {
      fm.fileExists(atPath: $0.path) &&
        $0.resolvingSymlinksInPath().deletingLastPathComponent().deletingLastPathComponent().path
          == folder.resolvingSymlinksInPath().path
    }
  }

  // Background reasoning without a task is continuous, even while Skydive is idle.
  static func latestSignal(_ file: URL, now: Double, window: Double) throws -> Double? {
    try withDB(file) { db -> Double? in
      let sql = """
        WITH changes(t) AS (
          SELECT max(coalesce(json_extract(r,'$.created'),0),
                     coalesce(json_extract(r,'$.activated'),0),
                     coalesce(json_extract(r,'$.deactivated'),0))
          FROM (SELECT cast(record AS text) r FROM tasks)
          UNION ALL
          SELECT created FROM history_items
          WHERE created > ?1 AND created <= ?2
            AND kind IN ('command','command_result','reasoning')
            AND (expires_at IS NULL OR expires_at > ?2)
            AND EXISTS (SELECT 1 FROM json_each(cast(history_items.record AS text),'$.task_ids') j
                        JOIN tasks ON tasks.id=j.value WHERE j.type IN ('integer','text'))
        )
        SELECT max(t) FROM changes WHERE t > ?1 AND t <= ?2
        """
      var stmt: OpaquePointer?
      defer { sqlite3_finalize(stmt) }
      guard sqlite3_prepare_v2(db,sql,-1,&stmt,nil) == SQLITE_OK,
        sqlite3_bind_double(stmt,1,now-window) == SQLITE_OK,
        sqlite3_bind_double(stmt,2,now) == SQLITE_OK,
        sqlite3_step(stmt) == SQLITE_ROW else { throw ReadError.unreadable }
      guard sqlite3_column_type(stmt,0) != SQLITE_NULL else { return nil }
      return sqlite3_column_double(stmt,0)
    }
  }
}
