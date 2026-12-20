import SwiftUI

let ink = Color(red: 0.035, green: 0.133, blue: 0.122)
let leaf = Color(red: 0.51, green: 0.95, blue: 0.74)
let colors = [leaf, Color(red: 1, green: 0.73, blue: 0.83), Color(red: 0.69, green: 0.81, blue: 1)]
let names = ["Commands", "Observations", "Reasoning"]

let explanations = [
  "Instructions sent to your Mac",
  "Feedback received from your Mac",
  "AI processing and decision-making",
]

private func elapsed(_ seconds: Int) -> String {
  if seconds < 60 { return "+\(seconds)s" }
  if seconds < 3600 { return String(format: "+%d:%02d", seconds / 60, seconds % 60) }
  return String(format: "+%d:%02d:%02d", seconds / 3600, seconds / 60 % 60, seconds % 60)
}

struct Trace: View {
  let item: ActivityChart
  @StateObject private var hover = Hover()
  var body: some View {
    let bars = item.bins
    let maximum = bars.map { $0.reduce(0, +) }.max() ?? 0
    let position = hover.cursor.map { min($0, bars.count - 1) }
    let counts = position.map { bars[$0] } ?? item.counts
    VStack(alignment: .leading, spacing: 13) {
      HStack {
        Text(
          position.map { n in
            let lower = (n * item.span + bars.count - 1) / bars.count
            let upper = ((n + 1) * item.span + bars.count - 1) / bars.count - 1
            return lower == upper ? elapsed(lower) : elapsed(lower) + " – " + elapsed(upper)
          } ?? "Linked records")
        Spacer()
        Text("\(counts.reduce(0,+)) total").monospacedDigit()
      }.font(.system(size: 12, weight: .medium)).foregroundStyle(.white.opacity(0.85))
      Canvas { ctx, size in
        let w = size.width / Double(bars.count)
        let unit = size.height / Double(max(1, maximum))
        for (n, values) in bars.enumerated() {
          let x = Double(n) * w
          var top = size.height
          ctx.opacity = position == nil || position == n ? 1 : 0.36
          for i in 0..<3 {
            let h = unit * Double(values[i])
            if h > 0 {
              top -= h
              ctx.fill(
                Path(
                  roundedRect: CGRect(
                    x: x + 1, y: top, width: max(1, w - 2), height: max(1, h - 1)),
                  cornerRadius: 1.2), with: .color(colors[i]))
            }
          }
          if top == size.height {
            ctx.fill(
              Path(CGRect(x: x + 1, y: top - 2, width: w - 2, height: 2)),
              with: .color(.white.opacity(0.15)))
          }
        }
      }.frame(height: 80).contentShape(Rectangle())
        .overlay {
          GeometryReader { geo in
            Color.clear.contentShape(Rectangle()).onContinuousHover { phase in
              switch phase {
              case .active(let point):
                hover.cursor = max(0, Int(point.x / geo.size.width * Double(bars.count)))
              case .ended: hover.cursor = nil
              }
            }
          }
        }
      HStack {
        Text("0s")
        Spacer()
        Text(elapsed(item.span))
      }
      .font(.system(size: 11, design: .monospaced)).foregroundStyle(.white.opacity(0.72))
      VStack(spacing: 10) {
        ForEach(0..<3, id: \.self) { i in
          HStack(spacing: 10) {
            Text("\(counts[i])").font(.system(size: 23, weight: .medium, design: .rounded))
              .foregroundStyle(colors[i]).monospacedDigit()
              .frame(minWidth: 42, alignment: .trailing)
            VStack(alignment: .leading, spacing: 1) {
              Text(names[i]).font(.system(size: 13, weight: .semibold))
              Text(explanations[i]).font(.system(size: 12))
                .foregroundStyle(.white.opacity(0.8))
            }
            Spacer(minLength: 0)
          }
        }
      }
    }.foregroundStyle(.white).padding(17).background(ink, in: RoundedRectangle(cornerRadius: 16))
      .overlay(RoundedRectangle(cornerRadius: 16).strokeBorder(.white.opacity(0.08)))
  }
}

