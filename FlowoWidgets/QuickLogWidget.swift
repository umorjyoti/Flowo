import AppIntents
import SwiftData
import SwiftUI
import WidgetKit

// MARK: - F7 · Interactive quick-log widget (category → in-widget keypad → done)

struct QuickLogWidget: Widget {
    var body: some WidgetConfiguration {
        StaticConfiguration(kind: QuickLogDraft.kind, provider: QuickLogProvider()) { entry in
            QuickLogView(entry: entry)
                .containerBackground(entry.state == .input ? Color(light: 0x3D3A34, dark: 0x2E2840) : Palette.bg, for: .widget)
        }
        .configurationDisplayName("quick log")
        .description("log a spend without opening the app.")
        .supportedFamilies([.systemMedium])
        .contentMarginsDisabled()
    }
}

struct QuickLogEntry: TimelineEntry {
    enum State { case resting, input, logged }
    let date: Date
    var state: State
    var snapshot: FlowoSnapshot
    var draftCategory: FlowoSnapshot.CategorySlot?
    var draftAmount: String = ""
    var loggedAmount: Double = 0
    var loggedEmoji: String = "✓"
}

struct QuickLogProvider: TimelineProvider {
    func placeholder(in context: Context) -> QuickLogEntry {
        QuickLogEntry(date: .now, state: .resting, snapshot: FlowoSnapshot())
    }

    func getSnapshot(in context: Context, completion: @escaping (QuickLogEntry) -> Void) {
        Task { @MainActor in
            completion(QuickLogEntry(date: .now, state: .resting, snapshot: FlowoSnapshot.load()))
        }
    }

    func getTimeline(in context: Context, completion: @escaping (Timeline<QuickLogEntry>) -> Void) {
        Task { @MainActor in
            let snap = FlowoSnapshot.load()
            var entries: [QuickLogEntry] = []
            var policy: TimelineReloadPolicy = .after(Calendar.current.startOfDay(for: .now).addingTimeInterval(86_400))

            if QuickLogDraft.loggedUntil > .now {
                entries.append(QuickLogEntry(
                    date: .now, state: .logged, snapshot: snap,
                    loggedAmount: QuickLogDraft.loggedAmount, loggedEmoji: QuickLogDraft.loggedEmoji
                ))
                entries.append(QuickLogEntry(date: QuickLogDraft.loggedUntil, state: .resting, snapshot: snap))
            } else if QuickLogDraft.isActive,
                      let cat = snap.categories.first(where: { $0.id == QuickLogDraft.categoryID })
                        ?? loadCategory(QuickLogDraft.categoryID) {
                entries.append(QuickLogEntry(
                    date: .now, state: .input, snapshot: snap,
                    draftCategory: cat, draftAmount: QuickLogDraft.amount
                ))
                // auto-cancel back to resting when the draft expires
                entries.append(QuickLogEntry(date: QuickLogDraft.expiry, state: .resting, snapshot: snap))
                policy = .after(QuickLogDraft.expiry.addingTimeInterval(1))
            } else {
                entries.append(QuickLogEntry(date: .now, state: .resting, snapshot: snap))
            }
            completion(Timeline(entries: entries, policy: policy))
        }
    }

    @MainActor
    private func loadCategory(_ id: String?) -> FlowoSnapshot.CategorySlot? {
        guard let id, let uuid = UUID(uuidString: id) else { return nil }
        let context = FlowoStore.container().mainContext
        var d = FetchDescriptor<SpendCategory>(predicate: #Predicate { $0.id == uuid })
        d.fetchLimit = 1
        guard let cat = try? context.fetch(d).first else { return nil }
        return .init(id: id, name: cat.name, emoji: cat.emoji, colorKey: cat.colorKey)
    }
}

// MARK: - Intents

struct SelectCategoryIntent: AppIntent {
    static let title: LocalizedStringResource = "Pick category"
    static let isDiscoverable = false

    @Parameter(title: "Category") var id: String

    init() {}
    init(id: String) { self.id = id }

