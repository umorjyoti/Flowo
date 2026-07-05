import SwiftUI
import WidgetKit

// MARK: - Jars widget: up to 3 jars with fill progress

struct JarsWidget: Widget {
    var body: some WidgetConfiguration {
        StaticConfiguration(kind: "FlowoJars", provider: JarsProvider()) { entry in
            JarsWidgetView(entry: entry)
                .containerBackground(Palette.bg, for: .widget)
                .widgetURL(URL(string: "flowo://"))
        }
        .configurationDisplayName("savings jars")
        .description("watch your jars fill up.")
        .supportedFamilies([.systemMedium])
    }
}

struct JarsEntry: TimelineEntry {
    let date: Date
    var snapshot: FlowoSnapshot
}

struct JarsProvider: TimelineProvider {
    func placeholder(in context: Context) -> JarsEntry {
        JarsEntry(date: .now, snapshot: FlowoSnapshot())
    }

    func getSnapshot(in context: Context, completion: @escaping (JarsEntry) -> Void) {
        Task { @MainActor in
            completion(JarsEntry(date: .now, snapshot: FlowoSnapshot.load()))
        }
    }

    func getTimeline(in context: Context, completion: @escaping (Timeline<JarsEntry>) -> Void) {
        Task { @MainActor in
            let midnight = Calendar.current.startOfDay(for: .now).addingTimeInterval(86_400)
            completion(Timeline(
                entries: [JarsEntry(date: .now, snapshot: FlowoSnapshot.load())],
                policy: .after(midnight)
            ))
        }
    }
}

struct JarsWidgetView: View {
    let entry: JarsEntry

    var body: some View {
        VStack(alignment: .leading, spacing: 10) {
            Text("your jars 🫙")
                .font(Fonts.nunito(12, .black)).foregroundStyle(Palette.ink)
            if entry.snapshot.jars.isEmpty {
                Text("no jars yet — dream something up ✨")
                    .font(Fonts.nunito(12, .bold)).foregroundStyle(Palette.inkSoft)
                    .frame(maxWidth: .infinity, maxHeight: .infinity)
            } else {
                ForEach(entry.snapshot.jars) { jar in
                    let c = Palette.category(jar.colorKey)
                    HStack(spacing: 10) {
                        Text(jar.emoji).font(.system(size: 16))
                        VStack(alignment: .leading, spacing: 3) {
                            HStack {
                                Text(jar.name)
                                    .font(Fonts.nunito(12, .heavy)).foregroundStyle(Palette.ink)
                                    .lineLimit(1)
                                Spacer()
                                Text("\(Money.compact(jar.saved)) / \(Money.compact(jar.goal))")
                                    .font(Fonts.nunito(10, .bold)).foregroundStyle(Palette.inkFaint)
                            }
                            GeometryReader { geo in
                                ZStack(alignment: .leading) {
                                    Capsule().fill(c.text.opacity(0.12))
                                    Capsule().fill(c.bar).frame(width: geo.size.width * jar.progress)
                                }
                            }
                            .frame(height: 6)
                        }
                    }
                }
                Spacer(minLength: 0)
            }
        }
        .padding(16)
    }
}
