import SwiftUI
import SwiftData

// MARK: - F5 · Loans (countdown → EMI → celebration)
// Pushed from Home as a NavigationStack destination (not a tab).

struct LoansView: View {
    @Environment(\.modelContext) private var context
    @Environment(AppSettings.self) private var settings

    @Query(filter: #Predicate<Loan> { $0.deletedAt == nil }, sort: \Loan.createdAt)
    private var loans: [Loan]
    @Query(filter: #Predicate<Txn> { $0.deletedAt == nil })
    private var txns: [Txn]

    @State private var showAddLoan = false
    @State private var celebration: EMICelebration?

    private var totalRemaining: Double { loans.reduce(0) { $0 + $1.remaining } }
    /// Loan whose next EMI is due soonest, among those not yet paid off — the bottom-CTA target.
    private var primaryLoan: Loan? {
        loans.filter { !$0.isPaidOff }.min { $0.nextDueDate < $1.nextDueDate }
    }

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 0) {
                header
                if loans.isEmpty {
                    emptyState
                } else {
                    ForEach(Array(loans.enumerated()), id: \.element.id) { i, loan in
                        LoanCard(loan: loan) { pay(loan) }
                            .padding(.horizontal, 22)
                            .padding(.top, i == 0 ? 18 : 22)
                            .riseIn(0.1 + Double(i) * 0.05)
                    }
                    if streak > 0 { streakCard.padding(.top, 16) }
                }
            }
            .padding(.bottom, 40)
        }
        .background(Palette.bg.ignoresSafeArea())
        .safeAreaInset(edge: .bottom) {
            if let loan = primaryLoan {
                GradientCTA(title: "pay this month's \(loan.kind.noun) · \(Money.format(loan.emiAmount))", mint: true) {
                    pay(loan)
                }
                .padding(.horizontal, 22)
                .padding(.bottom, 8)
            }
        }
        .sheet(isPresented: $showAddLoan) { AddLoanSheet() }
        .fullScreenCover(item: $celebration) { data in
            EMICelebrationView(data: data) { celebration = nil }
        }
    }

    // MARK: Header

    private var header: some View {
        HStack(alignment: .top) {
            VStack(alignment: .leading, spacing: 2) {
                Text(loans.contains(where: \.isCard) && loans.contains(where: { !$0.isCard })
                     ? "loans & cards"
                     : loans.allSatisfy(\.isCard) && !loans.isEmpty ? "credit cards" : "loans")
                    .nunito(26, .black).foregroundStyle(Palette.ink)
                if !loans.isEmpty {
                    Text("\(Money.format(totalRemaining)) to go — closer every month")
                        .nunito(13.5, .semibold).foregroundStyle(Palette.inkSoft)
                }
            }
            Spacer()
            Button { Haptics.soft(); showAddLoan = true } label: {
                PillChip(label: "+ add", selected: true)
            }
            .buttonStyle(.pressable)
        }
        .padding(.horizontal, 24)
        .padding(.top, 10)
        .riseIn()
    }

    // MARK: Streak card

    private var streak: Int { Ledger.streak(txns: txns) }

    private var streakCard: some View {
        SoftCard(padding: 14) {
            HStack(spacing: 12) {
                Image(systemName: "flame.fill")
                    .font(.system(size: 18, weight: .semibold))
                    .foregroundStyle(Palette.peach)
                    .bobble(period: 2.4)
                (Text("\(streak)-day streak").font(Fonts.nunito(13, .heavy)).foregroundStyle(Palette.ink)
                 + Text(" under budget — streak days chip at your loan faster")
                    .font(Fonts.nunito(13, .semibold)).foregroundStyle(Palette.chipText))
                .frame(maxWidth: .infinity, alignment: .leading)
            }
        }
        .padding(.horizontal, 22)
        .riseIn(0.3)
    }

    // MARK: Empty state

    private var emptyState: some View {
        VStack(spacing: 16) {
            Image(systemName: "creditcard.fill")
                .font(.system(size: 44, weight: .semibold))
                .foregroundStyle(Palette.peach)
                .bobble()
            Text("nothing you're paying off — nice.")
                .nunito(16, .heavy).foregroundStyle(Palette.ink)
            Button { Haptics.soft(); showAddLoan = true } label: {
                PillChip(label: "add a loan", emoji: "＋", selected: true)
            }
            .buttonStyle(.pressable)
        }
        .frame(maxWidth: .infinity)
        .padding(.top, 90)
        .riseIn(0.1)
    }

    // MARK: Pay

    private func pay(_ loan: Loan) {
        guard !loan.isPaidOff else { return }
        let oldDate = loan.debtFreeDate // capture BEFORE the payment moves it
        Haptics.heavy()
        SpendService.payEMI(loan: loan, context: context)
        celebration = EMICelebration(
            userName: settings.userName,
            loanName: loan.name,
            emiNumber: loan.emisPaidCount,
            emisLeft: loan.emisLeft,
            paidCount: loan.emisPaidCount,
            totalEMIs: loan.totalEMIs,
            oldDate: oldDate,
            newDate: loan.debtFreeDate,
            isFinal: loan.emisLeft == 0
        )
    }
}