    func perform() async throws -> some IntentResult {
        QuickLogDraft.categoryID = id
        QuickLogDraft.amount = ""
        QuickLogDraft.touch()
        QuickLogDraft.reload()
        return .result()
    }
}

struct KeypadIntent: AppIntent {
    static let title: LocalizedStringResource = "Keypad"
    static let isDiscoverable = false

    @Parameter(title: "Key") var key: String

    init() {}
    init(key: String) { self.key = key }

    func perform() async throws -> some IntentResult {
        var text = QuickLogDraft.amount
        switch key {
        case "⌫": if !text.isEmpty { text.removeLast() }
        case ".": if !text.contains("."), !text.isEmpty { text.append(".") }
        default:
            if text.filter(\.isNumber).count < 6 { text = text == "0" ? key : text + key }
        }
        QuickLogDraft.amount = text
        QuickLogDraft.touch()
        QuickLogDraft.reload()
        return .result()
    }
}

struct ConfirmLogIntent: AppIntent {
    static let title: LocalizedStringResource = "Log spend"
    static let isDiscoverable = false

    init() {}

    @MainActor
    func perform() async throws -> some IntentResult {
        defer {
            QuickLogDraft.clear()
            QuickLogDraft.reload()
        }
        guard let idString = QuickLogDraft.categoryID,
              let uuid = UUID(uuidString: idString),
              let amount = Double(QuickLogDraft.amount), amount > 0 else { return .result() }

        let context = FlowoStore.container().mainContext
        var d = FetchDescriptor<SpendCategory>(predicate: #Predicate { $0.id == uuid })
        d.fetchLimit = 1
        guard let category = try? context.fetch(d).first else { return .result() }

        SpendService.logSpend(amount: amount, category: category, note: "", context: context)
        QuickLogDraft.loggedAmount = amount
        QuickLogDraft.loggedEmoji = category.emoji
        QuickLogDraft.loggedUntil = Date.now.addingTimeInterval(QuickLogDraft.confirmWindow)
        return .result()
    }
}

// MARK: - Views

struct QuickLogView: View {
    let entry: QuickLogEntry

    var body: some View {
        switch entry.state {
        case .resting: resting
        case .input: input
        case .logged: logged
        }
    }

    // resting — 4 category tiles

    private var resting: some View {
        VStack(spacing: 0) {
            HStack(alignment: .firstTextBaseline) {
                Text("TAP TO LOG A SPEND")
                    .font(Fonts.nunito(10.5, .heavy)).tracking(0.3)
                    .foregroundStyle(Palette.inkSoft)
                Spacer()
                Text("today −\(Money.format(entry.snapshot.spentToday))")
                    .font(Fonts.nunito(11, .heavy)).foregroundStyle(Palette.ink)
            }
            HStack(spacing: 9) {
                if entry.snapshot.categories.isEmpty {
                    Link(destination: URL(string: "flowo://add")!) {
                        Text("open flowo to set up categories ☁️")
                            .font(Fonts.nunito(11, .bold)).foregroundStyle(Palette.inkSoft)
                            .frame(maxWidth: .infinity, minHeight: 64)
                    }
                } else {
                    ForEach(entry.snapshot.categories) { cat in
                        Button(intent: SelectCategoryIntent(id: cat.id)) {
                            let c = Palette.category(cat.colorKey)
                            VStack(spacing: 2) {
                                Text(cat.emoji).font(.system(size: 20))
                                Text(cat.name).font(Fonts.nunito(10, .heavy)).foregroundStyle(c.text).lineLimit(1)
                            }
                            .frame(maxWidth: .infinity)
                            .frame(height: 64)
                            .background(c.tint, in: RoundedRectangle(cornerRadius: 20, style: .continuous))
                        }
                        .buttonStyle(.plain)
                    }
                }
            }
            .padding(.top, 12)
            Text("running total keeps you honest at a glance")
                .font(Fonts.nunito(10.5, .bold)).foregroundStyle(Palette.inkFaint)
                .frame(maxWidth: .infinity)
                .padding(.top, 10)
        }
        .padding(16)
    }

    // input — dark keypad

