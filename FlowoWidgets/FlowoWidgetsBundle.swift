import SwiftUI
import WidgetKit

// TODO(widget-agent): replace stub with F7 quick-log, budget ring, and jars widgets.
@main
struct FlowoWidgetsBundle: WidgetBundle {
    var body: some Widget {
        FlowoPlaceholderWidget()
    }
}

struct FlowoPlaceholderWidget: Widget {
    var body: some WidgetConfiguration {
        StaticConfiguration(kind: "FlowoPlaceholder", provider: PlaceholderProvider()) { _ in
            VStack(spacing: 4) {
                Text("☁️").font(.system(size: 24))
                Text("Flowo").font(Fonts.nunito(14, .black)).foregroundStyle(Palette.ink)
            }
            .containerBackground(Palette.bg, for: .widget)
        }
        .configurationDisplayName("Flowo")
        .description("Coming soon.")
        .supportedFamilies([.systemSmall])
    }
}

struct PlaceholderEntry: TimelineEntry {
    let date: Date
}

struct PlaceholderProvider: TimelineProvider {
    func placeholder(in context: Context) -> PlaceholderEntry { PlaceholderEntry(date: .now) }
    func getSnapshot(in context: Context, completion: @escaping (PlaceholderEntry) -> Void) {
        completion(PlaceholderEntry(date: .now))
    }
    func getTimeline(in context: Context, completion: @escaping (Timeline<PlaceholderEntry>) -> Void) {
        completion(Timeline(entries: [PlaceholderEntry(date: .now)], policy: .never))
    }
}
