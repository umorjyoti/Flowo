import SwiftUI
import SwiftData

// F1 — Onboarding: balance → debt → dream, forward-only with skip.
// Each step shows a live payoff so entering data feels rewarding. Skipping any
// step still lands on Home (settings.onboarded flips at the end).
struct OnboardingView: View {
    @Environment(AppSettings.self) private var settings
    @Environment(\.modelContext) private var context

    @State private var step = 0

    // Step 1
    @State private var amountText = ""
    @State private var currency = AppSettings.shared.currencyCode

    // Step 2
    @State private var loanName = ""
    @State private var loanLeft = ""
    @State private var loanEMI = ""

    // Step 3
    @State private var jarPreset: JarPreset? = nil
    @State private var jarName = ""
    @State private var jarGoalText = "25000"

    private let cal = Calendar.current
    private let now = Date()

    var body: some View {
        ZStack {
            Palette.bg.ignoresSafeArea()
            stepView
                .id(step)
                .transition(.asymmetric(
                    insertion: .move(edge: .trailing).combined(with: .opacity),
                    removal: .move(edge: .leading).combined(with: .opacity)
                ))
        }
    }

    @ViewBuilder private var stepView: some View {
        switch step {
        case 0: balanceStep
        case 1: loanStep
        default: jarStep
        }
    }

    // MARK: Navigation

    private func next() {
        Haptics.soft()
        save()
        advance()
    }

    private func skip() {
        Haptics.selection()
        advance()
    }

    private func advance() {
        if step < 2 {
            withAnimation(.springy) { step += 1 }
        } else {
            settings.onboarded = true
        }
    }

    private func save() {
        switch step {
        case 0:
            settings.currencyCode = currency
            settings.openingBalance = Double(amountText) ?? 0
            settings.openingDate = cal.startOfMonth(for: now)
        case 1:
            if let loan = builtLoan { context.insert(loan) }
        default:
            if let jar = builtJar { context.insert(jar) }
        }
    }

    // MARK: Shared header (progress + skip + emoji + copy)

