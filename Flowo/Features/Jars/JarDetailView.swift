import SwiftUI
import SwiftData

// MARK: - F4 · Jar detail

struct JarDetailView: View {
    @Bindable var jar: Jar
    @Environment(\.modelContext) private var context
    @Environment(\.dismiss) private var dismiss

    @State private var sheet: Sheet?
    @State private var showEditor = false
    @State private var celebrating = false

    private enum Sheet: Identifiable {
        case topUp, withdraw
        var id: Int { self == .topUp ? 0 : 1 }
    }

    private var c: Palette.CategoryColors { Palette.category(jar.colorKey) }

    var body: some View {
        ZStack {
            c.tint.ignoresSafeArea()
            Blob(color: .white.opacity(0.4), size: 200, period: 10)
                .offset(x: 130, y: -240)
                .allowsHitTesting(false)

            ScrollView(showsIndicators: false) {
                VStack(spacing: 0) {
                    topBar.riseIn(0)
                    hero.riseIn(0.1)
                    historySheet.riseIn(0.2)
                }
            }
            .ignoresSafeArea(edges: .bottom)

            if celebrating { completionOverlay }
        }
        .navigationBarBackButtonHidden(true)
        .toolbar(.hidden, for: .navigationBar)
        .sheet(item: $sheet) { which in
            JarAmountSheet(jar: jar, withdraw: which == .withdraw) { amount in
                confirm(amount: amount, withdraw: which == .withdraw)
            }
        }
        .sheet(isPresented: $showEditor) { JarEditorSheet(jar: jar) }
    }

    // MARK: top bar

    private var topBar: some View {
        HStack {
            circleButton("‹") { Haptics.selection(); dismiss() }
            Spacer()
            Text(jar.name).nunito(16, .heavy).foregroundStyle(c.text)
            Spacer()
            Menu {
                Button("rename") { showEditor = true }
                Button("change goal") { showEditor = true }
                Button("delete jar", role: .destructive) { deleteJar() }
            } label: {
                Text("⋯").nunito(15, .heavy).foregroundStyle(c.text)
                    .frame(width: 38, height: 38)
                    .background(Color.white.opacity(0.6), in: Circle())
            }
        }
        .padding(.horizontal, 24)
        .padding(.top, 64)
    }

    private func circleButton(_ glyph: String, action: @escaping () -> Void) -> some View {
        Button(action: action) {
            Text(glyph).nunito(16, .heavy).foregroundStyle(c.text)
                .frame(width: 38, height: 38)
                .background(Color.white.opacity(0.6), in: Circle())
                .contentShape(Circle())
        }
        .buttonStyle(.pressable)
    }

    // MARK: hero

    private var hero: some View {
        VStack(spacing: 0) {
            Text(jar.emoji).font(.system(size: 56)).bobble()
            AmountText(value: jar.saved, font: Fonts.nunito(44, .black))
                .foregroundStyle(c.text)
                .padding(.top, 8)
            Text(heroSubtitle)
                .nunito(13.5, .bold).foregroundStyle(c.text.opacity(0.75))
                .padding(.top, 4)
            AnimatedBar(progress: jar.progress, color: c.bar, track: c.text.opacity(0.15), height: 12, gradient: true)
                .padding(.horizontal, 60)
                .padding(.top, 18)
            if let status = statusLine {
                Text(status)
                    .nunito(12.5, .heavy).foregroundStyle(c.text)
                    .multilineTextAlignment(.center)
                    .padding(.horizontal, 32)
                    .padding(.top, 12)
            }
        }
        .padding(.top, 24)
    }

    private var heroSubtitle: String {
        var parts = ["of \(Money.format(jar.goal))", "\(Int(jar.progress * 100))%"]
        if let target = jar.targetDate { parts.append(JarKit.monthYear(target)) }
        return parts.joined(separator: " · ")
    }

