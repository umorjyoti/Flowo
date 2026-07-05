import SwiftUI
import SwiftData

// MARK: - Profile / settings (tab 4) — extends the design language, no dedicated mockup

struct ProfileView: View {
    @Environment(\.modelContext) private var context
    @Environment(AppSettings.self) private var settings

    @Query(filter: #Predicate<SpendCategory> { $0.deletedAt == nil }, sort: \SpendCategory.sortOrder)
    private var categories: [SpendCategory]
    @Query(filter: #Predicate<Jar> { $0.deletedAt == nil }, sort: \Jar.createdAt)
    private var jars: [Jar]

    @State private var showAddCategory = false

    var body: some View {
        @Bindable var settings = settings
        ScrollView(showsIndicators: false) {
            VStack(alignment: .leading, spacing: 16) {
                Text("you 🙂").nunito(26, .black).foregroundStyle(Palette.ink)
                    .padding(.top, 10).riseIn(0)

                nameCard(settings).riseIn(0.1)
                currencyCard(settings).riseIn(0.15)
                appearanceCard(settings).riseIn(0.2)
                categoriesCard.riseIn(0.25)
                roundUpsCard(settings).riseIn(0.3)
                privacyCard(settings).riseIn(0.35)

                Text("flowo · track the flow ☁️ · v0.1")
                    .nunito(11, .semibold).foregroundStyle(Palette.inkFaint)
                    .frame(maxWidth: .infinity)
                    .padding(.top, 8).riseIn(0.4)
            }
            .padding(.horizontal, 22)
            .padding(.bottom, 120)
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .background(Palette.bg)
        .sheet(isPresented: $showAddCategory) {
            AddCategorySheet(nextSortOrder: (categories.map(\.sortOrder).max() ?? -1) + 1)
        }
    }

    // MARK: name

    private func nameCard(_ settings: AppSettings) -> some View {
        section("name") {
            TextField("what should we call you?", text: Binding(
                get: { settings.userName },
                set: { settings.userName = $0 }))
                .nunito(16, .bold).foregroundStyle(Palette.ink)
        }
    }

    // MARK: currency

    private func currencyCard(_ settings: AppSettings) -> some View {
        section("currency") {
            HStack(spacing: 8) {
                ForEach(Money.currencies, id: \.code) { cur in
                    Button {
                        Haptics.selection(); settings.currencyCode = cur.code
                    } label: {
                        PillChip(label: cur.code, emoji: cur.symbol, selected: settings.currencyCode == cur.code)
                    }
                    .buttonStyle(.pressable)
                }
            }
        }
    }

    // MARK: appearance

    private func appearanceCard(_ settings: AppSettings) -> some View {
        section("appearance") {
            HStack(spacing: 8) {
                ForEach([("system", "🌗"), ("light", "☀️"), ("dark", "🌙")], id: \.0) { key, emoji in
                    Button {
                        Haptics.selection(); settings.themeOverride = key
                    } label: {
                        PillChip(label: key, emoji: emoji, selected: settings.themeOverride == key)
                    }
                    .buttonStyle(.pressable)
                }
            }
        }
    }

    // MARK: categories

    private var categoriesCard: some View {
        section("categories") {
            VStack(spacing: 0) {
                ForEach(categories) { cat in
                    CategoryRow(category: cat) {
                        Haptics.soft()
                        cat.deletedAt = .now
                        cat.updatedAt = .now
                        try? context.save()
                    }
                }
                Button {
                    Haptics.selection(); showAddCategory = true
                } label: {
                    HStack(spacing: 12) {
                        Text("+").nunito(18, .heavy).foregroundStyle(Palette.inkSoft)
                            .frame(width: 34, height: 34)
                            .background(Palette.chip, in: Circle())
                        Text("add category").nunito(14, .heavy).foregroundStyle(Palette.inkSoft)
                        Spacer()
                    }
                    .padding(.vertical, 8)
                    .contentShape(Rectangle())
                }
                .buttonStyle(.pressable)
            }
        }
    }

    // MARK: round-ups

    private func roundUpsCard(_ settings: AppSettings) -> some View {
        section("round-ups") {
            VStack(alignment: .leading, spacing: 14) {
                Toggle(isOn: Binding(
                    get: { settings.roundUpEnabled },
                    set: { Haptics.selection(); settings.roundUpEnabled = $0 })) {
                    Text("round up spends into a jar").nunito(14, .bold).foregroundStyle(Palette.ink)
                }
                .tint(Palette.mint)

                if settings.roundUpEnabled {
                    HStack(spacing: 8) {
                        ForEach([10.0, 50.0, 100.0], id: \.self) { unit in
                            Button {
                                Haptics.selection(); settings.roundUpUnit = unit
                            } label: {
                                PillChip(label: "\(Money.symbol())\(Int(unit))",
                                         selected: settings.roundUpUnit == unit)
                            }
                            .buttonStyle(.pressable)
                        }
                    }
                    if !jars.isEmpty {
                        Menu {
                            ForEach(jars) { jar in
                                Button("\(jar.emoji) \(jar.name)") {
                                    Haptics.selection(); settings.roundUpJarID = jar.id.uuidString
                                }
                            }
                        } label: {
                            HStack(spacing: 6) {
                                Text("into").nunito(13, .bold).foregroundStyle(Palette.inkSoft)
                                Text(selectedJarLabel).nunito(13, .heavy).foregroundStyle(Palette.lavenderText)
                                Image(systemName: "chevron.up.chevron.down").font(.system(size: 10, weight: .heavy))
                                    .foregroundStyle(Palette.inkSoft)
                            }
                            .padding(.horizontal, 14).padding(.vertical, 9)
                            .background(Palette.lavenderTint, in: Capsule())
                        }
                    }
                }
            }
        }
    }

    private var selectedJarLabel: String {
        if let jar = jars.first(where: { $0.id.uuidString == settings.roundUpJarID }) {
            return "\(jar.emoji) \(jar.name)"
        }
        return "pick a jar"
    }

    // MARK: privacy

    private func privacyCard(_ settings: AppSettings) -> some View {
        section("privacy") {
            Toggle(isOn: Binding(
                get: { settings.appLockEnabled },
                set: { Haptics.selection(); settings.appLockEnabled = $0 })) {
                Text("lock with Face ID").nunito(14, .bold).foregroundStyle(Palette.ink)
            }
            .tint(Palette.mint)
        }
    }

    // MARK: section shell

    private func section<Content: View>(_ title: String, @ViewBuilder content: () -> Content) -> some View {
        SoftCard(radius: 24, padding: 18) {
            VStack(alignment: .leading, spacing: 12) {
                Text(title).nunito(12, .heavy).foregroundStyle(Palette.inkSoft)
                content()
            }
            .frame(maxWidth: .infinity, alignment: .leading)
        }
    }
}

// MARK: - Category row with swipe-to-soft-delete

private struct CategoryRow: View {
    let category: SpendCategory
    let onDelete: () -> Void

    @State private var offset: CGFloat = 0
    private let revealed: CGFloat = -72

    var body: some View {
        ZStack(alignment: .trailing) {
            Button {
                onDelete()
                withAnimation(.springFast) { offset = 0 }
            } label: {
                Text("delete").nunito(12, .heavy).foregroundStyle(.white)
                    .frame(width: 64, height: 44)
                    .background(Palette.peach, in: RoundedRectangle(cornerRadius: 14, style: .continuous))
            }
            .buttonStyle(.pressable)
            .opacity(offset < -8 ? 1 : 0)

            HStack(spacing: 12) {
                EmojiIcon(emoji: category.emoji, tint: Palette.category(category.colorKey).tint, size: 34)
                Text(category.name).nunito(14.5, .heavy).foregroundStyle(Palette.ink)
                Spacer()
                Text("used \(category.usageCount)×").nunito(11.5, .semibold).foregroundStyle(Palette.inkFaint)
            }
            .padding(.vertical, 8)
            .background(Palette.surface)
            .offset(x: offset)
            .gesture(
                DragGesture(minimumDistance: 12)
                    .onChanged { v in offset = max(min(v.translation.width, 0), revealed) }
                    .onEnded { v in
                        withAnimation(.springFast) { offset = v.translation.width < -40 ? revealed : 0 }
                    }
            )
        }
    }
}

// MARK: - Add category sheet

private struct AddCategorySheet: View {
    let nextSortOrder: Int

    @Environment(\.modelContext) private var context
    @Environment(\.dismiss) private var dismiss

    @State private var emoji = "✨"
    @State private var name = ""
    @State private var colorKey = "lavender"

    private let colors = ["pink", "sand", "blue", "mint", "lavender", "peach"]
    private var canSave: Bool { !name.trimmingCharacters(in: .whitespaces).isEmpty && !emoji.isEmpty }

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 22) {
                Text("new category ✨").nunito(20, .black).foregroundStyle(Palette.ink).padding(.top, 8)

                field("emoji") {
                    TextField("✨", text: $emoji)
                        .nunito(24, .bold)
                        .onChange(of: emoji) { _, new in
                            emoji = new.isEmpty ? "" : String(new.suffix(1))
                        }
                        .frame(width: 64, height: 64)
                        .multilineTextAlignment(.center)
                        .background(Palette.category(colorKey).tint, in: RoundedRectangle(cornerRadius: 18, style: .continuous))
                }

                field("name") {
                    TextField("coffee", text: $name)
                        .nunito(16, .bold).foregroundStyle(Palette.ink)
                        .padding(14)
                        .background(Palette.surface, in: RoundedRectangle(cornerRadius: 16, style: .continuous))
                }

                field("colour") {
                    HStack(spacing: 10) {
                        ForEach(colors, id: \.self) { key in
                            Button {
                                Haptics.selection(); colorKey = key
                            } label: {
                                Circle().fill(Palette.category(key).border)
                                    .frame(width: 34, height: 34)
                                    .overlay(Circle().strokeBorder(Palette.ink.opacity(colorKey == key ? 0.35 : 0), lineWidth: 2).padding(-3))
                            }
                            .buttonStyle(.pressable)
                        }
                    }
                }

                GradientCTA(title: "add category", pulse: false) { save() }
                    .disabled(!canSave)
                    .opacity(canSave ? 1 : 0.5)
                    .padding(.top, 4)
            }
            .padding(24)
        }
        .background(Palette.bg)
        .presentationDetents([.medium, .large])
        .presentationDragIndicator(.visible)
    }

    private func field<Content: View>(_ title: String, @ViewBuilder content: () -> Content) -> some View {
        VStack(alignment: .leading, spacing: 8) {
            Text(title).nunito(12, .heavy).foregroundStyle(Palette.inkSoft)
            content()
        }
    }

    private func save() {
        guard canSave else { return }
        Haptics.soft()
        context.insert(SpendCategory(name: name.trimmingCharacters(in: .whitespaces),
                                     emoji: emoji, colorKey: colorKey, sortOrder: nextSortOrder))
        try? context.save()
        dismiss()
    }
}