    private func header(emoji: String, title: String, subcopy: String) -> some View {
        VStack(alignment: .leading, spacing: 0) {
            HStack {
                ProgressBars(total: 3, filled: step + 1)
                Spacer()
                Button("skip", action: skip)
                    .nunito(13, .heavy)
                    .foregroundStyle(Palette.inkFaint)
                    .buttonStyle(.pressable)
            }
            Image(systemName: emoji)
                .font(.system(size: 34, weight: .semibold))
                .foregroundStyle(Palette.lavender)
                .padding(.top, 36)
                .bobble()
            Text(title)
                .nunito(30, .black)
                .foregroundStyle(Palette.ink)
                .lineSpacing(6)
                .padding(.top, 14)
            Text(subcopy)
                .nunito(14, .semibold)
                .foregroundStyle(Palette.inkSoft)
                .lineSpacing(4)
                .padding(.top, 10)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
    }

    private func cta(_ title: String, mint: Bool = false) -> some View {
        GradientCTA(title: title, mint: mint, pulse: mint, action: next)
            .padding(.horizontal, 26)
            .padding(.bottom, 34)
    }

    // MARK: - Step 1 · opening balance + currency

    private var monthLong: String { now.formatted(.dateTime.month(.wide)).lowercased() }

    private var perDay: Double {
        let bal = Double(amountText) ?? 0
        return bal / Double(cal.daysInMonth(for: now))
    }

    private var balanceStep: some View {
        VStack(spacing: 0) {
            header(
                emoji: "cloud.fill",
                title: "how much are you\nstarting \(monthLong) with?",
                subcopy: "your opening balance — salary, savings, whatever's in the pot. no judgement, just a starting line."
            )
            .padding(.horizontal, 30)
            .riseIn()

            VStack(alignment: .leading, spacing: 0) {
                HStack(spacing: 12) {
                    Text("\(Money.symbol(currency)) ▾")
                        .nunito(15, .black)
                        .foregroundStyle(Palette.lavenderText)
                        .padding(.horizontal, 14).padding(.vertical, 8)
                        .background(Palette.lavenderTint, in: RoundedRectangle(cornerRadius: 16, style: .continuous))
                    Text(grouped(amountText))
                        .nunito(42, .black)
                        .foregroundStyle(Palette.ink)
                    BlinkingCursor(height: 40)
                    Spacer(minLength: 0)
                }
                .padding(.bottom, 10)
                .overlay(alignment: .bottom) {
                    Rectangle().fill(Palette.lavenderLight).frame(height: 3)
                }

                HStack(spacing: 8) {
                    ForEach(Money.currencies, id: \.code) { c in
                        Button {
                            currency = c.code
                            settings.currencyCode = c.code
                            Haptics.selection()
                        } label: {
                            PillChip(
                                label: currency == c.code ? "\(c.symbol) \(c.code) ✓" : "\(c.symbol) \(c.code)",
                                selected: currency == c.code
                            )
                        }
                        .buttonStyle(.pressable)
                    }
                }
                .padding(.top, 16)

                if perDay > 0 {
                    payoffCard(tint: Palette.mintTint, textColor: Palette.mintText) {
                        Text("that's ~\(Money.format(perDay, code: currency))/day for \(monthLong)")
                    }
                    .padding(.top, 20)
                }
            }
            .padding(.horizontal, 30)
            .padding(.top, 34)
            .riseIn(0.15)

            Spacer(minLength: 12)
            KeypadView(text: $amountText)
                .padding(.horizontal, 24)
                .riseIn(0.3)
            cta("next →")
        }
        .background(alignment: .topTrailing) {
            Blob(color: Palette.lavenderTint, size: 180, period: 9, dx: 14, dy: -18)
                .opacity(0.7).offset(x: 50, y: 100)
        }
        .background(alignment: .bottomLeading) {
            Blob(color: Palette.mintTint, size: 200, period: 11, dx: -12, dy: 16)
                .opacity(0.6).offset(x: -60, y: -180)
        }
    }

    // MARK: - Step 2 · loan (optional)

    private var builtLoan: Loan? {
        let left = Double(loanLeft) ?? 0
        let emi = Double(loanEMI) ?? 0
        let name = loanName.trimmingCharacters(in: .whitespaces)
        guard !name.isEmpty, left > 0, emi > 0 else { return nil }
        return Loan(name: name, originalAmount: left, emiAmount: emi)
    }

    private var loanStep: some View {
        VStack(spacing: 0) {
            header(
                emoji: "creditcard.fill",
                title: "anything you're\npaying off?",
                subcopy: "add a loan or EMI and we'll count down to your debt-free day together."
            )
            .padding(.horizontal, 30)
            .riseIn()

            VStack(spacing: 12) {
                SoftCard(radius: 22, padding: 16) {
                    HStack(spacing: 8) {
                        Text("what's it for?").nunito(13.5, .heavy).foregroundStyle(Palette.ink)
                        Spacer(minLength: 0)
                        TextField("", text: $loanName, prompt: Text("iPhone 16").foregroundColor(Palette.inkFaint))
                            .multilineTextAlignment(.trailing)
                            .nunito(13.5, .heavy)
                            .foregroundStyle(Palette.lavender)
                            .frame(maxWidth: 180)
                    }
                    .contentShape(Rectangle())
                }
                HStack(spacing: 12) {
                    loanAmountCard(label: "LEFT TO PAY", text: $loanLeft)
                    loanAmountCard(label: "EMI / MONTH", text: $loanEMI)
                }
                if let loan = builtLoan {
                    payoffCard(tint: Palette.lavenderTint, textColor: Palette.lavenderText) {
                        (Text(Image(systemName: "flag.checkered")) + Text("  at this pace you're debt-free ")
                         + Text(shortDate(loan.debtFreeDate)).bold()
                         + Text(" — \(daysUntil(loan.debtFreeDate)) days. we'll celebrate every EMI."))
                    }
                }
            }
            .padding(.horizontal, 30)
            .padding(.top, 30)
            .riseIn(0.15)

            Spacer(minLength: 12)
            cta("next →")
        }
        .overlay(alignment: .topLeading) {
            Blob(color: Palette.peachTint, size: 190, period: 10, dx: 12, dy: -16)
                .opacity(0.7).offset(x: -60, y: 140)
        }
        .contentShape(Rectangle())
        .onTapGesture { dismissKeyboard() }
    }

    private func loanAmountCard(label: String, text: Binding<String>) -> some View {
        SoftCard(radius: 22, padding: 16) {
            VStack(alignment: .leading, spacing: 2) {
                Text(label).nunito(11, .heavy).foregroundStyle(Palette.inkSoft)
                HStack(spacing: 2) {
                    Text(Money.symbol(currency)).nunito(17, .black).foregroundStyle(Palette.ink)
                    TextField("0", text: text)
                        .keyboardType(.numberPad)
                        .nunito(17, .black)
                        .foregroundStyle(Palette.ink)
                }
            }
            .frame(maxWidth: .infinity, alignment: .leading)
        }
    }

    // MARK: - Step 3 · first jar

    struct JarPreset: Equatable {
        let emoji: String, label: String, name: String
    }

    private let presets: [JarPreset] = [
        .init(emoji: "🏝️", label: "trip", name: "trip jar"),
        .init(emoji: "🎧", label: "gadget", name: "gadget jar"),
        .init(emoji: "🎂", label: "gift", name: "gift jar"),
        .init(emoji: "🎫", label: "concert", name: "concert jar"),
        .init(emoji: "✨", label: "custom", name: ""),
    ]

    private var endOfYear: Date {
        cal.date(from: DateComponents(year: cal.component(.year, from: now), month: 12, day: 31)) ?? now
    }
    private var jarGoal: Double { Double(jarGoalText) ?? 0 }
    private var jarPerDay: Double { jarGoal / Double(max(daysUntil(endOfYear), 1)) }

    private var builtJar: Jar? {
        guard let p = jarPreset else { return nil }
        let name = jarName.trimmingCharacters(in: .whitespaces).isEmpty
            ? (p.name.isEmpty ? "my jar" : p.name)
            : jarName
        return Jar(name: name, emoji: p.emoji, colorKey: "mint", goal: jarGoal, targetDate: endOfYear)
    }

    private var jarStep: some View {
        VStack(spacing: 0) {
            header(
                emoji: "archivebox.fill",
                title: "what are you\nsaving for?",
                subcopy: "make your first jar. spare change and streak rewards will trickle in on their own."
            )
            .padding(.horizontal, 30)
            .riseIn()

            FlowChips(presets: presets, selected: jarPreset) { p in
                jarPreset = p
                jarName = p.name
                Haptics.selection()
            }
            .padding(.horizontal, 30)
            .padding(.top, 28)
            .riseIn(0.15)

            if jarPreset != nil {
                jarPreview
                    .padding(.horizontal, 30)
                    .padding(.top, 20)
                    .popIn(0.35)
            }

            Spacer(minLength: 12)
            cta("take me home", mint: true)
        }
        .overlay(alignment: .topTrailing) {
            Blob(color: Palette.mintTint, size: 200, period: 10, dx: -12, dy: -16)
                .opacity(0.7).offset(x: 60, y: 120)
        }
        .contentShape(Rectangle())
        .onTapGesture { dismissKeyboard() }
    }

    private var jarPreview: some View {
        let p = jarPreset!
        return VStack(alignment: .leading, spacing: 0) {
            HStack(alignment: .top) {
                VStack(alignment: .leading, spacing: 4) {
                    HStack(spacing: 6) {
                        Text(p.emoji).font(.system(size: 16))
                        TextField(p.name.isEmpty ? "my jar" : p.name, text: $jarName)
                            .nunito(16, .black).foregroundStyle(Palette.mintText)
                            .fixedSize()
                    }
                    HStack(spacing: 4) {
                        Text("target").nunito(12, .bold).foregroundStyle(Palette.mintSoft)
                        Menu {
                            ForEach([10000, 25000, 50000, 100000], id: \.self) { g in
                                Button(Money.format(Double(g), code: currency)) { jarGoalText = String(g) }
                            }
                        } label: {
                            Text("\(Money.format(jarGoal, code: currency)) ▾")
                                .nunito(12, .black).foregroundStyle(Palette.mintText)
                        }
                        Text("· by \(shortMonth(endOfYear))").nunito(12, .bold).foregroundStyle(Palette.mintSoft)
                    }
                }
                Spacer()
                Text(p.emoji).font(.system(size: 26)).bobble(period: 2.6)
            }
            AnimatedBar(progress: jarGoal > 0 ? min(0.04, 1) : 0, color: Palette.mint,
                        track: Palette.mintText.opacity(0.15), height: 8)
                .padding(.top, 14)
            Text("\(Money.format(jarPerDay, code: currency))/day tucks this away by \(monthWide(endOfYear)) ✓")
                .nunito(11.5, .bold).foregroundStyle(Palette.mintSoft)
                .padding(.top, 8)
        }
        .padding(20)
        .background(Palette.mintTint, in: RoundedRectangle(cornerRadius: 26, style: .continuous))
    }

    // MARK: - Helpers

    /// Payoff card: tinted, rounded 20, pops in.
    private func payoffCard<C: View>(tint: Color, textColor: Color, @ViewBuilder _ content: () -> C) -> some View {
        content()
            .nunito(13, .heavy)
            .foregroundStyle(textColor)
            .frame(maxWidth: .infinity, alignment: .leading)
            .padding(.horizontal, 16).padding(.vertical, 14)
            .background(tint, in: RoundedRectangle(cornerRadius: 20, style: .continuous))
            .popIn(0.4)
    }

    /// Thousands-grouped display of typed digits ("50000" -> "50,000"), "0" when empty.
    private func grouped(_ text: String) -> String {
        if text.isEmpty { return "0" }
        let parts = text.split(separator: ".", maxSplits: 1, omittingEmptySubsequences: false)
        let intPart = Double(parts[0]) ?? 0
        let f = NumberFormatter()
        f.numberStyle = .decimal
        f.maximumFractionDigits = 0
        f.locale = Locale(identifier: currency == "INR" ? "en_IN" : "en_US")
        var out = f.string(from: NSNumber(value: intPart)) ?? "0"
        if text.contains(".") { out += "." + (parts.count > 1 ? String(parts[1]) : "") }
        return out
    }

    private func daysUntil(_ date: Date) -> Int {
        max(cal.dateComponents([.day], from: cal.startOfDay(for: now), to: date).day ?? 0, 0)
    }
    private func shortDate(_ d: Date) -> String { d.formatted(.dateTime.month(.abbreviated).day()).lowercased() }
    private func shortMonth(_ d: Date) -> String { d.formatted(.dateTime.month(.abbreviated)).lowercased() }
    private func monthWide(_ d: Date) -> String { d.formatted(.dateTime.month(.wide)).lowercased() }

    private func dismissKeyboard() {
        UIApplication.shared.sendAction(#selector(UIResponder.resignFirstResponder), to: nil, from: nil, for: nil)
    }
}

// Wrapping chip row for jar presets (mint tint + mint border when selected).
private struct FlowChips: View {
    let presets: [OnboardingView.JarPreset]
    let selected: OnboardingView.JarPreset?
    let onTap: (OnboardingView.JarPreset) -> Void

    var body: some View {
        // ponytail: fixed 2-row wrap via simple HStacks — 5 chips, no need for a layout engine.
        VStack(alignment: .leading, spacing: 10) {
            row(Array(presets.prefix(3)))
            row(Array(presets.suffix(2)))
        }
        .frame(maxWidth: .infinity, alignment: .leading)
    }

    private func row(_ items: [OnboardingView.JarPreset]) -> some View {
        HStack(spacing: 10) {
            ForEach(items, id: \.label) { p in
                Button { onTap(p) } label: {
                    PillChip(
                        label: p.label, emoji: p.emoji, selected: selected == p,
                        selectedTint: Palette.mintTint, selectedTextColor: Palette.mintText,
                        borderColor: Palette.mint
                    )
                }
                .buttonStyle(.pressable)
            }
        }
    }
}
