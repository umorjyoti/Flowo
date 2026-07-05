import SwiftUI
import UIKit

// MARK: - Palette (light/dark per design handoff F8: token swap only)

private extension UIColor {
    convenience init(rgb: UInt32) {
        self.init(
            red: CGFloat((rgb >> 16) & 0xFF) / 255,
            green: CGFloat((rgb >> 8) & 0xFF) / 255,
            blue: CGFloat(rgb & 0xFF) / 255,
            alpha: 1
        )
    }
}

extension Color {
    init(light: UInt32, dark: UInt32) {
        self.init(uiColor: UIColor { trait in
            UIColor(rgb: trait.userInterfaceStyle == .dark ? dark : light)
        })
    }
}

enum Palette {
    // Canvas & text
    static let bg = Color(light: 0xFAF8F2, dark: 0x17141F)
    static let surface = Color(light: 0xFFFFFF, dark: 0x221D2E)
    static let ink = Color(light: 0x3D3A34, dark: 0xF2EEFC)
    static let inkSoft = Color(light: 0xA8A29A, dark: 0x7D768F)
    static let inkFaint = Color(light: 0xB0AAA0, dark: 0x7D768F)
    static let inkInverse = Color(light: 0xFFFFFF, dark: 0x17141F)

    // Neutral chip (sand)
    static let chip = Color(light: 0xF0ECDC, dark: 0x221D2E)
    static let chipText = Color(light: 0x7D7458, dark: 0xC8C2B3)

    // Lavender (primary accent)
    static let lavender = Color(light: 0x9D8CE0, dark: 0x9D8CE0)
    static let lavenderLight = Color(light: 0xB3A2E8, dark: 0xC9B8F0)
    static let lavenderTint = Color(light: 0xE9E3F8, dark: 0x2A2438)
    static let lavenderText = Color(light: 0x544A78, dark: 0xC0B4E0)
    static let lavenderSoft = Color(light: 0x8177A3, dark: 0x8177A3)

    // Mint (positive / savings)
    static let mint = Color(light: 0x5FAE7D, dark: 0x8FD4AC)
    static let mintLight = Color(light: 0x8FD4AC, dark: 0x8FD4AC)
    static let mintTint = Color(light: 0xDFF0E4, dark: 0x1E2A24)
    static let mintText = Color(light: 0x3D5C48, dark: 0xC8E8D4)
    static let mintSoft = Color(light: 0x6D8A79, dark: 0x7FA48C)

    // Peach (loans / spend)
    static let peach = Color(light: 0xE88F5E, dark: 0xF7C9AB)
    static let peachTint = Color(light: 0xFDEADF, dark: 0x2B2019)
    static let peachText = Color(light: 0x7A4F33, dark: 0xF5D9C4)
    static let peachSoft = Color(light: 0xA0765A, dark: 0xBD9A80)

    // Pink (treats)
    static let pinkTint = Color(light: 0xFDEFF4, dark: 0x2E2333)
    static let pinkBorder = Color(light: 0xE8A8BE, dark: 0xE8A8BE)
    static let pinkText = Color(light: 0x8A6B76, dark: 0xF0C8D4)

    // Blue (transit)
    static let blueTint = Color(light: 0xE9F3FB, dark: 0x1F2733)
    static let blueText = Color(light: 0x5A7186, dark: 0xA8C0D5)
    static let blueBar = Color(light: 0xA8C8E8, dark: 0xA8C8E8)

    // Gold (food bar) & confetti extras
    static let gold = Color(light: 0xE8CF7A, dark: 0xE8CF7A)

    static let cardShadow = Color(light: 0x3D3A34, dark: 0x000000).opacity(0.05)

    // Balance hero gradient (design: light c9b8f0→b3a2e8→9d8ce0, dark 4a3d6e→5a4a85→6a58a0)
    static var heroGradient: LinearGradient {
        LinearGradient(
            stops: [
                .init(color: Color(light: 0xC9B8F0, dark: 0x4A3D6E), location: 0),
                .init(color: Color(light: 0xB3A2E8, dark: 0x5A4A85), location: 0.55),
                .init(color: Color(light: 0x9D8CE0, dark: 0x6A58A0), location: 1),
            ],
            startPoint: .topLeading, endPoint: .bottomTrailing
        )
    }

    static var lavenderButtonGradient: LinearGradient {
        LinearGradient(
            colors: [Color(light: 0xB3A2E8, dark: 0xC9B8F0), Color(light: 0x9D8CE0, dark: 0x9D8CE0)],
            startPoint: .topLeading, endPoint: .bottomTrailing
        )
    }

    static var mintButtonGradient: LinearGradient {
        LinearGradient(
            colors: [Color(light: 0x8FD4AC, dark: 0x8FD4AC), Color(light: 0x5FAE7D, dark: 0x5FAE7D)],
            startPoint: .topLeading, endPoint: .bottomTrailing
        )
    }

    /// Category color sets keyed by `SpendCategory.colorKey`.
    struct CategoryColors {
        let tint: Color
        let text: Color
        let bar: Color
        let border: Color
    }

    static func category(_ key: String) -> CategoryColors {
        switch key {
        case "pink": CategoryColors(tint: pinkTint, text: pinkText, bar: pinkBorder, border: pinkBorder)
        case "sand": CategoryColors(tint: chip, text: chipText, bar: gold, border: gold)
        case "blue": CategoryColors(tint: blueTint, text: blueText, bar: blueBar, border: blueBar)
        case "mint": CategoryColors(tint: mintTint, text: mintText, bar: mintLight, border: mint)
        case "peach": CategoryColors(tint: peachTint, text: peachText, bar: peach, border: peach)
        default: CategoryColors(tint: lavenderTint, text: lavenderText, bar: lavender, border: lavender)
        }
    }
}

