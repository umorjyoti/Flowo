import SwiftUI
import SwiftData

// MARK: - F6 · Insights (tab 3) — monthly overview + one-tap insight action

struct InsightsView: View {
    @Environment(\.modelContext) private var context
    @Environment(AppSettings.self) private var settings

    @Query(filter: #Predicate<Txn> { $0.deletedAt == nil }, sort: \Txn.date)
    private var txns: [Txn]
    @Query(filter: #Predicate<Jar> { $0.deletedAt == nil }, sort: \Jar.createdAt)
    private var jars: [Jar]

    @State private var selectedMonth = Calendar.current.startOfMonth(for: .now)

    private var currentMonth: Date { Calendar.current.startOfMonth(for: .now) }
    private var stats: Ledger.MonthStats { Ledger.stats(for: selectedMonth, txns: txns, settings: settings) }
    private var totals: [(name: String, emoji: String, colorKey: String, total: Double)] {
        Array(Ledger.categoryTotals(for: selectedMonth, txns: txns).prefix(6))
    }
    private var hasData: Bool { stats.added > 0 || stats.spent > 0 || !totals.isEmpty }

    var body: some View {
        ScrollView(showsIndicators: false) {
            VStack(alignment: .leading, spacing: 18) {
                header.riseIn(0)
                if hasData {
                    statsRow.riseIn(0.1)
                    SpendTrendCard(txns: txns).riseIn(0.2)
                    whereItWent.riseIn(0.3)
                    insightCard.riseIn(0.4)
                } else {
                    // trend spans all history, so show it even when this month is empty
                    SpendTrendCard(txns: txns).riseIn(0.1)
                    emptyState.riseIn(0.2)
                }
            }
            .padding(.horizontal, 22)
            .padding(.bottom, 120)
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .background(Palette.bg)
    }

    // MARK: header + month pager

    private var header: some View {
        VStack(alignment: .leading, spacing: 12) {
            Text("\(InsightsKit.monthLong(selectedMonth))")
                .nunito(26, .black).foregroundStyle(Palette.ink)
            monthPager
        }
        .padding(.top, 10)
    }

    private var canGoNext: Bool { selectedMonth < currentMonth }

    private func move(_ step: Int) {
        guard let next = Calendar.current.date(byAdding: .month, value: step, to: selectedMonth) else { return }
        if next > currentMonth { return }
        Haptics.selection()
        withAnimation(.springFast) { selectedMonth = next }
    }

    private var monthPager: some View {
        let prev = Calendar.current.date(byAdding: .month, value: -1, to: selectedMonth)!
        let next = Calendar.current.date(byAdding: .month, value: 1, to: selectedMonth)!
        return HStack(spacing: 10) {
            Button { move(-1) } label: {
                Text("‹").nunito(14, .black).foregroundStyle(Palette.inkSoft)
            }
            .buttonStyle(.pressable)

            HStack(spacing: 6) {
                Text(InsightsKit.monthShort(prev)).foregroundStyle(Palette.inkFaint)
                Text("·").foregroundStyle(Palette.inkFaint)
                Text(InsightsKit.monthShort(selectedMonth)).foregroundStyle(Palette.lavenderText)
                Text("·").foregroundStyle(Palette.inkFaint)
                Text(InsightsKit.monthShort(next)).foregroundStyle(canGoNext ? Palette.inkFaint : Palette.inkFaint.opacity(0.4))
            }
            .nunito(12, .heavy)

            Button { move(1) } label: {
                Text("›").nunito(14, .black).foregroundStyle(canGoNext ? Palette.inkSoft : Palette.inkFaint.opacity(0.35))
            }
            .buttonStyle(.pressable)
            .disabled(!canGoNext)
        }
        .padding(.horizontal, 14).padding(.vertical, 9)
        .background(Palette.chip, in: Capsule())
    }

    // MARK: stat cards

    private var statsRow: some View {
        HStack(spacing: 12) {
            statCard("OPENED WITH", Money.format(stats.openedWith), Palette.ink)
            statCard("ADDED", "+" + Money.format(stats.added), Palette.mint)
            statCard("SPENT", "−" + Money.format(stats.spent), Palette.peach)
        }
    }

    private func statCard(_ caption: String, _ value: String, _ color: Color) -> some View {
        SoftCard(radius: 22, padding: 14) {
            VStack(alignment: .leading, spacing: 8) {
                Text(caption).nunito(11, .heavy).foregroundStyle(Palette.inkSoft)
                Text(value).nunito(19, .black).foregroundStyle(color)
                    .lineLimit(1).minimumScaleFactor(0.6)
            }
            .frame(maxWidth: .infinity, alignment: .leading)
        }
    }

    // MARK: where it went

    private var whereItWent: some View {
        SoftCard(radius: 26, padding: 18) {
            VStack(alignment: .leading, spacing: 16) {
                Text("where it went").nunito(15, .black).foregroundStyle(Palette.ink)
                let maxTotal = totals.first?.total ?? 1
                ForEach(Array(totals.enumerated()), id: \.element.name) { i, cat in
                    NavigationLink {
                        CategoryTxnList(categoryName: cat.name, emoji: cat.emoji,
                                        colorKey: cat.colorKey, month: selectedMonth,
                                        rows: rows(for: cat.name))
                    } label: {
                        barRow(cat, maxTotal: maxTotal, delay: 0.4 + 0.1 * Double(i))
                    }
                    .buttonStyle(.pressable)
                }
            }
            .frame(maxWidth: .infinity, alignment: .leading)
        }
    }

    private func barRow(_ cat: (name: String, emoji: String, colorKey: String, total: Double),
                        maxTotal: Double, delay: Double) -> some View {
        VStack(spacing: 7) {
            HStack {
                Text("\(cat.emoji) \(cat.name)").nunito(12.5, .heavy).foregroundStyle(Palette.ink)
                Spacer()
                Text(Money.format(cat.total)).nunito(12.5, .heavy).foregroundStyle(Palette.ink)
            }
            AnimatedBar(progress: maxTotal > 0 ? cat.total / maxTotal : 0,
                        color: Palette.category(cat.colorKey).bar,
                        track: Palette.ink.opacity(0.06),
                        height: 9, delay: delay)
        }
        .contentShape(Rectangle())
    }

    private func rows(for name: String) -> [Txn] {
        let cal = Calendar.current
        let start = cal.startOfMonth(for: selectedMonth)
        let end = cal.date(byAdding: .month, value: 1, to: start)!
        return txns.filter { !$0.isIncome && $0.categoryName == name && $0.date >= start && $0.date < end }
            .sorted { $0.date > $1.date }
    }

    // MARK: insight card (compare vs previous month)

    private var insightCard: some View {
        SoftCard(radius: 24, padding: 18) {
            HStack(alignment: .top, spacing: 14) {
                Image(systemName: "sparkles")
                    .font(.system(size: 22, weight: .semibold))
                    .foregroundStyle(Palette.lavender)
                    .bobble()
                insightBody
                Spacer(minLength: 0)
            }
        }
        .background(Palette.lavenderTint, in: RoundedRectangle(cornerRadius: 24, style: .continuous))
    }

    /// Biggest per-category % drop vs the previous month (own history only).
    private var biggestDrop: (name: String, pct: Int, amount: Double)? {
        let prevMonth = Calendar.current.date(byAdding: .month, value: -1, to: selectedMonth)!
        let prev = Dictionary(uniqueKeysWithValues:
            Ledger.categoryTotals(for: prevMonth, txns: txns).map { ($0.name, $0.total) })
        var best: (name: String, pct: Int, amount: Double)?
        for cat in totals {
            guard let was = prev[cat.name], was > cat.total else { continue }
            let drop = was - cat.total
            let pct = Int(((drop / was) * 100).rounded())
            guard pct > 0 else { continue }
            if best == nil || drop > best!.amount { best = (cat.name, pct, drop) }
        }
        return best
    }

    private var roundUpJar: Jar? {
        jars.first { $0.id.uuidString == settings.roundUpJarID } ?? jars.first
    }

    @ViewBuilder private var insightBody: some View {
        if let drop = biggestDrop {
            let prevName = InsightsKit.monthShort(Calendar.current.date(byAdding: .month, value: -1, to: selectedMonth)!)
            if let jar = roundUpJar {
                Button { topUp(drop.amount, jar: jar) } label: {
                    (Text("you spent ")
                        + Text("\(drop.pct)% less on \(drop.name)").font(Fonts.nunito(13, .heavy))
                        + Text(" than \(prevName). that's ")
                        + Text(Money.format(drop.amount)).font(Fonts.nunito(13, .heavy))
                        + Text(" that could top up a jar. ")
                        + Text("move it →").font(Fonts.nunito(13, .heavy)).underline())
                        .nunito(13, .bold)
                        .foregroundStyle(Palette.lavenderText)
                        .multilineTextAlignment(.leading)
                        .fixedSize(horizontal: false, vertical: true)
                }
                .buttonStyle(.pressable)
            } else {
                (Text("you spent ")
                    + Text("\(drop.pct)% less on \(drop.name)").font(Fonts.nunito(13, .heavy))
                    + Text(" than \(prevName). that's ")
                    + Text(Money.format(drop.amount)).font(Fonts.nunito(13, .heavy))
                    + Text(" you kept"))
                    .nunito(13, .bold)
                    .foregroundStyle(Palette.lavenderText)
                    .fixedSize(horizontal: false, vertical: true)
            }
        } else {
            Text("first month — every log makes this smarter")
                .nunito(13, .bold)
                .foregroundStyle(Palette.lavenderText)
                .fixedSize(horizontal: false, vertical: true)
        }
    }

    private func topUp(_ amount: Double, jar: Jar) {
        Haptics.soft()
        SpendService.topUpJar(jar, amount: amount, context: context)
        ToastCenter.shared.show(emoji: "sf:checkmark.circle.fill",
                                message: "tucked away! +\(Money.format(amount)) \(jar.name)")
    }

    // MARK: empty state

    private var emptyState: some View {
        VStack(spacing: 16) {
            Image(systemName: "chart.bar.fill")
                .font(.system(size: 44, weight: .semibold))
                .foregroundStyle(Palette.lavender)
                .bobble()
            Text("nothing logged in \(InsightsKit.monthShort(selectedMonth)) yet")
                .nunito(16, .bold).foregroundStyle(Palette.ink)
                .multilineTextAlignment(.center)
            Text("log a spend or two and this fills with your flow")
                .nunito(13, .semibold).foregroundStyle(Palette.inkSoft)
                .multilineTextAlignment(.center)
        }
        .frame(maxWidth: .infinity, minHeight: 420)
    }
}

// MARK: - Filtered transaction list (category + month)

private struct CategoryTxnList: View {
    let categoryName: String
    let emoji: String
    let colorKey: String
    let month: Date
    let rows: [Txn]

    private var groups: [(day: Date, txns: [Txn])] {
        let cal = Calendar.current
        let grouped = Dictionary(grouping: rows) { cal.startOfDay(for: $0.date) }
        return grouped.map { (day: $0.key, txns: $0.value.sorted { $0.date > $1.date }) }
            .sorted { $0.day > $1.day }
    }

    var body: some View {
        ScrollView(showsIndicators: false) {
            VStack(alignment: .leading, spacing: 18) {
                VStack(alignment: .leading, spacing: 2) {
                    Text("\(emoji) \(categoryName)").nunito(24, .black).foregroundStyle(Palette.ink)
                    Text(InsightsKit.monthLong(month)).nunito(13, .semibold).foregroundStyle(Palette.inkSoft)
                }
                .padding(.top, 8)

                ForEach(groups, id: \.day) { group in
                    VStack(alignment: .leading, spacing: 8) {
                        Text(InsightsKit.dayHeader(group.day))
                            .nunito(11, .heavy).foregroundStyle(Palette.inkSoft)
                        ForEach(group.txns) { txn in
                            row(txn)
                        }
                    }
                }
            }
            .padding(.horizontal, 22)
            .padding(.bottom, 40)
        }
        .background(Palette.bg)
        .navigationTitle(categoryName)
        .navigationBarTitleDisplayMode(.inline)
    }

    private func row(_ txn: Txn) -> some View {
        SoftCard(radius: 18, padding: 12) {
            HStack(spacing: 12) {
                EmojiIcon(emoji: txn.categoryEmoji, tint: Palette.category(colorKey).tint)
                VStack(alignment: .leading, spacing: 2) {
                    Text(txn.note.isEmpty ? txn.categoryName : txn.note)
                        .nunito(14.5, .heavy).foregroundStyle(Palette.ink).lineLimit(1)
                    Text(InsightsKit.timeShort(txn.date))
                        .nunito(11.5, .semibold).foregroundStyle(Palette.inkSoft)
                }
                Spacer()
                Text(Money.signed(txn.amount, isIncome: txn.isIncome))
                    .nunito(15, .black)
                    .foregroundStyle(txn.isIncome ? Palette.mint : Palette.ink)
            }
        }
    }
}

// MARK: - Local date formatting (kept in-folder; shared files frozen)

enum InsightsKit {
    private static func fmt(_ template: String) -> DateFormatter {
        let f = DateFormatter(); f.dateFormat = template; return f
    }
    static func monthLong(_ d: Date) -> String { fmt("MMMM").string(from: d).lowercased() }
    static func monthShort(_ d: Date) -> String { fmt("MMM").string(from: d).lowercased() }
    static func dayHeader(_ d: Date) -> String { fmt("EEE, MMM d").string(from: d).lowercased() }
    static func timeShort(_ d: Date) -> String { fmt("h:mm a").string(from: d).lowercased() }
}
