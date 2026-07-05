import SwiftUI
import SwiftData

// MARK: - F2 · Home (the hub — every zone is a door)

struct HomeView: View {
    @Environment(\.modelContext) private var context
    @Environment(AppSettings.self) private var settings

    @Query(filter: #Predicate<Txn> { $0.deletedAt == nil }, sort: \Txn.date, order: .reverse)
    private var txns: [Txn]
    @Query(filter: #Predicate<Jar> { $0.deletedAt == nil })
    private var jars: [Jar]
    @Query(filter: #Predicate<Loan> { $0.deletedAt == nil })
    private var loans: [Loan]
    @Query(filter: #Predicate<SpendCategory> { $0.deletedAt == nil }, sort: \SpendCategory.sortOrder)
    private var categories: [SpendCategory]
    @Query(filter: #Predicate<Investment> { $0.deletedAt == nil })
    private var investments: [Investment]

    @State private var flipped = false
    @State private var categoryTarget: Txn?

    // MARK: derived

    private var stats: Ledger.MonthStats { Ledger.stats(for: .now, txns: txns, settings: settings) }
    private var spentToday: Double { Ledger.spentToday(txns: txns) }
    private var todays: [Txn] { txns.filter { Calendar.current.isDate($0.date, inSameDayAs: .now) } }
    private var topJar: Jar? { jars.max { $0.progress < $1.progress } }
    private var topLoan: Loan? {
        loans.filter { !$0.isPaidOff }.max { $0.percentPaid < $1.percentPaid } ?? loans.first
    }

    var body: some View {
        List {
            header.riseIn(0).plainRow()
            heroCard.riseIn(0.1).plainRow()
            miniRow.riseIn(0.2).plainRow()

            todayHeader.riseIn(0.3).plainRow()
            if todays.isEmpty {
                todayEmpty.plainRow()
            } else {
                ForEach(todays) { txn in
                    TxnRow(txn: txn)
                        .padding(.horizontal, 20)
                        .padding(.bottom, 10)
                        .plainRow()
                        .swipeActions(edge: .trailing, allowsFullSwipe: true) {
                            Button(role: .destructive) { delete(txn) } label: { Label("delete", systemImage: "trash") }
                        }
                        .swipeActions(edge: .leading, allowsFullSwipe: false) {
                            Button { categoryTarget = txn } label: { Label("category", systemImage: "tag") }
                                .tint(Palette.lavender)
                        }
                }
            }

            Color.clear.frame(height: 110).plainRow()
        }
        .listStyle(.plain)
        .scrollContentBackground(.hidden)
        .environment(\.defaultMinListRowHeight, 0)
        .background(Palette.bg.ignoresSafeArea())
        .confirmationDialog("change category", isPresented: dialogShown, presenting: categoryTarget) { txn in
            ForEach(categories) { cat in
                Button("\(cat.emoji)  \(cat.name)") { changeCategory(txn, to: cat) }
            }
        }
    }

    private var dialogShown: Binding<Bool> {
        Binding(get: { categoryTarget != nil }, set: { if !$0 { categoryTarget = nil } })
    }

    // MARK: header

    private var greeting: String {
        switch Calendar.current.component(.hour, from: .now) {
        case 5..<12: "good morning"
        case 12..<17: "good afternoon"
        default: "good evening"
        }
    }

    private var header: some View {
        HStack(alignment: .center) {
            VStack(alignment: .leading, spacing: 2) {
                QuoteTicker(greeting: greeting)
                Text(settings.userName.isEmpty ? "hey there" : settings.userName)
                    .nunito(22, .heavy).foregroundStyle(Palette.ink)
            }
            Spacer()
            HStack(spacing: 8) {
                currencyChip
                Button {
                    Haptics.selection()
                    AppNav.shared.tab = .profile
                } label: {
                    Image(systemName: "person.fill")
                        .font(.system(size: 17, weight: .semibold))
                        .foregroundStyle(Palette.lavender)
                        .frame(width: 44, height: 44)
                        .background(Palette.lavenderTint, in: Circle())
                }
                .buttonStyle(.pressable)
            }
        }
        .padding(.horizontal, 24)
        .padding(.top, 10)
        .padding(.bottom, 4)
    }

    private var currencyChip: some View {
        Menu {
            ForEach(Money.currencies, id: \.code) { c in
                Button("\(c.symbol)  \(c.code)") { settings.currencyCode = c.code }
            }
        } label: {
            Text("\(Money.symbol()) ▾")
                .nunito(12, .heavy)
                .foregroundStyle(Palette.chipText)
                .padding(.horizontal, 12)
                .frame(height: 30)
                .background(Palette.chip, in: RoundedRectangle(cornerRadius: 16, style: .continuous))
                .contentShape(Rectangle())
        }
    }

    // MARK: balance hero (tap → 3D flip to month math)

    private var heroCard: some View {
        ZStack {
            heroFront.opacity(flipped ? 0 : 1)
            heroBack.opacity(flipped ? 1 : 0).rotation3DEffect(.degrees(180), axis: (0, 1, 0))
        }
        .frame(maxWidth: .infinity, alignment: .topLeading)
        .padding(EdgeInsets(top: 24, leading: 24, bottom: 24, trailing: 24))
        .background(alignment: .topTrailing) {
            Circle().fill(.white.opacity(0.18))
                .frame(width: 120, height: 120)
                .offset(x: 20, y: -30)
                .floaty(period: 7)
        }
        .background(Palette.heroGradient)
        .clipShape(RoundedRectangle(cornerRadius: 32, style: .continuous))
        .rotation3DEffect(.degrees(flipped ? 180 : 0), axis: (0, 1, 0))
        .overlay(alignment: .topTrailing) { eyeButton }
        .padding(.horizontal, 20)
        .padding(.top, 18)
        .contentShape(Rectangle())
        .onTapGesture {
            Haptics.selection()
            withAnimation(.springy) { flipped.toggle() }
        }
    }

    /// Reveal needs Face ID; hiding is free. Persisted, so it survives flips and launches.
    private var eyeButton: some View {
        Button {
            if settings.balanceHidden {
                Biometrics.authenticate(reason: "View your balance") { ok in
                    guard ok else { return }
                    Haptics.soft()
                    withAnimation(.springFast) { settings.balanceHidden = false }
                }
            } else {
                Haptics.selection()
                withAnimation(.springFast) { settings.balanceHidden = true }
            }
        } label: {
            Image(systemName: settings.balanceHidden ? "eye.slash.fill" : "eye.fill")
                .font(.system(size: 15, weight: .semibold))
                .foregroundStyle(.white.opacity(0.9))
                .frame(width: 38, height: 38)
                .background(.white.opacity(0.18), in: Circle())
        }
        .buttonStyle(.pressable)
        .rotation3DEffect(.degrees(flipped ? 180 : 0), axis: (0, 1, 0))
        .padding(14)
    }

    private func maskedAmount(_ value: Double) -> String {
        settings.balanceHidden ? "••••••" : Money.format(value)
    }

    private var heroFront: some View {
        VStack(alignment: .leading, spacing: 0) {
            Text("balance this month")
                .nunito(13, .bold).foregroundStyle(.white.opacity(0.75)).tracking(0.4)
            Group {
                if settings.balanceHidden {
                    Text("••••••").nunito(44, .black).foregroundStyle(.white)
                } else {
                    AmountText(value: stats.balance, font: Fonts.nunito(44, .black))
                        .foregroundStyle(.white)
                }
            }
            .padding(.top, 4)
            HStack(spacing: 8) {
                glassChip("↓ spent \(maskedAmount(stats.spent))")
                glassChip("↑ added \(maskedAmount(stats.added))")
            }
            .padding(.top, 14)
            .padding(.trailing, 44) // clear the eye button
        }
        .frame(maxWidth: .infinity, alignment: .leading)
    }

    // compact: the taller flip face decides the card height, so this stays tight
    private var heroBack: some View {
        VStack(alignment: .leading, spacing: 5) {
            Text("this month, so far").nunito(12, .bold).foregroundStyle(.white.opacity(0.75))
            mathRow("opened with", stats.openedWith)
            mathRow("added", stats.added)
            mathRow("spent", stats.spent)
            Rectangle().fill(.white.opacity(0.3)).frame(height: 1)
            mathRow("balance", stats.balance, emphasis: true)
        }
        .padding(.trailing, 40) // clear the eye button
        .frame(maxWidth: .infinity, alignment: .leading)
    }

    private func mathRow(_ label: String, _ value: Double, emphasis: Bool = false) -> some View {
        HStack {
            Text(label).nunito(12, emphasis ? .heavy : .semibold).foregroundStyle(.white.opacity(emphasis ? 1 : 0.8))
            Spacer()
            Text(maskedAmount(value)).nunito(emphasis ? 15 : 12.5, emphasis ? .black : .heavy).foregroundStyle(.white)
        }
    }

    private func glassChip(_ text: String) -> some View {
        Text(text)
            .nunito(12.5, .bold).foregroundStyle(.white)
            .padding(.horizontal, 14).padding(.vertical, 7)
            .background(.white.opacity(0.22), in: RoundedRectangle(cornerRadius: 16, style: .continuous))
    }

    // MARK: mini-cards (jar + loans / investments + goal — every zone is a door)

    private var miniRow: some View {
        VStack(spacing: 12) {
            HStack(spacing: 12) {
                if let jar = topJar { jarCard(jar) } else { emptyJarCard }
                if let loan = topLoan { loanCard(loan) } else { emptyLoanCard }
            }
            HStack(spacing: 12) {
                investmentsCard
                goalCard
            }
        }
        .padding(.horizontal, 20)
        .padding(.top, 16)
    }

    private var emptyJarCard: some View {
        Button {
            Haptics.selection()
            AppNav.shared.tab = .jars
        } label: {
            miniPrompt(icon: "archivebox.fill", title: "jars", line: "start saving for a dream", tint: Palette.mintTint, text: Palette.mintText, accent: Palette.mint)
        }
        .buttonStyle(.pressable)
    }

    private var emptyLoanCard: some View {
        NavigationLink {
            LoansView()
        } label: {
            miniPrompt(icon: "creditcard.fill", title: "loans", line: "nothing owed — track one?", tint: Palette.peachTint, text: Palette.peachText, accent: Palette.peach)
        }
        .buttonStyle(.pressable)
    }

    private var investmentsCard: some View {
        let current = investments.reduce(0) { $0 + $1.currentValue }
        let invested = investments.reduce(0) { $0 + $1.invested }
        let gainPct = invested > 0 ? (current - invested) / invested * 100 : 0
        return NavigationLink {
            InvestmentsView()
        } label: {
            if investments.isEmpty {
                miniPrompt(icon: "chart.line.uptrend.xyaxis", title: "investments", line: "plant something", tint: Palette.blueTint, text: Palette.blueText, accent: Palette.blueBar)
            } else {
                VStack(alignment: .leading, spacing: 0) {
                    Image(systemName: "chart.line.uptrend.xyaxis")
                        .font(.system(size: 17, weight: .semibold)).foregroundStyle(Palette.blueBar)
                    Text("investments").nunito(13, .heavy).foregroundStyle(Palette.blueText).padding(.top, 8)
                    Text(Money.compact(current)).nunito(17, .black).foregroundStyle(Palette.blueText).padding(.top, 6)
                    Text(String(format: "%+.1f%%", gainPct))
                        .nunito(11.5, .heavy)
                        .foregroundStyle(gainPct >= 0 ? Palette.mint : Palette.peach)
                        .padding(.top, 2)
                }
                .frame(maxWidth: .infinity, alignment: .leading)
                .padding(16)
                .background(Palette.blueTint, in: RoundedRectangle(cornerRadius: 24, style: .continuous))
            }
        }
        .buttonStyle(.pressable)
    }

    private var goalCard: some View {
        let jarsTotal = jars.reduce(0) { $0 + $1.saved }
        let invTotal = investments.reduce(0) { $0 + $1.currentValue }
        let netWorth = stats.balance + jarsTotal + invTotal
        let progress = settings.goalAmount > 0 ? min(netWorth / settings.goalAmount, 1) : 0
        return NavigationLink {
            GoalView()
        } label: {
            if settings.goalAmount <= 0 {
                miniPrompt(icon: "target", title: "goal", line: "give money a mission", tint: Palette.lavenderTint, text: Palette.lavenderText, accent: Palette.lavender)
            } else {
                VStack(alignment: .leading, spacing: 0) {
                    Image(systemName: "target")
                        .font(.system(size: 17, weight: .semibold)).foregroundStyle(Palette.lavender)
                    Text(settings.goalName.isEmpty ? "the goal" : settings.goalName)
                        .nunito(13, .heavy).foregroundStyle(Palette.lavenderText).lineLimit(1).padding(.top, 8)
                    AnimatedBar(progress: progress, color: Palette.lavender, track: Palette.lavenderText.opacity(0.15), height: 7)
                        .padding(.top, 8)
                    Text("\(Int(progress * 100))% there")
                        .nunito(11.5, .bold).foregroundStyle(Palette.lavenderSoft).padding(.top, 6)
                }
                .frame(maxWidth: .infinity, alignment: .leading)
                .padding(16)
                .background(Palette.lavenderTint, in: RoundedRectangle(cornerRadius: 24, style: .continuous))
            }
        }
        .buttonStyle(.pressable)
    }

    private func miniPrompt(icon: String, title: String, line: String, tint: Color, text: Color, accent: Color) -> some View {
        VStack(alignment: .leading, spacing: 0) {
            Image(systemName: icon)
                .font(.system(size: 17, weight: .semibold)).foregroundStyle(accent)
            Text(title).nunito(13, .heavy).foregroundStyle(text).padding(.top, 8)
            Text(line).nunito(11.5, .bold).foregroundStyle(text.opacity(0.7))
                .lineLimit(2).padding(.top, 6)
        }
        .frame(maxWidth: .infinity, minHeight: 96, alignment: .topLeading)
        .padding(16)
        .background(tint.opacity(0.55), in: RoundedRectangle(cornerRadius: 24, style: .continuous))
        .overlay {
            RoundedRectangle(cornerRadius: 24, style: .continuous)
                .strokeBorder(style: StrokeStyle(lineWidth: 1.5, dash: [6]))
                .foregroundStyle(text.opacity(0.35))
        }
    }

    private func jarCard(_ jar: Jar) -> some View {
        let c = Palette.category(jar.colorKey)
        return Button {
            Haptics.selection()
            AppNav.shared.tab = .jars
        } label: {
            VStack(alignment: .leading, spacing: 0) {
                Text(jar.emoji).font(.system(size: 20)).bobble()
                Text(jar.name).nunito(13, .heavy).foregroundStyle(c.text).lineLimit(1).padding(.top, 6)
                AnimatedBar(progress: jar.progress, color: c.bar, track: c.text.opacity(0.15), height: 7).padding(.top, 8)
                Text("\(Money.compact(jar.saved)) / \(Money.compact(jar.goal))")
                    .nunito(11.5, .bold).foregroundStyle(c.text.opacity(0.75)).padding(.top, 6)
            }
            .frame(maxWidth: .infinity, alignment: .leading)
            .padding(16)
            .background(c.tint, in: RoundedRectangle(cornerRadius: 24, style: .continuous))
        }
        .buttonStyle(.pressable)
    }

    private func loanCard(_ loan: Loan) -> some View {
        NavigationLink {
            LoansView()
        } label: {
            VStack(alignment: .leading, spacing: 0) {
                Text(loan.emoji).font(.system(size: 20)).bobble(delay: 0.4)
                Text(loan.name).nunito(13, .heavy).foregroundStyle(Palette.peachText).lineLimit(1).padding(.top, 6)
                AnimatedBar(progress: loan.percentPaid, color: Palette.peach, track: Palette.peachText.opacity(0.15), height: 7).padding(.top, 8)
                Text("\(Int(loan.percentPaid * 100))% paid 🎉")
                    .nunito(11.5, .bold).foregroundStyle(Palette.peachSoft).padding(.top, 6)
            }
            .frame(maxWidth: .infinity, alignment: .leading)
            .padding(16)
            .background(Palette.peachTint, in: RoundedRectangle(cornerRadius: 24, style: .continuous))
        }
        .buttonStyle(.pressable)
    }

    // MARK: today

    private var todayHeader: some View {
        Button {
            Haptics.selection()
            AppNav.shared.tab = .insights
        } label: {
            HStack(alignment: .firstTextBaseline) {
                Text("today").nunito(15, .heavy).foregroundStyle(Palette.ink)
                Spacer()
                Text(Money.signed(spentToday, isIncome: false)).nunito(12, .bold).foregroundStyle(Palette.inkFaint)
            }
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .padding(.horizontal, 24)
        .padding(.top, 18)
        .padding(.bottom, 12)
    }

    private var todayEmpty: some View {
        Text("nothing logged yet today — that's fine, log it when it happens")
            .nunito(13.5, .semibold)
            .foregroundStyle(Palette.inkSoft)
            .multilineTextAlignment(.center)
            .frame(maxWidth: .infinity)
            .padding(.horizontal, 32)
            .padding(.vertical, 8)
    }

    // MARK: writes

    private func delete(_ txn: Txn) {
        SpendService.delete(txn, context: context)
        Haptics.soft()
        ToastCenter.shared.show(
            emoji: "sf:trash.fill",
            message: "removed \(txn.categoryName)",
            undo: { SpendService.restore(txn, context: context) }
        )
    }

    private func changeCategory(_ txn: Txn, to cat: SpendCategory) {
        SpendService.recategorise(txn, to: cat, context: context)
        Haptics.selection()
    }
}

// MARK: - Quote ticker (greeting first, then shuffled short finance quotes)

private struct QuoteTicker: View {
    let greeting: String
    @State private var items: [String] = []
    @State private var index = 0
    private let timer = Timer.publish(every: 8, on: .main, in: .common).autoconnect()

    var body: some View {
        Text(items.isEmpty ? greeting : items[index])
            .nunito(14, .semibold)
            .foregroundStyle(Palette.inkSoft)
            .lineLimit(1)
            .minimumScaleFactor(0.8)
            .id(index)
            .transition(.opacity.combined(with: .move(edge: .top)))
            .onAppear {
                guard items.isEmpty else { return }
                items = [greeting] + QuoteBank.all.shuffled()
            }
            .onReceive(timer) { _ in
                withAnimation(.easeInOut(duration: 0.5)) {
                    index = (index + 1) % items.count
                }
            }
    }
}

// MARK: - Transaction row (with just-saved highlight)

private struct TxnRow: View {
    let txn: Txn
    @State private var highlight = false

    private var c: Palette.CategoryColors { Palette.category(txn.categoryColorKey) }

    var body: some View {
        HStack(spacing: 12) {
            EmojiIcon(emoji: txn.categoryEmoji, tint: highlight ? Palette.surface : c.tint)
            VStack(alignment: .leading, spacing: 2) {
                Text(txn.note.isEmpty ? txn.categoryName : txn.note)
                    .nunito(14, .heavy).foregroundStyle(Palette.ink).lineLimit(1)
                Text("\(txn.categoryName) · \(timeLabel(txn.date))")
                    .nunito(11.5, .semibold).foregroundStyle(Palette.inkFaint)
            }
            Spacer(minLength: 8)
            Text(Money.signed(txn.amount, isIncome: txn.isIncome))
                .nunito(14, .heavy).foregroundStyle(Palette.ink)
        }
        .padding(EdgeInsets(top: 12, leading: 14, bottom: 12, trailing: 14))
        .background(highlight ? Palette.pinkTint : Palette.surface, in: RoundedRectangle(cornerRadius: 20, style: .continuous))
        .overlay {
            if highlight {
                RoundedRectangle(cornerRadius: 20, style: .continuous).strokeBorder(Palette.pinkBorder, lineWidth: 1.5)
            }
        }
        .shadow(color: Palette.cardShadow, radius: 2, y: 1)
        .onAppear {
            guard Date().timeIntervalSince(txn.date) < 3 else { return }
            highlight = true
            DispatchQueue.main.asyncAfter(deadline: .now() + 2) {
                withAnimation(.easeOut(duration: 0.4)) { highlight = false }
            }
        }
    }

    private func timeLabel(_ date: Date) -> String {
        if Date().timeIntervalSince(date) < 12 { return "just now" }
        return TxnRow.timeFormatter.string(from: date).lowercased()
    }

    private static let timeFormatter: DateFormatter = {
        let f = DateFormatter(); f.dateFormat = "h:mm a"; return f
    }()
}

private extension View {
    /// Chrome-free List row: no separators, no default background, edge-to-edge.
    func plainRow() -> some View {
        listRowInsets(EdgeInsets())
            .listRowSeparator(.hidden)
            .listRowBackground(Color.clear)
    }
}