    /// "₹115/day keeps you on track — you're 6 days ahead" (omitted with no target date).
    private var statusLine: String? {
        guard let perDay = jar.perDayToTarget else { return nil }
        let cal = Calendar.current
        let elapsed = max(cal.dateComponents([.day], from: jar.createdAt, to: .now).day ?? 0, 0)
        let totalDays = max(cal.dateComponents([.day], from: jar.createdAt, to: jar.targetDate ?? .now).day ?? 1, 1)
        let expected = jar.goal / Double(totalDays) * Double(elapsed)
        let daysAhead = Int(((jar.saved - expected) / perDay).rounded())
        if daysAhead >= 0 {
            return "\(JarKit.perDayLabel(perDay)) keeps you on track — you're \(daysAhead) days ahead"
        }
        return "\(JarKit.perDayLabel(perDay)) gets you back on track"
    }

    // MARK: history

    private var historySheet: some View {
        VStack(alignment: .leading, spacing: 12) {
            Text("how it filled up").nunito(14, .heavy).foregroundStyle(Palette.ink)

            let rows = HistoryRow.build(from: jar)
            if rows.isEmpty {
                Text("no drops yet — top it up to get going")
                    .nunito(13, .semibold).foregroundStyle(Palette.inkSoft)
                    .padding(.vertical, 8)
            } else {
                ForEach(rows) { row in
                    SoftCard(radius: 18, padding: 0) {
                        HStack(spacing: 12) {
                            Image(systemName: row.emoji)
                                .font(.system(size: 14, weight: .semibold))
                                .foregroundStyle(row.value >= 0 ? Palette.mint : Palette.inkSoft)
                                .frame(width: 22)
                            Text(row.label).nunito(13, .bold).foregroundStyle(Palette.ink)
                                .frame(maxWidth: .infinity, alignment: .leading)
                            Text(Money.signed(row.value, isIncome: row.value >= 0))
                                .nunito(13, .heavy)
                                .foregroundStyle(row.value >= 0 ? Palette.mint : Palette.inkSoft)
                        }
                        .padding(.horizontal, 14).padding(.vertical, 11)
                    }
                }
            }

            actionRow.padding(.top, 6)
        }
        .padding(20)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(
            Palette.bg,
            in: UnevenRoundedRectangle(topLeadingRadius: 28, topTrailingRadius: 28, style: .continuous)
        )
        .padding(.horizontal, 22)
        .padding(.top, 24)
        .padding(.bottom, 120)
    }

    private var actionRow: some View {
        HStack(spacing: 12) {
            Button {
                Haptics.selection(); sheet = .topUp
            } label: {
                Text("top up").nunito(14, .black).foregroundStyle(.white)
                    .frame(maxWidth: .infinity).frame(height: 52)
                    .background(Palette.mintButtonGradient, in: Capsule())
            }
            .buttonStyle(.pressable)
            .pulseGlow(period: 2.8)

            Button {
                Haptics.selection(); sheet = .withdraw
            } label: {
                Text("withdraw").nunito(14, .heavy).foregroundStyle(Palette.chipText)
                    .frame(maxWidth: .infinity).frame(height: 52)
                    .background(Palette.chip, in: Capsule())
            }
            .buttonStyle(.pressable)
        }
    }

    // MARK: completion moment

    private var completionOverlay: some View {
        ZStack {
            Color.black.opacity(0.001).ignoresSafeArea()
            ConfettiView().ignoresSafeArea().allowsHitTesting(false)
            VStack(spacing: 14) {
                Text(jar.emoji).font(.system(size: 80)).popIn()
                Text("you did it — \(jar.name) is full")
                    .nunito(18, .black).foregroundStyle(c.text)
                    .multilineTextAlignment(.center)
                    .padding(.horizontal, 32)
            }
        }
        .transition(.opacity)
    }

    // MARK: actions

    private func confirm(amount: Double, withdraw: Bool) {
        guard amount > 0 else { return }
        if withdraw {
            SpendService.withdrawJar(jar, amount: amount, context: context)
            Haptics.soft()
            ToastCenter.shared.show(emoji: jar.emoji, message: "took out \(Money.signed(amount, isIncome: false))")
        } else {
            let wasBelow = jar.saved < jar.goal
            SpendService.topUpJar(jar, amount: amount, context: context)
            Haptics.soft()
            ToastCenter.shared.show(emoji: "sf:checkmark.circle.fill", message: "tucked away! \(Money.signed(amount, isIncome: true)) \(jar.name)")
            if wasBelow && jar.saved >= jar.goal {
                Haptics.heavy()
                withAnimation(.springy) { celebrating = true }
                DispatchQueue.main.asyncAfter(deadline: .now() + 2.5) {
                    withAnimation(.easeOut(duration: 0.3)) { celebrating = false }
                }
            }
        }
    }