private let about =
  """
  These descriptions are inferred from Skydive’s activity patterns. The underlying contents are encrypted, so individual actions and observations cannot be confirmed.

  Skydive saves typed requests and summaries of speech. A visible task or a 10-minute gap starts a group. The chart counts each linked, unexpired item once.

  Mac activity comes from Skydive’s hourly totals across all sessions. Day and Hour use the latest request in the selected session. Live click labels require Accessibility.

  Sharing copies only the session chart. Mac totals, requests and click labels stay on your Mac.
  """

private struct WindowMaterial: NSViewRepresentable {
  func makeNSView(context: Context) -> NSVisualEffectView {
    let view = NSVisualEffectView()
    view.material = .sidebar
    view.blendingMode = .behindWindow
    return view
  }

  func updateNSView(_ view: NSVisualEffectView, context: Context) {}
}

private final class SessionFilter: ObservableObject {
  @Published var search = ""
}

private struct SessionSidebar: View {
  let entries: [TaskHistory]
  @Binding var selection: String?
  @StateObject private var filter = SessionFilter()

  var body: some View {
    let query = filter.search.trimmingCharacters(in: .whitespacesAndNewlines)
    let matches = entries.filter { query.isEmpty || $0.displayTitle.localizedCaseInsensitiveContains(query) }
    let days = Dictionary(grouping: matches) {
      Calendar.current.startOfDay(for: Date(timeIntervalSince1970: $0.latest.key.created))
    }
    VStack(spacing: 8) {
      HStack {
        Image(systemName: "magnifyingglass").foregroundStyle(.secondary)
        TextField("Search sessions", text: $filter.search).textFieldStyle(.plain)
        if !filter.search.isEmpty {
          Button { filter.search = "" } label: { Image(systemName: "xmark.circle.fill") }
            .buttonStyle(.plain).foregroundStyle(.secondary).accessibilityLabel("Clear search")
        }
      }
      .padding(7).background(.primary.opacity(0.07), in: RoundedRectangle(cornerRadius: 8))
      .padding(.horizontal, 12)
      List(selection: $selection) {
        ForEach(days.keys.sorted(by: >), id: \.self) { day in
          Section(heading(day)) {
            ForEach(days[day] ?? []) { item in
              VStack(alignment: .leading, spacing: 4) {
                Text(verbatim: item.displayTitle).lineLimit(2).fontWeight(.medium)
                Text(Date(timeIntervalSince1970: item.latest.key.created), style: .time)
                  .font(.caption).foregroundStyle(.secondary)
              }
              .padding(.vertical, 5).tag(item.id)
            }
          }
        }
      }
      .listStyle(.sidebar)
      .scrollContentBackground(.hidden)
      .overlay {
        if matches.isEmpty {
          Text(query.isEmpty ? "No sessions" : "No matching sessions").foregroundStyle(.secondary)
        }
      }
    }
    .frame(width: 220)
  }

  private func heading(_ day: Date) -> String {
    if Calendar.current.isDateInToday(day) { return "Today" }
    if Calendar.current.isDateInYesterday(day) { return "Yesterday" }
    return day.formatted(date: .abbreviated, time: .omitted)
  }
}

// Vary the layout width on each frame so the window follows the reveal.
private struct PanelReveal: ViewModifier, Animatable {
  let width: CGFloat
  var progress: CGFloat
  var animatableData: CGFloat {
    get { progress }
    set { progress = newValue }
  }

  func body(content: Content) -> some View {
    content
      .fixedSize(horizontal: true, vertical: false)
      .frame(width: width * progress, alignment: .leading)
      .clipped()
      .opacity(progress)
  }
}

private extension AnyTransition {
  static func reveal(width: CGFloat) -> AnyTransition {
    .modifier(active: PanelReveal(width: width, progress: 0),
              identity: PanelReveal(width: width, progress: 1))
  }
}