    private var input: some View {
        HStack(spacing: 14) {
            VStack(alignment: .leading, spacing: 0) {
                Text("\(entry.draftCategory?.emoji ?? "") \(entry.draftCategory?.name.uppercased() ?? "")")
                    .font(Fonts.nunito(10.5, .heavy)).foregroundStyle(Color(light: 0xA8A29A, dark: 0x9A92AB))
                HStack(spacing: 2) {
                    Text(amountDisplay)
                        .font(Fonts.nunito(30, .black)).tracking(-0.5)
                        .foregroundStyle(.white)
                        .lineLimit(1).minimumScaleFactor(0.6)
                    RoundedRectangle(cornerRadius: 1.5)
                        .fill(Color(light: 0xC9B8F0, dark: 0xC9B8F0))
                        .frame(width: 3, height: 24)
                }
                .padding(.top, 4)
                Button(intent: ConfirmLogIntent()) {
                    Text("done ✓")
                        .font(Fonts.nunito(12, .black))
                        .foregroundStyle(.white)
                        .frame(maxWidth: .infinity)
                        .frame(height: 34)
                        .background(Palette.lavenderButtonGradient, in: Capsule())
                }
                .buttonStyle(.plain)
                .padding(.top, 10)
            }
            .frame(maxWidth: .infinity, alignment: .leading)

            LazyVGrid(columns: Array(repeating: GridItem(.fixed(34), spacing: 4), count: 3), spacing: 4) {
                ForEach(["1", "2", "3", "4", "5", "6", "7", "8", "9", ".", "0", "⌫"], id: \.self) { key in
                    Button(intent: KeypadIntent(key: key)) {
                        Text(key)
                            .font(Fonts.nunito(13, .heavy))
                            .foregroundStyle(key == "." || key == "⌫" ? Color(light: 0x7D7468, dark: 0x7D7468) : .white)
                            .frame(width: 34, height: 28)
                            .background(
                                key == "." || key == "⌫" ? Color.clear : Color.white.opacity(0.1),
                                in: RoundedRectangle(cornerRadius: 9, style: .continuous)
                            )
                    }
                    .buttonStyle(.plain)
                }
            }
        }
        .padding(EdgeInsets(top: 14, leading: 16, bottom: 14, trailing: 16))
    }

    private var amountDisplay: String {
        entry.draftAmount.isEmpty ? Money.symbol() : Money.symbol() + entry.draftAmount
    }

    // logged — confirmation with static confetti

    private var logged: some View {
        ZStack {
            confettiBits
            VStack(spacing: 4) {
                Text(entry.loggedEmoji).font(.system(size: 30))
                Text("−\(Money.format(entry.loggedAmount)) logged ✓")
                    .font(Fonts.nunito(15, .black)).foregroundStyle(Palette.ink)
                Text(loggedCaption)
                    .font(Fonts.nunito(11, .bold)).foregroundStyle(Palette.inkFaint)
            }
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .padding(16)
    }

    private var loggedCaption: String {
        var caption = "today −\(Money.format(entry.snapshot.spentToday))"
        if entry.snapshot.leftToday > 0 { caption += " · \(Money.format(entry.snapshot.leftToday)) left" }
        if entry.snapshot.streak > 0 { caption += " · streak safe 🔥" }
        return caption
    }

    private var confettiBits: some View {
        GeometryReader { geo in
            ForEach(0..<8, id: \.self) { i in
                let hexes: [UInt32] = [0x9D8CE0, 0xE88F5E, 0x5FAE7D, 0xE8A8BE, 0xE8CF7A, 0x8FD4AC]
                RoundedRectangle(cornerRadius: 2)
                    .fill(Color(light: hexes[i % hexes.count], dark: hexes[i % hexes.count]))
                    .frame(width: i.isMultiple(of: 2) ? 7 : 9, height: i.isMultiple(of: 3) ? 8 : 12)
                    .rotationEffect(.degrees(Double(i) * 47))
                    .position(
                        x: geo.size.width * [0.12, 0.28, 0.45, 0.6, 0.75, 0.88, 0.2, 0.68][i],
                        y: geo.size.height * [0.15, 0.32, 0.12, 0.28, 0.18, 0.35, 0.75, 0.8][i]
                    )
            }
        }
        .allowsHitTesting(false)
    }
}
