import Foundation
import SQLite3

enum InputPeriod: String, CaseIterable {
  case hour = "Hour", day = "Day", all = "All"
}

enum InputMetric: String, CaseIterable {
  case activeSeconds, clicks, keyPresses, millimeters, scrolls, drags, characters, words

  var label: String {
    switch self {
    case .activeSeconds: "Active time"
    case .clicks: "Clicks"
    case .keyPresses: "Key presses"
    case .millimeters: "Pointer travel"
    case .scrolls: "Scrolls"
    case .drags: "Drags"
    case .characters: "Characters"
    case .words: "Words"
    }
  }

  func display(_ value: Double) -> String {
    switch self {
    case .activeSeconds:
      if value > 0 && value < 1 { return "<1s" }
      let seconds = Int(value.rounded())
      if seconds >= 3600 { return "\(seconds / 3600)h \(seconds / 60 % 60)m" }
      if seconds >= 60 { return "\(seconds / 60)m \(seconds % 60)s" }
      return "\(seconds)s"
    case .millimeters:
      if value < 1000 { return "\(value.rounded().formatted()) mm" }
      return (value / 1000).formatted(.number.precision(.fractionLength(0...1))) + " m"
    default: return value.rounded().formatted()
    }
  }
}

struct InputStats: Equatable {
  static let store = FileManager.default.homeDirectoryForCurrentUser.appendingPathComponent(
    "Library/Group Containers/2DC432GLL2.com.openai.sky.Skydive/Library/Application Support/LocalInputStatistics/activity.sqlite3")
  typealias Totals = [InputMetric: Double]
  private var hours: [String: Totals] = [:]

  static func read(_ file: URL = store) throws -> InputStats {
    try LocalHistory.withDB(file) { db in
      var stmt: OpaquePointer?
      defer { sqlite3_finalize(stmt) }
      let sql = "SELECT local_hour, metric, total FROM activity"
      guard sqlite3_prepare_v2(db, sql, -1, &stmt, nil) == SQLITE_OK else {
        throw LocalHistory.ReadError.unreadable
      }
      var result = InputStats()
      while true {
        switch sqlite3_step(stmt) {
        case SQLITE_DONE: return result
        case SQLITE_ROW:
          guard let raw = sqlite3_column_text(stmt, 0), let name = sqlite3_column_text(stmt, 1),
            let metric = InputMetric(rawValue: String(cString: name))
          else { continue }
          let hour = String(cString: raw)
          let value = sqlite3_column_double(stmt, 2)
          guard hour.wholeMatch(of: #/[0-9]{4}-(0[1-9]|1[0-2])-(0[1-9]|[12][0-9]|3[01])T([01][0-9]|2[0-3])/#) != nil,
            value > 0, value.isFinite, value < 1e12
          else { continue }
          result.hours[hour, default: [:]][metric] = value
        default: throw LocalHistory.ReadError.unreadable
        }
      }
    }
  }

  // Skydive stores local wall-clock hours without an offset or a task ID.
  func summary(_ period: InputPeriod, at date: Date, zone: TimeZone = .current)
    -> (label: String, totals: Totals)
  {
    let formatter = DateFormatter()
    formatter.locale = Locale(identifier: "en_US_POSIX")
    formatter.timeZone = zone
    formatter.dateFormat = "yyyy-MM-dd'T'HH"
    let key = formatter.string(from: date)
    let prefix = period == .all ? "" : String(key.prefix(period == .day ? 10 : 13))
    var totals: Totals = [:]
    for (hour, values) in hours where prefix.isEmpty || hour.hasPrefix(prefix) {
      for (metric, value) in values { totals[metric, default: 0] += value }
    }
    let label: String
    if period == .all {
      if let first = hours.keys.min().flatMap(formatter.date),
        let last = hours.keys.max().flatMap(formatter.date)
      {
        let range = DateIntervalFormatter()
        range.timeZone = zone
        range.dateTemplate = "yMMMd"
        label = range.string(from: first, to: last)
      } else { label = "All recorded activity" }
    } else {
      formatter.dateFormat = period == .day ? "MMM d, yyyy" : "MMM d, HH':00–'HH':59'"
      label = formatter.string(from: date)
    }
    return (label, totals)
  }
}
