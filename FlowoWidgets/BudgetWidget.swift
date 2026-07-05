import SwiftUI
import WidgetKit

// MARK: - Budget widget: today's ring (small) + month bar (medium) + lock screen

struct BudgetWidget: Widget {
    var body: some WidgetConfiguration {
        StaticConfiguration(kind: "FlowoBudget", provider: BudgetProvider()) { entry in
            BudgetWidgetView(entry: entry)
                .containerBackground(Palette.bg, for: .widget)
                .widgetURL(URL(string: "flowo://add"))
        }
        .configurationDisplayName("daily budget")
        .description("today's spend vs your daily budget.")
        .supportedFamilies([.systemSmall, .systemMedium, .accessoryCircular])
    }
}

struct BudgetEntry: TimelineEntry {
    let date: Date
    var snapshot: FlowoSnapshot
}

struct BudgetProvider: TimelineProvider {
    func placeholder(in context: Context) -> BudgetEntry {
        BudgetEntry(date: .now, snapshot: FlowoSnapshot())
    }

    func getSnapshot(in context: Context, completion: @escaping (BudgetEntry) -> Void) {
        Task { @MainActor in
            completion(BudgetEntry(date: .now, snapshot: FlowoSnapshot.load()))
        }
    }

    func getTimeline(in context: Context, completion: @escaping (Timeline<BudgetEntry>) -> Void) {
        Task { @MainActor in
            let midnight = Calendar.current.startOfDay(for: .now).addingTimeInterval(86_400)
            completion(Timeline(
                entries: [BudgetEntry(date: .now, snapshot: FlowoSnapshot.load())],
                policy: .after(midnight)
            ))
        }
    }
}

struct BudgetWidgetView: View {
    @Environment(\.widgetFamily) private var family
    let entry: BudgetEntry

    private var allowance: Double { entry.snapshot.spentToday + max(entry.snapshot.leftToday, 0) }
    private var over: Bool { entry.snapshot.leftToday < 0 }
    private var ringProgress: Double {
        allowance > 0 ? min(entry.snapshot.spentToday / allowance, 1) : (entry.snapshot.spentToday > 0 ? 1 : 0)
    }

    var body: some View {
        switch family {
        case .accessoryCircular:
            Gauge(value: ringProgress) {
                Image(systemName: "cloud.fill")
            } currentValueLabel: {
                Text(Money.compact(max(entry.snapshot.leftToday, 0)))
                    .font(Fonts.nunito(12, .black))
            }
            .gaugeStyle(.accessoryCircularCapacity)
        case .systemMedium:
            HStack(spacing: 18) {
                ring
                monthColumn
            }
            .padding(16)
        default:
            ring.padding(14)
        }
    }

    private var ring: some View {
        ZStack {
            Circle()
                .stroke(over ? Palette.peachTint : Palette.lavenderTint, lineWidth: 11)
            Circle()
                .trim(from: 0, to: ringProgress)
                .stroke(
                    over ? Palette.peach : Palette.lavender,
                    style: StrokeStyle(lineWidth: 11, lineCap: .round)
                )
                .rotationEffect(.degrees(-90))
            VStack(spacing: 0) {
                Text(over ? "over" : Money.format(max(entry.snapshot.leftToday, 0)))
                    .font(Fonts.nunito(over ? 13 : 15, .black))
                    .foregroundStyle(Palette.ink)
                    .lineLimit(1).minimumScaleFactor(0.6)
                Text(over ? "still counts" : "left today")
                    .font(Fonts.nunito(10, .bold)).foregroundStyle(Palette.inkFaint)
            }
            .padding(.horizontal, 16)
        }
    }

    private var monthColumn: some View {
        VStack(alignment: .leading, spacing: 0) {
            Text("balance this month")
                .font(Fonts.nunito(10.5, .heavy)).tracking(0.3)
                .foregroundStyle(Palette.inkSoft)
            Text(Money.format(entry.snapshot.balance))
                .font(Fonts.nunito(22, .black)).foregroundStyle(Palette.ink)
                .lineLimit(1).minimumScaleFactor(0.7)
                .padding(.top, 2)
            GeometryReader { geo in
                ZStack(alignment: .leading) {
                    Capsule().fill(Palette.mintTint)
                    Capsule()
                        .fill(Palette.mint)
                        .frame(width: geo.size.width * (entry.snapshot.monthTotal > 0
                            ? min(entry.snapshot.monthSpent / entry.snapshot.monthTotal, 1) : 0))
                }
            }
            .frame(height: 8)
            .padding(.top, 10)
            Text("spent \(Money.compact(entry.snapshot.monthSpent)) of \(Money.compact(entry.snapshot.monthTotal))")
                .font(Fonts.nunito(10.5, .bold)).foregroundStyle(Palette.inkFaint)
                .padding(.top, 6)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
    }
}