struct Widget: View {
  @Environment(\.colorScheme) private var colorScheme
  @Environment(\.accessibilityReduceMotion) private var reduceMotion
  @ObservedObject var model: Model
  var isPopover = false
  @AppStorage("showSessionSidebar") private var showSidebar = true
  private var sidebarVisible: Bool { !isPopover && showSidebar }
  @StateObject private var ui = Controls()
  var entries: [TaskHistory] { model.snapshot.entries }
  var current: TaskHistory? { model.timeline.current }

  var body: some View {
    HStack(alignment: .top, spacing: 0) {
      if sidebarVisible {
        HStack(spacing: 0) {
          SessionSidebar(entries: entries, selection: Binding(
            get: { current?.id },
            set: { id in
              if let entry = entries.first(where: { $0.id == id }) {
                model.timeline.select(entry)
              }
            }
          ))
          Divider().opacity(0.65)
        }
        .transition(.reveal(width: 221))
      }
      summary
        .onGeometryChange(for: CGFloat.self) { $0.size.width } action: { width in
          if !ui.resizing { ui.summaryWidth = width }
        }
        .frame(width: ui.resizing ? ui.summaryWidth : nil)
      if let item = current, ui.expanded == item.id {
        HStack(spacing: 0) {
          Divider().opacity(0.65)
          Details(item: item, snapshot: model.snapshot, session: model.session).id(item.id)
        }
        .transition(.reveal(width: 349))
      }
    }
    .fixedSize(horizontal: isPopover, vertical: isPopover)
    .padding(.top, isPopover ? 16 : 8)
    .background { WindowMaterial().ignoresSafeArea() }
    .onChange(of: current?.id) { _, next in
      if ui.expanded != nil { ui.expanded = next }
    }
    .onDisappear { ui.expanded = nil }
    .task {
      while !Task.isCancelled {
        model.refresh()
        do { try await Task.sleep(for: .seconds(2)) } catch { return }
      }
    }
  }

  // Keep the chart at its user-selected width while the window grows or shrinks.
  private func togglePanel(_ change: () -> Void) {
    ui.resizing = !isPopover
    withAnimation(reduceMotion ? nil : .easeInOut(duration: 0.28), change) {
      ui.resizing = false
    }
  }

