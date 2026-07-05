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
            if topJar != nil || topLoan != nil {
                miniRow.riseIn(0.2).plainRow()
            }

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
        case 5..<12: "good morning ☁️"
        case 12..<17: "good afternoon ☁️"
        default: "good evening 🌙"
        }
    }

    private var header: some View {
        HStack(alignment: .center) {
            VStack(alignment: .leading, spacing: 2) {
                if settings.userName.isEmpty {
                    Text(greeting).nunito(22, .heavy).foregroundStyle(Palette.ink)
                } else {
                    Text(greeting).nunito(14, .semibold).foregroundStyle(Palette.inkSoft)
                    Text(settings.userName).nunito(22, .heavy).foregroundStyle(Palette.ink)
                }
            }
            Spacer()
            HStack(spacing: 8) {
                currencyChip
                Button {
                    Haptics.selection()
                    AppNav.shared.tab = .profile
                } label: {
                    Text("🌸").font(.system(size: 20))
                        .frame(width: 44, height: 44)
                        .background(Palette.lavenderTint, in: Circle())
                }
                .buttonStyle(.pressable)
            }
        }
        .padding(.horizontal, 24)
        .padding(.top, 64)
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
        .frame(maxWidth: .infinity, minHeight: 176, alignment: .topLeading)
        .padding(EdgeInsets(top: 26, leading: 24, bottom: 26, trailing: 24))
        .background(alignment: .topTrailing) {
            Circle().fill(.white.opacity(0.18))
                .frame(width: 120, height: 120)
                .offset(x: 20, y: -30)
                .floaty(period: 7)
        }
        .background(Palette.heroGradient)
        .clipShape(RoundedRectangle(cornerRadius: 32, style: .continuous))
        .rotation3DEffect(.degrees(flipped ? 180 : 0), axis: (0, 1, 0))
        .padding(.horizontal, 20)
        .padding(.top, 18)
        .contentShape(Rectangle())
        .onTapGesture {
            Haptics.selection()
            withAnimation(.springy) { flipped.toggle() }
        }
    }

    private var heroFront: some View {
        VStack(alignment: .leading, spacing: 0) {
            Text("balance this month")
                .nunito(13, .bold).foregroundStyle(.white.opacity(0.75)).tracking(0.4)
            AmountText(value: stats.balance, font: Fonts.nunito(44, .black))
                .foregroundStyle(.white)
                .padding(.top, 4)
            HStack(spacing: 8) {
                glassChip("↓ spent \(Money.format(stats.spent))")
                glassChip("↑ added \(Money.format(stats.added))")
            }
            .padding(.top, 14)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
    }

    private var heroBack: some View {
        VStack(alignment: .leading, spacing: 8) {
            Text("this month, so far").nunito(13, .bold).foregroundStyle(.white.opacity(0.75))
            mathRow("opened with", stats.openedWith)
            mathRow("added", stats.added)
            mathRow("spent", stats.spent)
            Rectangle().fill(.white.opacity(0.3)).frame(height: 1).padding(.vertical, 2)
            mathRow("balance", stats.balance, emphasis: true)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
    }

    private func mathRow(_ label: String, _ value: Double, emphasis: Bool = false) -> some View {
        HStack {
            Text(label).nunito(13, emphasis ? .heavy : .semibold).foregroundStyle(.white.opacity(emphasis ? 1 : 0.8))
            Spacer()
            Text(Money.format(value)).nunito(emphasis ? 17 : 14, emphasis ? .black : .heavy).foregroundStyle(.white)
        }
    }

    private func glassChip(_ text: String) -> some View {
        Text(text)
            .nunito(12.5, .bold).foregroundStyle(.white)
            .padding(.horizontal, 14).padding(.vertical, 7)
            .background(.white.opacity(0.22), in: RoundedRectangle(cornerRadius: 16, style: .continuous))
    }

    // MARK: mini-cards (jar + loan)

    private var miniRow: some View {
        HStack(spacing: 12) {
            if let jar = topJar { jarCard(jar) }
            if let loan = topLoan { loanCard(loan) }
        }
        .padding(.horizontal, 20)
        .padding(.top, 16)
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
        Text("nothing logged yet today — that's fine, log it when it happens ☁️")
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
            emoji: "🗑️",
            message: "removed \(txn.categoryName)",
            undo: { SpendService.restore(txn, context: context) }
        )
    }

    // ponytail: no SpendService method for re-categorising, so mutate fields directly + save.
    private func changeCategory(_ txn: Txn, to cat: SpendCategory) {
        txn.categoryName = cat.name
        txn.categoryEmoji = cat.emoji
        txn.categoryColorKey = cat.colorKey
        txn.updatedAt = .now
        try? context.save()
        Haptics.selection()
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
