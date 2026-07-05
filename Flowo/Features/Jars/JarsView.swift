import SwiftUI
import SwiftData

// MARK: - F4 · Jars overview (tab 2)

struct JarsView: View {
    @Environment(\.modelContext) private var context
    @Environment(AppSettings.self) private var settings
    @Query(filter: #Predicate<Jar> { $0.deletedAt == nil }, sort: \Jar.createdAt)
    private var jars: [Jar]

    @State private var showEditor = false

    private var totalSaved: Double { jars.reduce(0) { $0 + $1.saved } }
    private var topJarID: UUID? { jars.max { $0.progress < $1.progress }?.id }

    var body: some View {
        ScrollView(showsIndicators: false) {
            if jars.isEmpty {
                emptyState
            } else {
                VStack(alignment: .leading, spacing: 0) {
                    header.riseIn(0)
                    grid.riseIn(0.1)
                    if !settings.roundUpEnabled, let first = jars.first {
                        roundUpCard(firstJar: first).riseIn(0.25)
                    }
                }
                .padding(.bottom, 110)
            }
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .background(Palette.bg)
        .sheet(isPresented: $showEditor) {
            JarEditorSheet(jar: nil)
        }
    }

    // MARK: header

    private var header: some View {
        VStack(alignment: .leading, spacing: 2) {
            Text("your jars").nunito(26, .black).foregroundStyle(Palette.ink)
            Text("\(Money.format(totalSaved)) tucked away across \(jars.count) \(jars.count == 1 ? "jar" : "jars")")
                .nunito(13.5, .semibold)
                .foregroundStyle(Palette.inkSoft)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding(.horizontal, 24)
        .padding(.top, 10)
    }

    // MARK: grid

    private var grid: some View {
        LazyVGrid(columns: [GridItem(.flexible(), spacing: 14), GridItem(.flexible(), spacing: 14)], spacing: 14) {
            ForEach(jars) { jar in
                NavigationLink {
                    JarDetailView(jar: jar)
                } label: {
                    JarCard(jar: jar, selected: jar.id == topJarID)
                }
                .buttonStyle(.pressable)
            }
            newJarCard
        }
        .padding(.horizontal, 22)
        .padding(.top, 20)
    }

    private var newJarCard: some View {
        Button {
            Haptics.soft()
            showEditor = true
        } label: {
            VStack(spacing: 8) {
                Text("+")
                    .nunito(22, .heavy)
                    .foregroundStyle(Palette.inkSoft)
                    .frame(width: 44, height: 44)
                    .background(Palette.chip, in: Circle())
                Text("new jar").nunito(13, .heavy).foregroundStyle(Palette.inkSoft)
            }
            .frame(maxWidth: .infinity, minHeight: 150)
            .background(
                RoundedRectangle(cornerRadius: 26, style: .continuous)
                    .strokeBorder(style: StrokeStyle(lineWidth: 2, dash: [7]))
                    .foregroundStyle(Palette.inkFaint.opacity(0.6))
            )
        }
        .buttonStyle(.pressable)
    }

    // MARK: round-up prompt

    private func roundUpCard(firstJar: Jar) -> some View {
        SoftCard(radius: 24, padding: 16) {
            HStack(spacing: 14) {
                Image(systemName: "lightbulb.fill")
                    .font(.system(size: 20, weight: .semibold))
                    .foregroundStyle(Palette.gold)
                    .wiggle()
                (Text("round up every spend to the nearest \(Money.symbol())\(Int(settings.roundUpUnit)) → change drops into ")
                    + Text(firstJar.name).foregroundColor(Palette.mintText).bold()
                    + Text("?"))
                    .nunito(12.5, .bold)
                    .foregroundStyle(Palette.chipText)
                    .lineSpacing(2)
                    .fixedSize(horizontal: false, vertical: true)
                Button {
                    Haptics.soft()
                    settings.roundUpEnabled = true
                    settings.roundUpJarID = firstJar.id.uuidString
                } label: {
                    Text("turn on")
                        .nunito(12, .heavy)
                        .foregroundStyle(Palette.mintText)
                        .padding(.horizontal, 14).padding(.vertical, 8)
                        .background(Palette.mintTint, in: RoundedRectangle(cornerRadius: 16, style: .continuous))
                        .fixedSize()
                }
                .buttonStyle(.pressable)
            }
        }
        .padding(.horizontal, 22)
        .padding(.top, 18)
    }

    // MARK: empty state

    private var emptyState: some View {
        VStack(spacing: 18) {
            Image(systemName: "archivebox.fill")
                .font(.system(size: 44, weight: .semibold))
                .foregroundStyle(Palette.mint)
                .bobble()
            Text("nothing brewing yet — what are you saving for?")
                .nunito(16, .bold)
                .foregroundStyle(Palette.ink)
                .multilineTextAlignment(.center)
            GradientCTA(title: "make your first jar", mint: true) {
                Haptics.soft()
                showEditor = true
            }
            .padding(.horizontal, 40)
        }
        .padding(.horizontal, 24)
        .frame(maxWidth: .infinity, minHeight: 560)
        .riseIn(0.1)
    }
}

// MARK: - Jar card

private struct JarCard: View {
    let jar: Jar
    let selected: Bool

    private var c: Palette.CategoryColors { Palette.category(jar.colorKey) }

    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            Text(jar.emoji).font(.system(size: 26)).bobble()
            Text(jar.name).nunito(15, .heavy).foregroundStyle(c.text)
                .padding(.top, 8)
                .lineLimit(1)
            Text("\(Money.format(jar.saved)) / \(Money.format(jar.goal))")
                .nunito(12, .bold).foregroundStyle(c.text.opacity(0.75))
                .padding(.top, 1)
            Text("\(Int(jar.progress * 100))%")
                .nunito(22, .black).foregroundStyle(c.border)
                .padding(.top, 10)
            Text(JarKit.planLine(for: jar))
                .nunito(11, .bold).foregroundStyle(c.text.opacity(0.75))
                .lineLimit(1)
                .padding(.top, 2)
        }
        .padding(.horizontal, 16)
        .padding(.vertical, 18)
        .frame(maxWidth: .infinity, minHeight: 150, alignment: .leading)
        .background(alignment: .bottom) { JarFill(color: c.border, progress: jar.progress) }
        .background(c.tint)
        .clipShape(RoundedRectangle(cornerRadius: 26, style: .continuous))
        .overlay {
            if selected {
                RoundedRectangle(cornerRadius: 26, style: .continuous)
                    .strokeBorder(c.border, lineWidth: 2)
            }
        }
    }
}

/// Bottom-anchored translucent layer that rises to `progress` on first appear.
private struct JarFill: View {
    let color: Color
    let progress: Double
    @State private var shown = false