// MARK: - Typography (Nunito variable font; falls back to SF Rounded)

enum Fonts {
    static func nunito(_ size: CGFloat, _ weight: Font.Weight = .regular) -> Font {
        let name: String
        switch weight {
        case .black: name = "Nunito-Black"
        case .heavy: name = "Nunito-ExtraBold"
        case .bold: name = "Nunito-Bold"
        case .semibold: name = "Nunito-SemiBold"
        case .medium: name = "Nunito-Medium"
        default: name = "Nunito-Regular"
        }
        if UIFont(name: name, size: size) != nil {
            return .custom(name, size: size)
        }
        return .system(size: size, weight: weight, design: .rounded)
    }
}

extension View {
    /// Design type shorthand: `.nunito(15, .bold)`
    func nunito(_ size: CGFloat, _ weight: Font.Weight = .regular) -> some View {
        font(Fonts.nunito(size, weight))
    }
}

// MARK: - Motion (handoff: 500–600ms springs damping .7, 100ms stagger, numbers 600ms)

extension Animation {
    /// Standard entrance/transition spring per handoff.
    static let springy = Animation.spring(response: 0.55, dampingFraction: 0.7)
    /// Snappier spring for interactive feedback (sheets, chips).
    static let springFast = Animation.spring(response: 0.35, dampingFraction: 0.75)
    /// Pop-in with overshoot (toast, payoff cards).
    static let popSpring = Animation.spring(response: 0.4, dampingFraction: 0.6)
}

private var reduceMotion: Bool { UIAccessibility.isReduceMotionEnabled }

/// Entrance: fade + rise 14pt, 600ms ease-out, staggered by `delay`.
private struct RiseIn: ViewModifier {
    let delay: Double
    @State private var shown = false
    func body(content: Content) -> some View {
        content
            .opacity(shown ? 1 : 0)
            .offset(y: shown || reduceMotion ? 0 : 14)
            .onAppear {
                withAnimation(.easeOut(duration: 0.6).delay(delay)) { shown = true }
            }
    }
}

/// Entrance: scale from 0.4 with overshoot (design popIn).
private struct PopIn: ViewModifier {
    let delay: Double
    @State private var shown = false
    func body(content: Content) -> some View {
        content
            .opacity(shown ? 1 : 0)
            .scaleEffect(shown || reduceMotion ? 1 : 0.4)
            .onAppear {
                withAnimation(.popSpring.delay(delay)) { shown = true }
            }
    }
}

/// Ambient bobble: gentle ±5pt float, 3s loop (emoji accents).
private struct Bobble: ViewModifier {
    var period: Double = 3
    var delay: Double = 0
    @State private var up = false
    func body(content: Content) -> some View {
        content
            .offset(y: up ? -5 : 0)
            .onAppear {
                guard !reduceMotion else { return }
                withAnimation(.easeInOut(duration: period / 2).repeatForever(autoreverses: true).delay(delay)) {
                    up = true
                }
            }
    }
}

/// Ambient pulse for primary CTAs (design: 2.6s scale 1→1.06).
private struct Pulse: ViewModifier {
    var period: Double = 2.6
    @State private var big = false
    func body(content: Content) -> some View {
        content
            .scaleEffect(big ? 1.04 : 1)
            .onAppear {
                guard !reduceMotion else { return }
                withAnimation(.easeInOut(duration: period / 2).repeatForever(autoreverses: true)) {
                    big = true
                }
            }
    }
}

/// Background blob drift (design floaty 9–11s).
private struct Floaty: ViewModifier {
    var period: Double = 9
    var dx: CGFloat = 14
    var dy: CGFloat = -18
    @State private var moved = false
    func body(content: Content) -> some View {
        content
            .offset(x: moved ? dx : 0, y: moved ? dy : 0)
            .scaleEffect(moved ? 1.06 : 1)
            .onAppear {
                guard !reduceMotion else { return }
                withAnimation(.easeInOut(duration: period / 2).repeatForever(autoreverses: true)) {
                    moved = true
                }
            }
    }
}

extension View {
    func riseIn(_ delay: Double = 0) -> some View { modifier(RiseIn(delay: delay)) }
    func popIn(_ delay: Double = 0) -> some View { modifier(PopIn(delay: delay)) }
    func bobble(period: Double = 3, delay: Double = 0) -> some View { modifier(Bobble(period: period, delay: delay)) }
    func pulseGlow(period: Double = 2.6) -> some View { modifier(Pulse(period: period)) }
    func floaty(period: Double = 9, dx: CGFloat = 14, dy: CGFloat = -18) -> some View {
        modifier(Floaty(period: period, dx: dx, dy: dy))
    }
}

/// Every tappable scales to 0.97 on press (taste rule: buttons must feel physical).
struct PressableStyle: ButtonStyle {
    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .scaleEffect(configuration.isPressed ? 0.97 : 1)
            .animation(.easeOut(duration: 0.16), value: configuration.isPressed)
    }
}

extension ButtonStyle where Self == PressableStyle {
    static var pressable: PressableStyle { PressableStyle() }
}

// MARK: - Haptics (handoff: soft pop on save, medium on milestone, heavy burst on celebration)

enum Haptics {
    static func soft() { UIImpactFeedbackGenerator(style: .soft).impactOccurred() }
    static func medium() { UIImpactFeedbackGenerator(style: .medium).impactOccurred() }
    static func heavy() {
        UIImpactFeedbackGenerator(style: .heavy).impactOccurred()
        DispatchQueue.main.asyncAfter(deadline: .now() + 0.15) {
            UINotificationFeedbackGenerator().notificationOccurred(.success)
        }
    }
    static func selection() { UISelectionFeedbackGenerator().selectionChanged() }
}