// MARK: - Loan countdown hero + milestones

private struct LoanCard: View {
    let loan: Loan
    let onPay: () -> Void

    private var monthsDays: (m: Int, d: Int) {
        let c = Calendar.current.dateComponents([.month, .day], from: .now, to: loan.debtFreeDate)
        return (max(c.month ?? 0, 0), max(c.day ?? 0, 0))
    }
    /// Sensible prepayment size: ~20% of an EMI, rounded to 500, min 500.
    private var extra: Double { max((loan.emiAmount * 0.2 / 500).rounded() * 500, 500) }

    var body: some View {
        VStack(alignment: .leading, spacing: 18) {
            Button(action: onPay) { hero }.buttonStyle(.pressable)
            milestones
        }
    }

    private var hero: some View {
        VStack(alignment: .leading, spacing: 0) {
            HStack(spacing: 6) {
                Image(systemName: loan.kind.icon).font(.system(size: 12, weight: .bold))
                Text("\(loan.name) · \(loan.isCard ? "cleared in" : "debt-free in")")
                    .nunito(13, .bold)
            }
            .foregroundStyle(.white.opacity(0.85))
            HStack(spacing: 10) {
                statTile("\(monthsDays.m)", "months")
                statTile("\(monthsDays.d)", "days")
                statTile("\(loan.emisLeft)", "\(loan.kind.noun)s left")
            }
            .padding(.top, 12)
            let sooner = loan.daysSooner(extra: extra)
            if sooner > 0 {
                Text("pay \(Money.format(extra)) extra this month → free \(sooner) days sooner ⚡")
                    .nunito(12, .heavy).foregroundStyle(.white)
                    .padding(.top, 14)
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding(22)
        .background(alignment: .topTrailing) {
            Circle().fill(.white.opacity(0.15))
                .frame(width: 140, height: 140)
                .offset(x: 30, y: -30)
                .floaty(period: 8)
        }
        .background(
            LinearGradient(colors: [Color(light: 0xC9B8F0, dark: 0x5A4A85), Palette.lavender],
                           startPoint: .topLeading, endPoint: .bottomTrailing)
        )
        .clipShape(RoundedRectangle(cornerRadius: 28, style: .continuous))
    }

    private func statTile(_ value: String, _ label: String) -> some View {
        VStack(spacing: 2) {
            Text(value).nunito(26, .black).foregroundStyle(.white)
            Text(label).nunito(10.5, .heavy).foregroundStyle(.white.opacity(0.75))
        }
        .frame(maxWidth: .infinity)
        .padding(.vertical, 12)
        .background(.white.opacity(0.2), in: RoundedRectangle(cornerRadius: 18, style: .continuous))
    }

    // MARK: Milestones timeline

    private var milestones: some View {
        VStack(alignment: .leading, spacing: 0) {
            Text("milestones").nunito(15, .heavy).foregroundStyle(Palette.ink)
                .padding(.bottom, 12)
            let items = milestoneItems
            ForEach(Array(items.enumerated()), id: \.offset) { i, m in
                HStack(alignment: .top, spacing: 14) {
                    node(m, barFilled: i + 1 < items.count && items[i + 1].completed, hasBar: i < items.count - 1)
                    VStack(alignment: .leading, spacing: 0) {
                        (Text(m.title).font(Fonts.nunito(13.5, .heavy)).foregroundStyle(m.final ? Palette.lavender : Palette.ink)
                         + Text(m.detail).font(Fonts.nunito(12, .bold)).foregroundStyle(Palette.inkFaint))
                    }
                    .padding(.top, 4)
                    Spacer(minLength: 0)
                }
            }
        }
    }

    private struct Milestone { var title: String; var detail: String; var completed: Bool; var final: Bool }

    private var milestoneItems: [Milestone] {
        let half = crossingMonth(0.5)
        let three = crossingMonth(0.75)
        return [
            Milestone(title: "halfway there",
                      detail: " · " + [half, "🎊 confetti moment"].compactMap { $0 }.joined(separator: " · "),
                      completed: loan.percentPaid >= 0.5, final: false),
            Milestone(title: "75% paid off",
                      detail: " · " + [three, "you didn't miss once"].compactMap { $0 }.joined(separator: " · "),
                      completed: loan.percentPaid >= 0.75, final: false),
            Milestone(title: "last EMI",
                      detail: " · " + LoanDate.short(loan.debtFreeDate) + " · the big one",
                      completed: loan.isPaidOff, final: true),
        ]
    }

    /// Month label of the payment that first pushed cumulative paid past `threshold` — nil if not reached.
    private func crossingMonth(_ threshold: Double) -> String? {
        guard loan.originalAmount > 0 else { return nil }
        var acc = 0.0
        for p in loan.activePayments {
            acc += p.amount
            if acc / loan.originalAmount >= threshold { return LoanDate.month(p.date) }
        }
        return nil
    }

    @ViewBuilder
    private func node(_ m: Milestone, barFilled: Bool, hasBar: Bool) -> some View {
        VStack(spacing: 0) {
            if m.final {
                Circle().strokeBorder(style: StrokeStyle(lineWidth: 2.5, dash: [4]))
                    .foregroundStyle(Palette.lavenderLight)
                    .frame(width: 30, height: 30)
                    .overlay(
                        Image(systemName: "flag.checkered")
                            .font(.system(size: 11, weight: .bold))
                            .foregroundStyle(Palette.lavender)
                            .bobble(period: 2.6)
                    )
            } else {
                Circle().fill(m.completed ? Palette.mintTint : Palette.chip)
                    .frame(width: 30, height: 30)
                    .overlay(m.completed ? Text("✓").nunito(14, .heavy).foregroundStyle(Palette.mintText) : nil)
            }
            if hasBar {
                Rectangle().fill(barFilled ? Palette.mintTint : Palette.chip)
                    .frame(width: 3, height: 26)
            }
        }
    }
}

// MARK: - Add loan sheet (name · left to pay · EMI/month)

private struct AddLoanSheet: View {
    @Environment(\.modelContext) private var context
    @Environment(\.dismiss) private var dismiss

    @State private var name = ""
    @State private var remaining = ""
    @State private var emi = ""
    @State private var kind: LoanKind = .loan

    private var canSave: Bool {
        !name.trimmingCharacters(in: .whitespaces).isEmpty
        && (Double(remaining) ?? 0) > 0 && (Double(emi) ?? 0) > 0
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 20) {
            Text(kind == .card ? "add a credit card" : "add a loan")
                .nunito(24, .black).foregroundStyle(Palette.ink)
                .padding(.top, 8)

            HStack(spacing: 8) {
                typeChip(.loan, "loan")
                typeChip(.card, "credit card")
            }

            field("what is it?", kind == .card ? "HDFC card" : "iPhone loan", text: $name, numeric: false)
            field(kind == .card ? "outstanding" : "left to pay", "18,200", text: $remaining, numeric: true)
            field(kind == .card ? "monthly bill" : "EMI / month", "9,100", text: $emi, numeric: true)
            Spacer()
            GradientCTA(title: kind == .card ? "add card" : "add loan", pulse: false) {
                let loan = Loan(name: name.trimmingCharacters(in: .whitespaces),
                                emoji: kind == .card ? "💳" : "🏦",
                                kind: kind,
                                originalAmount: Double(remaining) ?? 0,
                                emiAmount: Double(emi) ?? 0)
                context.insert(loan)
                try? context.save()
                Haptics.soft()
                dismiss()
            }
            .opacity(canSave ? 1 : 0.4)
            .disabled(!canSave)
        }
        .padding(24)
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
        .background(Palette.bg.ignoresSafeArea())
        .presentationDetents([.medium, .large])
    }

    private func typeChip(_ target: LoanKind, _ label: String) -> some View {
        Button {
            Haptics.selection(); kind = target
        } label: {
            PillChip(label: label, systemImage: target.icon, selected: kind == target,
                     selectedTint: Palette.peachTint, selectedTextColor: Palette.peachText)
        }
        .buttonStyle(.pressable)
    }

    private func field(_ label: String, _ placeholder: String, text: Binding<String>, numeric: Bool) -> some View {
        VStack(alignment: .leading, spacing: 6) {
            Text(label).nunito(12, .heavy).foregroundStyle(Palette.inkSoft)
            HStack(spacing: 4) {
                if numeric { Text(Money.symbol()).nunito(17, .bold).foregroundStyle(Palette.inkFaint) }
                TextField(placeholder, text: text)
                    .nunito(17, .bold).foregroundStyle(Palette.ink)
                    .keyboardType(numeric ? .numberPad : .default)
            }
            .padding(.horizontal, 16).padding(.vertical, 14)
            .background(Palette.surface, in: RoundedRectangle(cornerRadius: 16, style: .continuous))
        }
    }
}

// MARK: - Shared date formatting for the Loans flow

enum LoanDate {
    private static func fmt(_ pattern: String) -> DateFormatter {
        let f = DateFormatter(); f.dateFormat = pattern; return f
    }
    /// "mar"
    static func month(_ d: Date) -> String { fmt("MMM").string(from: d).lowercased() }
    /// "nov 30"
    static func short(_ d: Date) -> String { fmt("MMM d").string(from: d).lowercased() }
}