    private func deleteJar() {
        jar.deletedAt = .now
        jar.updatedAt = .now
        try? context.save()
        dismiss()
    }
}

// MARK: - History row model

private struct HistoryRow: Identifiable {
    let id = UUID()
    let emoji: String
    let label: String
    let value: Double
    let date: Date

    /// Build display rows: round-ups grouped by week, everything else one row each,
    /// newest first, capped at ~10.
    static func build(from jar: Jar) -> [HistoryRow] {
        let entries = jar.entries.filter { $0.deletedAt == nil }
        var rows: [HistoryRow] = []
        let cal = Calendar.current

        // group round-ups by calendar week
        let roundups = entries.filter { $0.kind == .roundup }
        let byWeek = Dictionary(grouping: roundups) { e in
            cal.dateComponents([.yearForWeekOfYear, .weekOfYear], from: e.date)
        }
        for (_, group) in byWeek {
            let latest = group.map(\.date).max() ?? .now
            let sum = group.reduce(0) { $0 + $1.amount }
            let thisWeek = cal.isDate(latest, equalTo: .now, toGranularity: .weekOfYear)
            let label = thisWeek ? "round-ups this week" : "round-ups · \(JarKit.dayShort(latest))"
            rows.append(HistoryRow(emoji: "arrow.up.right.circle.fill", label: label, value: sum, date: latest))
        }

        for e in entries where e.kind != .roundup {
            switch e.kind {
            case .streak:
                rows.append(HistoryRow(emoji: "flame.fill", label: e.note.isEmpty ? "streak reward" : e.note, value: e.amount, date: e.date))
            case .withdraw:
                rows.append(HistoryRow(emoji: "arrow.uturn.backward.circle.fill", label: "withdrawal", value: e.amount, date: e.date))
            default:
                rows.append(HistoryRow(emoji: "plus.circle.fill", label: "manual top-up · \(JarKit.dayShort(e.date))", value: e.amount, date: e.date))
            }
        }

        return rows.sorted { $0.date > $1.date }.prefix(10).map { $0 }
    }
}

// MARK: - Top-up / withdraw amount sheet

private struct JarAmountSheet: View {
    let jar: Jar
    let withdraw: Bool
    let onConfirm: (Double) -> Void

    @Environment(\.dismiss) private var dismiss
    @State private var text = ""

    private var value: Double { Double(text) ?? 0 }

    var body: some View {
        VStack(spacing: 20) {
            Text(withdraw ? "withdraw from \(jar.name)" : "top up \(jar.name)")
                .nunito(16, .heavy).foregroundStyle(Palette.ink)
                .padding(.top, 24)

            HStack(alignment: .firstTextBaseline, spacing: 2) {
                Text(Money.symbol()).nunito(30, .black).foregroundStyle(Palette.inkSoft)
                Text(text.isEmpty ? "0" : text)
                    .nunito(44, .black).foregroundStyle(Palette.ink)
                BlinkingCursor(height: 40)
            }

            KeypadView(text: $text).padding(.horizontal, 24)

            Button {
                onConfirm(value)
                dismiss()
            } label: {
                Text(withdraw ? "withdraw" : "tuck it away")
                    .nunito(16, .black)
                    .foregroundStyle(withdraw ? Palette.chipText : .white)
                    .frame(maxWidth: .infinity).frame(height: 56)
                    .background(withdraw ? AnyShapeStyle(Palette.chip) : AnyShapeStyle(Palette.mintButtonGradient), in: Capsule())
            }
            .buttonStyle(.pressable)
            .disabled(value <= 0)
            .opacity(value <= 0 ? 0.5 : 1)
            .padding(.horizontal, 24)
            .padding(.bottom, 24)
        }
        .frame(maxWidth: .infinity)
        .background(Palette.bg)
        .presentationDetents([.height(480)])
        .presentationDragIndicator(.visible)
    }
}
