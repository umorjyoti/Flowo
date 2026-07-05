import SwiftUI
import SwiftData

// MARK: - F3 · Add a spend (the core loop — amount, category, save)

struct AddSpendSheet: View {
    @Environment(\.modelContext) private var context
    @Environment(\.dismiss) private var dismiss
    @Environment(AppSettings.self) private var settings

    @Query(filter: #Predicate<Txn> { $0.deletedAt == nil })
    private var txns: [Txn]
    @Query(filter: #Predicate<SpendCategory> { $0.deletedAt == nil }, sort: \SpendCategory.sortOrder)
    private var allCategories: [SpendCategory]

    /// Chips ranked most-used first, then by seed order.
    private var categories: [SpendCategory] {
        allCategories.sorted {
            $0.usageCount != $1.usageCount ? $0.usageCount > $1.usageCount : $0.sortOrder < $1.sortOrder
        }
    }

    @State private var amountText = ""
    @State private var note = ""
    @State private var selectedID: UUID?
    @State private var isIncome = false
    @State private var date = Date()
    @State private var showDatePicker = false

    private var amount: Double { Double(amountText) ?? 0 }
    private var selected: SpendCategory? { categories.first { $0.id == selectedID } ?? categories.first }

    var body: some View {
        VStack(spacing: 0) {
            topRow.riseIn(0)
            modeToggle.riseIn(0.03).padding(.top, 16)
            budgetCue.riseIn(0.05).padding(.top, 14)
            amountView.riseIn(0.05).padding(.top, 6)
            if isIncome {
                Spacer(minLength: 0).frame(height: 22)
            } else {
                chips.riseIn(0.15).padding(.top, 22)
            }
            noteAndDate.riseIn(0.2).padding(.top, 18)
            Spacer(minLength: 12)
            KeypadView(text: $amountText).riseIn(0.25).padding(.horizontal, 26)
            GradientCTA(title: "save it ✓", mint: isIncome) { save() }
                .riseIn(0.3)
                .opacity(amount > 0 ? 1 : 0.5)
                .padding(.horizontal, 22)
                .padding(.top, 8)
                .padding(.bottom, 30)
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .top)
        .background(Palette.bg.ignoresSafeArea())
        .sheet(isPresented: $showDatePicker) { datePickerSheet }
        .onAppear {
            guard selectedID == nil else { return }
            let recent = txns.max { $0.date < $1.date }?.categoryName
            selectedID = categories.first { $0.name == recent }?.id ?? categories.first?.id
        }
    }

    // MARK: top row

    private var topRow: some View {
        HStack {
            Button {
                Haptics.selection()
                dismiss()
            } label: {
                Text("✕").nunito(16, .bold).foregroundStyle(Palette.chipText)
                    .frame(width: 38, height: 38)
                    .background(Palette.chip, in: Circle())
            }
            .buttonStyle(.pressable)
            Spacer()
            Text("new spend").nunito(16, .heavy).foregroundStyle(Palette.ink)
            Spacer()
            Color.clear.frame(width: 38, height: 38)
        }
        .padding(.horizontal, 24)
        .padding(.top, 20)
    }

    // MARK: mode toggle (spent | added)

    private var modeToggle: some View {
        HStack(spacing: 8) {
            modeChip("spent", income: false)
            modeChip("added", income: true)
        }
    }

    private func modeChip(_ label: String, income: Bool) -> some View {
        Button {
            guard isIncome != income else { return }
            Haptics.selection()
            withAnimation(.springFast) { isIncome = income }
        } label: {
            PillChip(
                label: label,
                systemImage: income ? "arrow.up.circle.fill" : "arrow.down.circle.fill",
                selected: isIncome == income,
                selectedTint: income ? Palette.mintTint : Palette.lavenderTint,
                selectedTextColor: income ? Palette.mintText : Palette.lavenderText
            )
        }
        .buttonStyle(.pressable)
    }

    // MARK: budget cue

    private var budgetCue: some View {
        let left = Ledger.leftToday(txns: txns, settings: settings)
        return Text(isIncome
            ? "goes straight into this month's balance"
            : left >= 0
                ? "\(Money.format(left)) left in today's budget"
                : "\(Money.format(abs(left))) over today — logged is better than lost")
            .nunito(13, .bold)
            .foregroundStyle(Palette.inkFaint)
    }

    // MARK: amount

    private var amountView: some View {
        HStack(spacing: 1) {
            Text(amountDisplay)
                .nunito(58, .black)
                .foregroundStyle(Palette.ink)
                .tracking(-2)
            BlinkingCursor(height: 46)
        }
        .frame(maxWidth: .infinity)
    }

    /// Grouped currency display, preserving a trailing "." / decimals while typing.
    private var amountDisplay: String {
        guard !amountText.isEmpty else { return Money.format(0) }
        let parts = amountText.split(separator: ".", omittingEmptySubsequences: false)
        var result = Money.format(Double(parts[0]) ?? 0)
        if amountText.contains(".") {
            result += "." + (parts.count > 1 ? String(parts[1]) : "")
        }
        return result
    }

    // MARK: category chips

    private var chips: some View {
        // Capped, scrollable so many categories never push the keypad off-screen.
        ScrollView(.vertical, showsIndicators: false) {
            FlowLayout(spacing: 9, lineSpacing: 9) {
                ForEach(categories) { cat in
                    let c = Palette.category(cat.colorKey)
                    Button {
                        Haptics.selection()
                        selectedID = cat.id
                    } label: {
                        PillChip(
                            label: cat.name, emoji: cat.emoji,
                            selected: cat.id == selectedID,
                            tint: c.tint, selectedTint: c.tint,
                            textColor: c.text, selectedTextColor: c.text,
                            borderColor: c.border
                        )
                    }
                    .buttonStyle(.pressable)
                }
            }
            .padding(.horizontal, 22)
            .padding(.vertical, 2)
        }
        .frame(maxHeight: categories.count > 6 ? 98 : nil)
        .scrollBounceBehavior(.basedOnSize)
    }

    // MARK: note + date

    private var noteAndDate: some View {
        HStack(spacing: 10) {
            HStack {
                TextField("", text: $note,
                          prompt: Text(isIncome ? "add a note… \"july salary\"" : "add a note… \"boba w/ priya\"")
                              .foregroundColor(Palette.inkFaint))
                    .nunito(13.5, .semibold)
                    .foregroundStyle(Palette.ink)
                Spacer(minLength: 0)
            }
            .padding(.horizontal, 16)
            .padding(.vertical, 13)
            .background(Palette.surface, in: RoundedRectangle(cornerRadius: 18, style: .continuous))
            .shadow(color: Palette.cardShadow, radius: 2, y: 1)

            Button {
                Haptics.selection()
                showDatePicker = true
            } label: {
                HStack(spacing: 6) {
                    Image(systemName: "calendar")
                        .font(.system(size: 13, weight: .bold))
                        .foregroundStyle(Palette.chipText)
                    Text(dateLabel).nunito(12.5, .heavy).foregroundStyle(Palette.chipText)
                }
                .padding(.horizontal, 14)
                .padding(.vertical, 13)
                .background(Palette.chip, in: RoundedRectangle(cornerRadius: 18, style: .continuous))
            }
            .buttonStyle(.pressable)
        }
        .padding(.horizontal, 22)
    }

    private var dateLabel: String {
        let cal = Calendar.current
        if cal.isDateInToday(date) { return "today" }
        if cal.isDateInYesterday(date) { return "yesterday" }
        return date.formatted(.dateTime.day().month(.abbreviated)).lowercased()
    }

    private var datePickerSheet: some View {
        VStack(spacing: 8) {
            Text("when was it?").nunito(16, .heavy).foregroundStyle(Palette.ink).padding(.top, 20)
            DatePicker("", selection: $date, in: ...Date.now, displayedComponents: .date)
                .datePickerStyle(.graphical)
                .tint(Palette.lavender)
                .padding(.horizontal, 16)
            GradientCTA(title: "done ✓", pulse: false) {
                Haptics.selection()
                showDatePicker = false
            }
            .padding(.horizontal, 26)
            .padding(.bottom, 24)
        }
        .background(Palette.bg)
        .presentationDetents([.height(540)])
    }

    // MARK: save

    private func save() {
        guard amount > 0 else { return }
        // Preserve the current time on backdated entries so rows still sort naturally.
        let stamp = Calendar.current.isDateInToday(date) ? Date.now : date

        if isIncome {
            let txn = SpendService.logIncome(
                amount: amount,
                note: note.trimmingCharacters(in: .whitespaces),
                date: stamp, context: context
            )
            Haptics.soft()
            dismiss()
            ToastCenter.shared.show(
                emoji: "sf:arrow.up.circle.fill",
                message: "added! +\(Money.format(amount))",
                accent: "balance topped up",
                undo: { SpendService.delete(txn, context: context) }
            )
            return
        }

        guard let cat = selected else { return }
        let txn = SpendService.logSpend(
            amount: amount, category: cat,
            note: note.trimmingCharacters(in: .whitespaces),
            date: stamp,
            context: context, settings: settings
        )
        Haptics.soft()
        let streak = Ledger.streak(txns: (try? context.fetch(FetchDescriptor<Txn>())) ?? txns)
        dismiss()
        ToastCenter.shared.show(
            emoji: cat.emoji,
            message: "logged! \(Money.signed(amount, isIncome: false)) \(cat.name)",
            accent: streak > 0 ? "streak safe" : nil,
            undo: { SpendService.delete(txn, context: context) }
        )
    }
}

// MARK: - Wrapping, centered layout for the category chips
// ponytail: no wrap layout in the foundation; ~20 lines of Layout beats a dependency.

private struct FlowLayout: Layout {
    var spacing: CGFloat = 9
    var lineSpacing: CGFloat = 9

    func sizeThatFits(proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) -> CGSize {
        let rows = rows(subviews, maxW: proposal.width ?? .infinity)
        let width = (proposal.width ?? rows.map(\.width).max() ?? 0)
        let height = rows.map(\.height).reduce(0, +) + lineSpacing * CGFloat(max(rows.count - 1, 0))
        return CGSize(width: width, height: height)
    }

    func placeSubviews(in bounds: CGRect, proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) {
        var y = bounds.minY
        for row in rows(subviews, maxW: bounds.width) {
            var x = bounds.minX + (bounds.width - row.width) / 2
            for i in row.indices {
                let size = subviews[i].sizeThatFits(.unspecified)
                subviews[i].place(at: CGPoint(x: x, y: y), anchor: .topLeading, proposal: ProposedViewSize(size))
                x += size.width + spacing
            }
            y += row.height + lineSpacing
        }
    }

    private struct Row { var indices: [Int] = []; var width: CGFloat = 0; var height: CGFloat = 0 }

    private func rows(_ subviews: Subviews, maxW: CGFloat) -> [Row] {
        var rows: [Row] = []
        var row = Row()
        for i in subviews.indices {
            let size = subviews[i].sizeThatFits(.unspecified)
            let projected = row.width + (row.indices.isEmpty ? 0 : spacing) + size.width
            if projected > maxW, !row.indices.isEmpty {
                rows.append(row); row = Row()
            }
            row.width += (row.indices.isEmpty ? 0 : spacing) + size.width
            row.height = max(row.height, size.height)
            row.indices.append(i)
        }
        if !row.indices.isEmpty { rows.append(row) }
        return rows
    }
}
