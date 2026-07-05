import SwiftUI
import SwiftData

// MARK: - Financial goal — one target, tracked against balance + jars + investments

struct GoalView: View {
    @Environment(AppSettings.self) private var settings

    @Query(filter: #Predicate<Txn> { $0.deletedAt == nil }) private var txns: [Txn]
    @Query(filter: #Predicate<Jar> { $0.deletedAt == nil }) private var jars: [Jar]
    @Query(filter: #Predicate<Investment> { $0.deletedAt == nil }) private var investments: [Investment]

    @State private var editing = false

    /// Everything you have, everywhere: spendable + tucked away + growing.
    private var netWorth: Double {
        Ledger.currentBalance(txns: txns, settings: settings)
            + jars.reduce(0) { $0 + $1.saved }
            + investments.reduce(0) { $0 + $1.currentValue }
    }

    var body: some View {
        ScrollView(showsIndicators: false) {
            VStack(alignment: .leading, spacing: 16) {
                Text("your goal").nunito(26, .black).foregroundStyle(Palette.ink)
                    .padding(.top, 20).riseIn(0)

                if settings.goalAmount > 0 {
                    progressCard.riseIn(0.1)
                    breakdownCard.riseIn(0.2)
                    HStack(spacing: 10) {
                        Button { Haptics.selection(); editing = true } label: {
                            PillChip(label: "edit goal", selected: true)
                        }
                        .buttonStyle(.pressable)
                        Button {
                            Haptics.soft()
                            settings.goalName = ""; settings.goalAmount = 0; settings.goalDate = nil
                        } label: {
                            PillChip(label: "let it go")
                        }
                        .buttonStyle(.pressable)
                    }
                    .riseIn(0.3)
                } else {
                    setupState.riseIn(0.1)
                }
            }
            .padding(.horizontal, 22)
            .padding(.bottom, 40)
        }
        .background(Palette.bg.ignoresSafeArea())
        .sheet(isPresented: $editing) { GoalSheet() }
    }

    // MARK: progress

    private var progress: Double {
        settings.goalAmount > 0 ? min(max(netWorth / settings.goalAmount, 0), 1) : 0
    }

    private var progressCard: some View {
        VStack(spacing: 6) {
            Text(settings.goalName.isEmpty ? "the goal" : settings.goalName)
                .nunito(16, .heavy).foregroundStyle(.white.opacity(0.9))
            AmountText(value: netWorth, font: Fonts.nunito(44, .black))
                .foregroundStyle(.white)
            Text("of \(Money.format(settings.goalAmount)) · \(Int(progress * 100))%")
                .nunito(13.5, .bold).foregroundStyle(.white.opacity(0.8))
            AnimatedBar(progress: progress, color: .white, track: .white.opacity(0.25), height: 12, gradient: false)
                .padding(.horizontal, 30).padding(.top, 12)
            Text(paceLine)
                .nunito(12.5, .heavy).foregroundStyle(.white)
                .multilineTextAlignment(.center)
                .padding(.top, 10)
        }
        .frame(maxWidth: .infinity)
        .padding(.vertical, 30).padding(.horizontal, 20)
        .background(alignment: .topTrailing) {
            Circle().fill(.white.opacity(0.15)).frame(width: 140, height: 140)
                .offset(x: 35, y: -40).floaty(period: 9)
        }
        .background(Palette.heroGradient)
        .clipShape(RoundedRectangle(cornerRadius: 32, style: .continuous))
    }

    private var paceLine: String {
        let remaining = max(settings.goalAmount - netWorth, 0)
        guard remaining > 0 else { return "you made it — dream bigger?" }
        guard let date = settings.goalDate, date > .now else {
            return "\(Money.format(remaining)) to go — every log counts"
        }
        let days = max(Calendar.current.dateComponents([.day], from: .now, to: date).day ?? 1, 1)
        let label = date.formatted(.dateTime.month(.abbreviated).year()).lowercased()
        return "\(Money.format(remaining / Double(days)))/day gets you there by \(label) ✓"
    }

    // MARK: breakdown

    private var breakdownCard: some View {
        SoftCard(radius: 26, padding: 18) {
            VStack(alignment: .leading, spacing: 12) {
                Text("what's counting").nunito(15, .black).foregroundStyle(Palette.ink)
                breakdownRow("banknote.fill", "balance", Ledger.currentBalance(txns: txns, settings: settings))
                breakdownRow("archivebox.fill", "in jars", jars.reduce(0) { $0 + $1.saved })
                breakdownRow("chart.line.uptrend.xyaxis", "investments", investments.reduce(0) { $0 + $1.currentValue })
            }
            .frame(maxWidth: .infinity, alignment: .leading)
        }
    }

    private func breakdownRow(_ icon: String, _ label: String, _ value: Double) -> some View {
        HStack(spacing: 10) {
            Image(systemName: icon)
                .font(.system(size: 13, weight: .semibold))
                .foregroundStyle(Palette.lavender)
                .frame(width: 20)
            Text(label).nunito(13, .bold).foregroundStyle(Palette.ink)
            Spacer()
            Text(Money.format(value)).nunito(13, .heavy).foregroundStyle(Palette.ink)
        }
    }

    // MARK: setup

    private var setupState: some View {
        VStack(spacing: 16) {
            Image(systemName: "target")
                .font(.system(size: 44, weight: .semibold))
                .foregroundStyle(Palette.lavender)
                .bobble()
            Text("goals turn wishes into deadlines")
                .nunito(16, .heavy).foregroundStyle(Palette.ink)
            Text("pick a number that scares you a little — we'll count balance, jars and investments toward it.")
                .nunito(13.5, .semibold).foregroundStyle(Palette.inkSoft)
                .multilineTextAlignment(.center)
            GradientCTA(title: "set my goal") {
                Haptics.soft()
                editing = true
            }
            .padding(.horizontal, 40)
        }
        .frame(maxWidth: .infinity)
        .padding(.top, 70)
    }
}

// MARK: - Set / edit goal sheet

private struct GoalSheet: View {
    @Environment(AppSettings.self) private var settings
    @Environment(\.dismiss) private var dismiss

    @State private var name = ""
    @State private var amountText = ""
    @State private var hasDate = true
    @State private var date = Calendar.current.date(byAdding: .month, value: 12, to: .now) ?? .now

    var body: some View {
        VStack(alignment: .leading, spacing: 14) {
            Text("what are we chasing?").nunito(18, .black).foregroundStyle(Palette.ink)
                .padding(.top, 24)

            VStack(alignment: .leading, spacing: 6) {
                Text("NAME IT").nunito(11, .heavy).foregroundStyle(Palette.inkSoft)
                TextField("", text: $name, prompt: Text("e.g. first ₹5 lakh").foregroundColor(Palette.inkFaint))
                    .nunito(15, .bold).foregroundStyle(Palette.ink)
            }
            .padding(14)
            .background(Palette.surface, in: RoundedRectangle(cornerRadius: 18, style: .continuous))
            .shadow(color: Palette.cardShadow, radius: 2, y: 1)

            VStack(alignment: .leading, spacing: 6) {
                Text("THE NUMBER").nunito(11, .heavy).foregroundStyle(Palette.inkSoft)
                HStack(spacing: 2) {
                    Text(Money.symbol()).nunito(17, .heavy).foregroundStyle(Palette.inkSoft)
                    TextField("", text: $amountText, prompt: Text("500000").foregroundColor(Palette.inkFaint))
                        .keyboardType(.numberPad)
                        .nunito(19, .black).foregroundStyle(Palette.ink)
                }
            }
            .padding(14)
            .background(Palette.surface, in: RoundedRectangle(cornerRadius: 18, style: .continuous))
            .shadow(color: Palette.cardShadow, radius: 2, y: 1)

            Toggle(isOn: $hasDate.animation(.springFast)) {
                Text("by when?").nunito(14, .bold).foregroundStyle(Palette.ink)
            }
            .tint(Palette.lavender)
            .padding(.horizontal, 4)

            if hasDate {
                DatePicker("", selection: $date, in: Date.now..., displayedComponents: .date)
                    .datePickerStyle(.compact)
                    .tint(Palette.lavender)
                    .labelsHidden()
            }

            Spacer()

            GradientCTA(title: "lock it in ✓", pulse: false) { save() }
                .opacity((Double(amountText) ?? 0) > 0 ? 1 : 0.5)
                .padding(.bottom, 24)
        }
        .padding(.horizontal, 24)
        .background(Palette.bg)
        .presentationDetents([.height(440)])
        .onAppear {
            name = settings.goalName
            if settings.goalAmount > 0 { amountText = String(Int(settings.goalAmount)) }
            if let d = settings.goalDate { date = d; hasDate = true } else { hasDate = settings.goalAmount == 0 }
        }
    }

    private func save() {
        guard let amount = Double(amountText), amount > 0 else { return }
        Haptics.soft()
        settings.goalName = name.trimmingCharacters(in: .whitespaces)
        settings.goalAmount = amount
        settings.goalDate = hasDate ? date : nil
        dismiss()
    }
}
