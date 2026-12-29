import AppKit
import SwiftUI
import UniformTypeIdentifiers

// Only aggregate chart bins and relative duration enter the share flow.
struct ActivityChart {
  let bins: [[Int]]
  let span: Int
  var counts: [Int] { (0..<3).map { i in bins.reduce(0) { $0 + $1[i] } } }

  init(_ task: TaskHistory) {
    bins = task.bins
    span = task.span
  }

  var caption: String {
    let total = counts.reduce(0, +)
    let commands = counts[0]
    return
      "I tracked a Skydive task with Mint. Skydive logged \(total) \(total == 1 ? "event" : "events"), including \(commands) \(commands == 1 ? "command" : "commands").\n\nhttps://skydive.mint.security"
  }

  @MainActor func png() -> Data? {
    let renderer = ImageRenderer(content: Trace(item: self).frame(width: 480))
    renderer.scale = 2
    guard let image = renderer.cgImage else { return nil }
    return NSBitmapImageRep(cgImage: image).representation(using: .png, properties: [:])
  }

  @MainActor func dragImage() -> NSItemProvider {
    let provider = NSItemProvider()
    provider.suggestedName = "Skydive-Tracker.png"
    if let data = png() {
      provider.registerDataRepresentation(
        forTypeIdentifier: UTType.png.identifier, visibility: .all
      ) { done in
        done(data, nil)
        return nil
      }
    }
    return provider
  }
}

enum Destination: String, CaseIterable {
  case linkedIn = "LinkedIn"
  case x = "X"

  func composer(_ caption: String) -> URL? {
    var parts = URLComponents()
    parts.scheme = "https"
    parts.host = self == .linkedIn ? "www.linkedin.com" : "x.com"
    parts.path = self == .linkedIn ? "/feed/" : "/intent/tweet"
    var items: [URLQueryItem] = []
    if self == .linkedIn { items.append(URLQueryItem(name: "shareActive", value: "true")) }
    items.append(URLQueryItem(name: "text", value: caption))
    parts.queryItems = items
    return parts.url
  }
}

private final class ShareState: ObservableObject {
  @Published var presented = false
  @Published var hovering = false
  @Published var notice = ""
}

struct ChartShare: View {
  let chart: ActivityChart
  @StateObject private var menu = ShareState()
  private let pasteHint = "Paste the image with ⌘V"

  private func copyImage() -> Bool {
    guard let data = chart.png() else { return false }
    let pb = NSPasteboard.general
    pb.clearContents()
    return pb.setData(data, forType: .png)
  }

  private func draft(_ site: Destination) {
    guard copyImage() else {
      menu.notice = "Couldn’t copy the chart."
      return
    }
    guard let url = site.composer(chart.caption), NSWorkspace.shared.open(url) else {
      menu.notice = "Chart copied. Couldn’t open the browser."
      return
    }
    menu.notice = ""
  }

  private func save() {
    guard let data = chart.png() else {
      menu.notice = "Couldn’t render the chart."
      return
    }
    let panel = NSSavePanel()
    panel.allowedContentTypes = [.png]
    panel.nameFieldStringValue = "Skydive-Tracker.png"
    guard panel.runModal() == .OK, let url = panel.url else { return }
    do {
      try data.write(to: url, options: .atomic)
      menu.notice = "Chart saved."
    } catch { menu.notice = "Couldn’t save the chart." }
  }

  private func action<Icon: View>(
    _ name: String, perform: @escaping () -> Void, @ViewBuilder icon: () -> Icon
  ) -> some View {
    Button {
      menu.presented = false
      perform()
    } label: {
      icon().frame(width: 28, height: 28).contentShape(Rectangle())
    }.buttonStyle(.borderless).help(name).accessibilityLabel(name)
  }

  var body: some View {
    Button {
      menu.presented.toggle()
    } label: {
      Image(systemName: "square.and.arrow.up")
        .font(.system(size: 13, weight: .medium))
        .frame(width: 26, height: 26).contentShape(Rectangle())
    }
    .buttonStyle(.plain)
    .foregroundStyle(menu.presented ? Color.primary : Color.secondary)
    .accessibilityLabel("Share chart")
    .accessibilityHint(pasteHint)
    .onHover { menu.hovering = $0 }
    .task(id: menu.notice) {
      guard !menu.notice.isEmpty else { return }
      do { try await Task.sleep(for: .seconds(3)) } catch { return }
      menu.notice = ""
    }
    .overlay(alignment: .trailing) {
      if (menu.hovering || !menu.notice.isEmpty) && !menu.presented {
        Text(menu.notice.isEmpty ? pasteHint : menu.notice).font(.system(size: 11, weight: .medium))
          .fixedSize()
          .padding(.horizontal, 10).padding(.vertical, 5)
          .background(.regularMaterial, in: Capsule())
          .offset(x: -32, y: 26).allowsHitTesting(false)
      }
    }
    .popover(isPresented: $menu.presented, arrowEdge: .leading) {
      VStack(spacing: 2) {
        HStack(spacing: 4) {
          action("Draft on LinkedIn and copy chart", perform: { draft(.linkedIn) }) {
            Image(nsImage: NSImage(named: "linkedin") ?? NSImage()).renderingMode(.original)
              .resizable().scaledToFit()
              .frame(width: 19, height: 19).background(.white).clipShape(
                RoundedRectangle(cornerRadius: 2))
          }
          action("Draft on X and copy chart", perform: { draft(.x) }) {
            Image(nsImage: NSImage(named: "x") ?? NSImage()).renderingMode(.template).resizable()
              .scaledToFit().frame(width: 16, height: 16)
          }
          Divider().frame(height: 16).padding(.horizontal, 3)
          action(
            "Copy chart", perform: { menu.notice = copyImage() ? "Chart copied." : "Copy failed." }
          ) {
            Image(systemName: "doc.on.doc")
          }
          action(
            "Copy caption",
            perform: {
              NSPasteboard.general.clearContents()
              menu.notice =
                NSPasteboard.general.setString(chart.caption, forType: .string)
                ? "Caption copied." : "Copy failed."
            }
          ) { Image(systemName: "text.quote") }
          action("Save PNG…", perform: save) { Image(systemName: "arrow.down.to.line") }
        }.foregroundStyle(.primary).font(.system(size: 14))
        Text(pasteHint).font(.system(size: 11, weight: .medium)).fixedSize()
          .foregroundStyle(.primary).padding(.bottom, 3)
      }.padding(7)
    }
  }
}
