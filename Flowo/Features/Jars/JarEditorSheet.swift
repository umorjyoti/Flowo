import SwiftUI
import SwiftData

// MARK: - F4 · new / edit jar sheet

struct JarEditorSheet: View {
    /// nil → create a new jar; non-nil → edit in place.
    let jar: Jar?

    @Environment(\.modelContext) private var context
    @Environment(\.dismiss) private var dismiss

    @State private var emoji: String
    @State private var name: String
    @State private var goalText: String
    @State private var colorKey: String
    @State private var hasTarget: Bool
    @State private var target: Date

    private let emojis = ["🏝️", "🎧", "🎂", "🚗", "🏠", "💍", "🎮", "📷", "✈️", "✨"]
    private let colors = ["mint", "lavender", "peach", "pink", "blue"]

    init(jar: Jar?) {
        self.jar = jar
        _emoji = State(initialValue: jar?.emoji ?? "🏝️")
        _name = State(initialValue: jar?.name ?? "")
        _goalText = State(initialValue: jar.map { String(Int($0.goal)) } ?? "")
        _colorKey = State(initialValue: jar?.colorKey ?? "mint")
        _hasTarget = State(initialValue: jar == nil || jar?.targetDate != nil)
        _target = State(initialValue: jar?.targetDate ?? Calendar.current.date(byAdding: .month, value: 6, to: .now)!)
    }

    private var goal: Double { Double(goalText) ?? 0 }
    private var canSave: Bool { !name.trimmingCharacters(in: .whitespaces).isEmpty && goal > 0 }

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 22) {
                Text(jar == nil ? "new jar 🫙" : "edit jar")
                    .nunito(20, .black).foregroundStyle(Palette.ink)
                    .padding(.top, 8)

                field("pick an emoji") {
                    ScrollView(.horizontal, showsIndicators: false) {
                        HStack(spacing: 10) {
                            ForEach(emojis, id: \.self) { e in
                                Button {
                                    Haptics.selection(); emoji = e
                                } label: {
                                    Text(e).font(.system(size: 26))
                                        .frame(width: 48, height: 48)
                                        .background(emoji == e ? Palette.category(colorKey).tint : Palette.chip,
                                                    in: RoundedRectangle(cornerRadius: 16, style: .continuous))
                                        .overlay(RoundedRectangle(cornerRadius: 16, style: .continuous)
                                            .strokeBorder(emoji == e ? Palette.category(colorKey).border : .clear, lineWidth: 2))
                                }
                                .buttonStyle(.pressable)
                            }
                        }
                    }
                }

                field("what for?") {
                    TextField("Goa trip", text: $name)
                        .nunito(16, .bold).foregroundStyle(Palette.ink)
                        .padding(14)
                        .background(Palette.surface, in: RoundedRectangle(cornerRadius: 16, style: .continuous))
                }

                field("goal amount") {
                    HStack(spacing: 4) {
                        Text(Money.symbol()).nunito(18, .black).foregroundStyle(Palette.inkSoft)
                        TextField("25000", text: $goalText)
                            .nunito(18, .heavy).foregroundStyle(Palette.ink)
                            .keyboardType(.numberPad)
                    }
                    .padding(14)
                    .background(Palette.surface, in: RoundedRectangle(cornerRadius: 16, style: .continuous))
                }

                field("colour") {
                    HStack(spacing: 8) {
                        ForEach(colors, id: \.self) { key in
                            let cc = Palette.category(key)
                            Button {
                                Haptics.selection(); colorKey = key
                            } label: {
                                Circle().fill(cc.border)
                                    .frame(width: 34, height: 34)
                                    .overlay(Circle().strokeBorder(Palette.ink.opacity(colorKey == key ? 0.35 : 0), lineWidth: 2).padding(-3))
                            }
                            .buttonStyle(.pressable)
                        }
                    }
                }

                field("target month") {
                    VStack(alignment: .leading, spacing: 10) {
                        Toggle("set a target", isOn: $hasTarget)
                            .nunito(14, .bold).foregroundStyle(Palette.ink)
                            .tint(Palette.mint)
                        if hasTarget {
                            DatePicker("", selection: $target, in: Date()..., displayedComponents: .date)
                                .datePickerStyle(.compact)
                                .labelsHidden()
                        }
                    }
                }

                GradientCTA(title: jar == nil ? "make this jar" : "save changes", mint: true, pulse: false) {
                    save()
                }
                .disabled(!canSave)
                .opacity(canSave ? 1 : 0.5)
                .padding(.top, 4)
            }
            .padding(24)
        }
        .background(Palette.bg)
        .presentationDetents([.large])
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
        let targetDate = hasTarget ? target : nil
        if let jar {
            jar.name = name
            jar.emoji = emoji
            jar.goal = goal
            jar.colorKey = colorKey
            jar.targetDate = targetDate
            jar.updatedAt = .now
        } else {
            context.insert(Jar(name: name, emoji: emoji, colorKey: colorKey, goal: goal, targetDate: targetDate))
        }
        try? context.save()
        dismiss()
    }
}