  private var summary: some View {
    let chart = current.flatMap { $0.events.isEmpty ? nil : ActivityChart($0) }
    return VStack(alignment: .leading, spacing: 12) {
      HStack {
        if !isPopover {
          Button {
            togglePanel {
              showSidebar.toggle()
            }
          } label: {
            Image(systemName: "sidebar.left").font(.system(size: 16))
          }
          .buttonStyle(.plain).foregroundStyle(.secondary)
          .help(showSidebar ? "Hide sessions" : "Show sessions")
          .accessibilityLabel(showSidebar ? "Hide sessions" : "Show sessions")
          .keyboardShortcut("s", modifiers: [.control, .command])
        }
        Text("What Skydive did").font(.system(size: 25, weight: .semibold)).tracking(-0.6)
          .lineLimit(1).minimumScaleFactor(0.8)
        Spacer(minLength: 4)
        if let chart {
          ChartShare(chart: chart).id(current?.id)
        }
        Button {
          ui.help.toggle()
        } label: {
          Image(systemName: "info.circle").font(.system(size: 16))
        }
        .buttonStyle(.plain).foregroundStyle(.secondary).accessibilityLabel("About the data").help(
          about
        )
        .popover(isPresented: $ui.help) {
          Text(about).padding().frame(width: 285).fixedSize(horizontal: false, vertical: true)
        }
      }
      if let item = current {
        if !sidebarVisible || model.timeline.lastSeen {
          VStack(alignment: .leading, spacing: 6) {
            if entries.count > 1 || (model.timeline.lastSeen && !entries.isEmpty) {
              Menu {
                ForEach(entries) { entry in
                  Button {
                    if ui.expanded == item.id { ui.expanded = entry.id }
                    model.timeline.select(entry)
                  } label: {
                    Text(verbatim: entry.dateLabel + "  ·  " + entry.displayTitle)
                    if entry.id == item.id { Image(systemName: "checkmark") }
                  }
                }
              } label: {
                HStack {
                  Text(verbatim: item.displayTitle).lineLimit(2).multilineTextAlignment(.leading)
                  Spacer()
                  Image(systemName: "chevron.up.chevron.down")
                }.contentShape(Rectangle())
              }.menuStyle(.borderlessButton).menuIndicator(.hidden).fixedSize(
                horizontal: false, vertical: true
              ).font(.headline)
            } else {
              Text(verbatim: item.displayTitle).font(.headline).lineLimit(2)
            }
            HStack(spacing: 5) {
              Text(verbatim: item.dateLabel).layoutPriority(1)
              Spacer()
              if item.additional.isEmpty {
                Text(verbatim: item.first.statusLabel).lineLimit(1)
                if item.first.activated && item.first.end != nil {
                  Text(String(format: "· %.1fs", item.duration)).monospacedDigit()
                }
              }
            }.font(.system(size: 12)).foregroundStyle(.secondary)
          }
        }
        if model.timeline.lastSeen {
          Label("Last seen · Task unavailable on refresh", systemImage: "clock.arrow.circlepath")
            .font(.caption).foregroundStyle(.secondary)
        }
        if !item.first.activated && item.additional.isEmpty {
          Label("No activation time recorded", systemImage: "clock").font(.callout).foregroundStyle(
            .secondary)
        }
        if let chart {
          Trace(item: chart).id(item.id)
            .onDrag { chart.dragImage() }
        } else {
          Text("No linked activity records available.").font(.callout)
        }
      }
      if !model.snapshot.message.isEmpty {
        Text(model.snapshot.message).fixedSize(horizontal: false, vertical: true)
      }
      if entries.isEmpty && model.loading {
        ProgressView("Reading local history…").controlSize(.small)
      }
      ActivityPanel(model: model, anchor: current?.latest.key.created, period: $ui.period)
      if !isPopover { Spacer(minLength: 0) }
      ClickStatus(session: model.session, options: $ui.options)
      HStack {
        if let item = current {
          let open = ui.expanded == item.id
          Button {
            togglePanel {
              ui.expanded = open ? nil : item.id
            }
          } label: {
            Label(
              open ? "Hide details" : "Show summaries & clicks",
              systemImage: open ? "chevron.left" : "chevron.right"
            )
            .font(.system(size: 13, weight: .medium)).padding(.horizontal, 14).padding(.vertical, 8)
            .foregroundStyle(ink).background(leaf, in: Capsule())
          }.buttonStyle(.plain).help(
            open ? "Close the details panel" : "See what you asked and where Skydive clicked"
          )
        }
        Spacer()
        if let wordmark = NSImage(named: "Mint") {
          Image(nsImage: wordmark)
            .renderingMode(.template)
            .resizable()
            .scaledToFit()
            .frame(width: 58, height: 18)
            .foregroundStyle(colorScheme == .dark ? leaf : ink)
            .accessibilityLabel("Mint")
        }
      }
    }
    .padding([.horizontal, .bottom], 20)
    .frame(minWidth: 390, idealWidth: 390, maxWidth: isPopover ? 390 : .infinity)
    .fixedSize(horizontal: false, vertical: isPopover)
  }
}

private struct ActivityPanel: View {
  @ObservedObject var model: Model
  let anchor: Double?
  @Binding var period: InputPeriod
  private let columns = Array(repeating: GridItem(.flexible(), spacing: 6, alignment: .leading), count: 4)

