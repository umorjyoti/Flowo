import SwiftUI
import SwiftData

// MARK: - Investments — invested vs current value, gain/loss (pushed from Home)

struct InvestmentsView: View {
    @Environment(\.modelContext) private var context

    @Query(filter: #Predicate<Investment> { $0.deletedAt == nil }, sort: \Investment.createdAt)
    private var investments: [Investment]

    @State private var editing: Investment?
    @State private var showAdd = false

    private var invested: Double { investments.reduce(0) { $0 + $1.invested } }
    private var current: Double { investments.reduce(0) { $0 + $1.currentValue } }
    private var gain: Double { current - invested }

    var body: some View {
        ScrollView(showsIndicators: false) {
            VStack(alignment: .leading, spacing: 16) {
                header.riseIn(0)
                if investments.isEmpty {
                    emptyState.riseIn(0.1)
                } else {
                    summaryCard.riseIn(0.1)
                    ForEach(Array(investments.enumerated()), id: \.element.id) { i, inv in
                        row(inv).riseIn(0.2 + Double(i) * 0.05)
                    }
                }
            }
            .padding(.horizontal, 22)
            .padding(.bottom, 40)
        }
        .background(Palette.bg.ignoresSafeArea())
        .navigationBarBackButtonHidden(false)
        .sheet(item: $editing) { InvestmentSheet(investment: $0) }
        .sheet(isPresented: $showAdd) { InvestmentSheet(investment: nil) }
    }

    private var header: some View {
        HStack(alignment: .top) {
            VStack(alignment: .leading, spacing: 2) {
                Text("investments").nunito(26, .black).foregroundStyle(Palette.ink)
                if !investments.isEmpty {
                    Text("planted \(Money.format(invested)) · growing since")
                        .nunito(13.5, .semibold).foregroundStyle(Palette.inkSoft)
                }
            }
            Spacer()
            Button { Haptics.soft(); showAdd = true } label: {
                PillChip(label: "+ add", selected: true)
            }
            .buttonStyle(.pressable)
        }
        .padding(.top, 20)
    }

    private var summaryCard: some View {
        let up = gain >= 0
        return VStack(alignment: .leading, spacing: 0) {
            Text("worth today").nunito(13, .bold).foregroundStyle(.white.opacity(0.75))
            AmountText(value: current, font: Fonts.nunito(38, .black))
                .foregroundStyle(.white)
                .padding(.top, 2)
            HStack(spacing: 8) {
                Text("\(up ? "↑" : "↓") \(Money.format(abs(gain))) \(up ? "gained" : "down")")
                    .nunito(12.5, .bold).foregroundStyle(.white)
                    .padding(.horizontal, 14).padding(.vertical, 7)
                    .background(.white.opacity(0.22), in: Capsule())
                Text(String(format: "%+.1f%%", invested > 0 ? gain / invested * 100 : 0))
                    .nunito(12.5, .heavy).foregroundStyle(.white)
            }
            .padding(.top, 14)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding(24)
        .background(alignment: .topTrailing) {
            Circle().fill(.white.opacity(0.15)).frame(width: 120, height: 120)
                .offset(x: 25, y: -30).floaty(period: 8)
        }
        .background(up ? Palette.mintButtonGradient : Palette.heroGradient)
        .clipShape(RoundedRectangle(cornerRadius: 28, style: .continuous))
    }

    private func row(_ inv: Investment) -> some View {
        Button {
            Haptics.selection()
            editing = inv
        } label: {
            SoftCard(radius: 22, padding: 16) {
                HStack(spacing: 12) {
                    EmojiIcon(emoji: inv.emoji, tint: Palette.mintTint)
                    VStack(alignment: .leading, spacing: 2) {
                        Text(inv.name).nunito(14, .heavy).foregroundStyle(Palette.ink).lineLimit(1)
                        Text("\(inv.kindRaw) · put in \(Money.compact(inv.invested))")
                            .nunito(11.5, .semibold).foregroundStyle(Palette.inkFaint)
                    }
                    Spacer(minLength: 8)
                    VStack(alignment: .trailing, spacing: 2) {
                        Text(Money.format(inv.currentValue)).nunito(14, .heavy).foregroundStyle(Palette.ink)
                        Text(String(format: "%+.1f%%", inv.gainPercent))
                            .nunito(11.5, .heavy)
                            .foregroundStyle(inv.gain >= 0 ? Palette.mint : Palette.peach)
                    }
                }
            }
        }
        .buttonStyle(.pressable)
    }

    private var emptyState: some View {
        VStack(spacing: 16) {
            Image(systemName: "chart.line.uptrend.xyaxis")
                .font(.system(size: 44, weight: .semibold))
                .foregroundStyle(Palette.mint)
                .bobble()
            Text("nothing planted yet — money grows where attention goes")
                .nunito(15, .bold).foregroundStyle(Palette.ink)
                .multilineTextAlignment(.center)
            GradientCTA(title: "add an investment", mint: true) {
                Haptics.soft()
                showAdd = true
            }
            .padding(.horizontal, 40)
        }
        .frame(maxWidth: .infinity)
        .padding(.top, 80)
    }
}

// MARK: - Add / edit sheet (also updates current value)

private struct InvestmentSheet: View {
    @Environment(\.modelContext) private var context
    @Environment(\.dismiss) private var dismiss

    let investment: Investment?

    @State private var name = ""
    @State private var kind = "stocks"
    @State private var investedText = ""
    @State private var currentText = ""

    var body: some View {
        VStack(alignment: .leading, spacing: 14) {
            HStack {
                Text(investment == nil ? "new investment" : "update \(investment!.name)")
                    .nunito(18, .black).foregroundStyle(Palette.ink)
                Spacer()
                if investment != nil {
                    Button {
                        Haptics.soft()
                        investment?.deletedAt = .now
                        investment?.updatedAt = .now
                        try? context.save()
                        dismiss()
                    } label: {
                        Text("remove").nunito(12.5, .heavy).foregroundStyle(Palette.peachSoft)
                    }
                    .buttonStyle(.pressable)
                }
            }
            .padding(.top, 24)

            field("what is it?", text: $name, prompt: "e.g. index fund SIP", keyboard: .default)

            LazyVGrid(columns: Array(repeating: GridItem(.flexible(), spacing: 8), count: 3), spacing: 8) {
                ForEach(Investment.kinds, id: \.key) { k in
                    Button {
                        Haptics.selection(); kind = k.key
                    } label: {
                        PillChip(label: k.key, emoji: k.emoji, selected: kind == k.key,
                                 selectedTint: Palette.mintTint, selectedTextColor: Palette.mintText)
                            .frame(maxWidth: .infinity)
                    }
                    .buttonStyle(.pressable)
                }
            }

            HStack(spacing: 12) {
                labelledAmount("PUT IN", text: $investedText)
                labelledAmount("WORTH NOW", text: $currentText)
            }

            Spacer()

            GradientCTA(title: investment == nil ? "plant it" : "save ✓", mint: true, pulse: false) {
                save()
            }
            .opacity(canSave ? 1 : 0.5)
            .padding(.bottom, 24)
        }
        .padding(.horizontal, 24)
        .background(Palette.bg)
        .presentationDetents([.height(430)])
        .onAppear {
            guard let inv = investment else { return }
            name = inv.name
            kind = inv.kindRaw
            investedText = String(Int(inv.invested))
            currentText = String(Int(inv.currentValue))
        }
    }

    private var canSave: Bool {
        !name.trimmingCharacters(in: .whitespaces).isEmpty && (Double(investedText) ?? 0) > 0
    }

    private func save() {
        guard canSave else { return }
        let invested = Double(investedText) ?? 0
        let current = Double(currentText) ?? invested
        Haptics.soft()
        if let inv = investment {
            inv.name = name
            inv.kindRaw = kind
            inv.invested = invested
            inv.currentValue = current
            inv.emoji = Investment.kinds.first { $0.key == kind }?.emoji ?? "📈"
            inv.updatedAt = .now
        } else {
            let emoji = Investment.kinds.first { $0.key == kind }?.emoji ?? "📈"
            context.insert(Investment(name: name, emoji: emoji, kind: kind, invested: invested, currentValue: current))
        }
        try? context.save()
        dismiss()
    }

    private func field(_ caption: String, text: Binding<String>, prompt: String, keyboard: UIKeyboardType) -> some View {
        VStack(alignment: .leading, spacing: 6) {
            Text(caption).nunito(11, .heavy).foregroundStyle(Palette.inkSoft)
            TextField("", text: text, prompt: Text(prompt).foregroundColor(Palette.inkFaint))
                .keyboardType(keyboard)
                .nunito(15, .bold).foregroundStyle(Palette.ink)
        }
        .padding(14)
        .background(Palette.surface, in: RoundedRectangle(cornerRadius: 18, style: .continuous))
        .shadow(color: Palette.cardShadow, radius: 2, y: 1)
    }

    private func labelledAmount(_ caption: String, text: Binding<String>) -> some View {
        VStack(alignment: .leading, spacing: 4) {
            Text(caption).nunito(11, .heavy).foregroundStyle(Palette.inkSoft)
            HStack(spacing: 2) {
                Text(Money.symbol()).nunito(15, .heavy).foregroundStyle(Palette.inkSoft)
                TextField("", text: text, prompt: Text("0").foregroundColor(Palette.inkFaint))
                    .keyboardType(.numberPad)
                    .nunito(17, .black).foregroundStyle(Palette.ink)
            }
        }
        .padding(14)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(Palette.surface, in: RoundedRectangle(cornerRadius: 18, style: .continuous))
        .shadow(color: Palette.cardShadow, radius: 2, y: 1)
    }
}