    var body: some View {
        GeometryReader { geo in
            color.opacity(0.22)
                .frame(height: geo.size.height * (shown ? progress : 0))
                .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .bottom)
        }
        .onAppear {
            withAnimation(.easeOut(duration: 1.0).delay(0.4)) { shown = true }
        }
    }
}

// MARK: - 💡 wiggle (no shared modifier for this)

private struct Wiggle: ViewModifier {
    @State private var on = false
    func body(content: Content) -> some View {
        content
            .rotationEffect(.degrees(on ? 8 : -8), anchor: .bottom)
            .onAppear {
                guard !UIAccessibility.isReduceMotionEnabled else { return }
                withAnimation(.easeInOut(duration: 1.2).repeatForever(autoreverses: true)) { on = true }
            }
    }
}
private extension View {
    func wiggle() -> some View { modifier(Wiggle()) }
}

// MARK: - Plan-line + date formatting (module-internal, namespaced to avoid collisions)

enum JarKit {
    private static func fmt(_ template: String) -> DateFormatter {
        let f = DateFormatter()
        f.dateFormat = template
        return f
    }
    static func monthYear(_ d: Date) -> String { fmt("MMM yyyy").string(from: d).lowercased() }
    static func monthShort(_ d: Date) -> String { fmt("MMM").string(from: d).lowercased() }
    static func dayShort(_ d: Date) -> String { fmt("MMM d").string(from: d).lowercased() }

    /// "₹115/day". Whole-currency per-day rate.
    static func perDayLabel(_ perDay: Double) -> String { "\(Money.format(perDay))/day" }

    private static func perDayImplied(for jar: Jar) -> Double? {
        guard let target = jar.targetDate else { return nil }
        let days = max(Calendar.current.dateComponents([.day], from: jar.createdAt, to: target).day ?? 1, 1)
        return jar.goal / Double(days)
    }

    static func onPace(_ jar: Jar) -> Bool {
        guard let needed = jar.perDayToTarget, let implied = perDayImplied(for: jar) else { return false }
        return needed <= implied
    }

    /// Average monthly contribution rate from history (0 if nothing saved).
    static func monthlyRate(_ jar: Jar) -> Double {
        let days = max(Calendar.current.dateComponents([.day], from: jar.createdAt, to: .now).day ?? 0, 1)
        return jar.saved / Double(days) * 30
    }

    /// The one-line plan shown on each jar card.
    static func planLine(for jar: Jar) -> String {
        if jar.progress < 0.15 { return "just started 🌱" }
        if let target = jar.targetDate, onPace(jar) {
            return "\(monthYear(target)) · on track ✓"
        }
        let rate = monthlyRate(jar)
        if rate > 0 {
            let monthsLeft = max((jar.goal - jar.saved) / rate, 0)
            let done = Calendar.current.date(byAdding: .month, value: Int(monthsLeft.rounded(.up)), to: .now) ?? .now
            return "\(Money.compact(rate))/mo → done by \(monthShort(done))"
        }
        if let target = jar.targetDate, let perDay = jar.perDayToTarget {
            return "\(perDayLabel(perDay)) → \(monthShort(target))"
        }
        return "just started 🌱"
    }
}