  var body: some View {
    VStack(alignment: .leading, spacing: 10) {
      HStack {
        Label("Mac activity", systemImage: "desktopcomputer").font(.headline)
        Spacer()
        if case .available = model.activity {
          Picker("Period", selection: $period) {
            ForEach(InputPeriod.allCases, id: \.self) { Text($0.rawValue).tag($0) }
          }
          .labelsHidden().pickerStyle(.segmented).controlSize(.small).frame(width: 148)
          .help("Hour and Day follow the latest request in the selected session.")
        }
      }
      switch model.activity {
      case .loading:
        Text("Reading Skydive’s local totals…").font(.callout).foregroundStyle(.secondary)
      case .unavailable:
        HStack {
          Text("Can’t read Skydive’s hourly totals. Check app data access or run a Skydive task.")
            .font(.callout).foregroundStyle(.secondary).fixedSize(horizontal: false, vertical: true)
          Spacer()
          Button("Retry") { model.refreshActivity(force: true) }.controlSize(.small)
        }
      case .available(let data):
        let date = anchor.map { Date(timeIntervalSince1970: $0) } ?? Date()
        let result = data.summary(period, at: date)
        Text(result.label + "  ·  All sessions on this Mac")
          .font(.system(size: 11, weight: .medium)).foregroundStyle(.secondary)
        if result.totals.isEmpty {
          Text("No activity recorded for this period.").font(.callout).foregroundStyle(.secondary)
        } else {
          LazyVGrid(columns: columns, alignment: .leading, spacing: 11) {
            ForEach(InputMetric.allCases, id: \.self) { metric in
              VStack(alignment: .leading, spacing: 1) {
                Text(metric.display(result.totals[metric] ?? 0))
                  .font(.system(size: 18, weight: .semibold, design: .rounded)).monospacedDigit()
                Text(metric.label).font(.system(size: 11)).foregroundStyle(.secondary)
              }
              .lineLimit(1).minimumScaleFactor(0.75).accessibilityElement(children: .combine)
            }
          }
        }
      }
    }
    .padding(14).frame(maxWidth: .infinity, alignment: .leading)
    .background(.primary.opacity(0.045), in: RoundedRectangle(cornerRadius: 15))
    .overlay(RoundedRectangle(cornerRadius: 15).strokeBorder(.primary.opacity(0.08)))
  }
}

private struct Details: View {
  let item: TaskHistory
  let snapshot: Snapshot
  @ObservedObject var session: LiveSession
  var body: some View {
    let byRequest = session.log.grouped(in: snapshot)
    VStack(alignment: .leading, spacing: 12) {
      Text("Summaries & clicks").font(.headline)
      ScrollView {
        LazyVStack(alignment: .leading, spacing: 14) {
          ForEach(item.requests.reversed()) { request in
            RequestRow(entry: request, clicks: byRequest[request.requestID] ?? [])
            Divider().opacity(0.6)
          }
        }.padding(.trailing, 8)
      }
    }
    .padding([.horizontal, .bottom], 20).frame(width: 348).frame(minHeight: 477, maxHeight: .infinity)
  }
}

private struct RequestRow: View {
  let entry: Entry
  let clicks: [ObservedClick]
  @StateObject private var detail = RequestText()
  var body: some View {
    VStack(alignment: .leading, spacing: 6) {
      Text(verbatim: entry.timestamp).monospacedDigit().font(.caption).foregroundStyle(.secondary)
      Text(verbatim: detail.text).textSelection(.enabled)
        .fixedSize(horizontal: false, vertical: true)
      HStack {
        Text(entry.summaryLabel)
        Spacer()
        Text(entry.activated ? entry.statusLabel : "No activation time")
      }.font(.caption).foregroundStyle(.secondary)
      if !clicks.isEmpty { ClickRows(entry: entry, clicks: clicks) }
    }.frame(maxWidth: .infinity, alignment: .leading)
      .task(id: entry.id) {
        let result = await Task.detached(priority: .userInitiated) {
          do { return try LocalHistory.request(for: entry) ?? "No text saved for this task." } catch
          {
            return "Couldn’t read the saved text. Reopen details to try again."
          }
        }.value
        if !Task.isCancelled { detail.text = result }
      }
  }
}

final class Hover: ObservableObject {
  @Published var cursor: Int?
}
final class Controls: ObservableObject {
  @Published var period = InputPeriod.all
  @Published var summaryWidth: CGFloat = 390
  @Published var resizing = false
  @Published var help = false
  @Published var options = false
  @Published var expanded: String?
}

private final class RequestText: ObservableObject {
  @Published var text = "Loading…"
}

private struct ClickStatus: View {
  @ObservedObject var session: LiveSession
  @Binding var options: Bool
  private var color: Color {
    switch session.state {
    case .permission, .unavailable: return .orange
    case .blocked: return .red
    case .ready, .live: return .green
    case .checking, .paused: return .secondary
    }
  }
  private var icon: String {
    switch session.state {
    case .permission, .blocked, .unavailable: return "exclamationmark.triangle.fill"
    case .ready: return "checkmark.circle.fill"
    case .live: return "record.circle.fill"
    case .paused: return "pause.circle.fill"
    case .checking: return "clock"
    }
  }
  var body: some View {
    Button {
      switch session.state {
      case .permission: session.settings()
      case .paused: session.togglePause()
      default: options.toggle()
      }
    } label: {
      HStack(spacing: 6) {
        Image(systemName: icon).foregroundStyle(color)
        Text(session.state.title).fontWeight(.semibold)
        Spacer(minLength: 3)
        Text(session.detail).foregroundStyle(session.state == .permission ? .primary : .secondary)
        Image(systemName: session.state == .permission ? "arrow.up.right" : "chevron.right")
          .font(.system(size: 10, weight: .semibold))
      }.font(.system(size: 12)).monospacedDigit().lineLimit(1)
        .padding(.horizontal, 10).padding(.vertical, 9)
        .background(color.opacity(0.085), in: RoundedRectangle(cornerRadius: 9))
        .contentShape(Rectangle())
    }
    .buttonStyle(.plain)
    .accessibilityLabel(session.state.title + ", " + session.detail)
    .help(
      session.state == .permission
        ? "Accessibility adds labels for new clicks. Skydive’s hourly click totals work without it."
        : "Click capture settings and status"
    )
    .popover(isPresented: $options) {
      VStack(alignment: .leading, spacing: 10) {
        Text(session.state.title).font(.headline)
        Text(session.detail).font(.callout)
        Text(
          "Listens across apps for 60 seconds after Skydive request activity. Only Skydive clicks appear. Control labels can include private text."
        )
        Text("Clicks are matched by time. The last 100 stay in memory until cleared or you quit.")
          .foregroundStyle(.secondary)
        if session.state == .blocked {
          Button("Check macOS permissions") { session.settings() }
        }
        HStack {
          Button(session.state == .paused ? "Resume" : "Pause") {
            session.togglePause()
            options = false
          }
          Spacer()
          Button("Clear clicks") { session.clear() }.disabled(session.log.clicks.isEmpty)
        }.buttonStyle(.bordered)
      }.padding().frame(width: 264).fixedSize(horizontal: false, vertical: true)
    }
  }
}

private struct ClickRows: View {
  let entry: Entry
  let clicks: [ObservedClick]
  var body: some View {
    VStack(alignment: .leading, spacing: 7) {
      HStack(spacing: 5) {
        Image(systemName: "cursorarrow.click")
        Text(clicks.count == 1 ? "1 click" : "\(clicks.count) clicks").fontWeight(.medium)
        Spacer()
        Text("Matched by time").foregroundStyle(.secondary)
      }.font(.caption)
      ForEach(clicks) { click in
        HStack(alignment: .firstTextBaseline, spacing: 7) {
          Text(
            String(format: "+%.1fs", max(0, click.time.timeIntervalSince1970 - entry.key.created))
          )
          .font(.system(size: 10, design: .monospaced)).foregroundStyle(.secondary)
          VStack(alignment: .leading, spacing: 2) {
            Text(verbatim: click.label ?? click.kind).font(.callout.weight(.medium)).lineLimit(2)
            Text(verbatim: click.app + (click.label == nil ? "" : " · " + click.kind))
              .font(.caption).foregroundStyle(.secondary).lineLimit(1)
          }
        }
      }
    }.padding(10).background(.primary.opacity(0.045), in: RoundedRectangle(cornerRadius: 9))
  }
}
