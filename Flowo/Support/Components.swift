import SwiftUI
import UIKit

// MARK: - Cards & chips

/// White rounded card with the design's soft shadow (0 1 4 @5%).
struct SoftCard<Content: View>: View {
    var radius: CGFloat = 22
    var padding: CGFloat = 16
    @ViewBuilder var content: Content

    var body: some View {
        content
            .padding(padding)
            .background(Palette.surface, in: RoundedRectangle(cornerRadius: radius, style: .continuous))
            .shadow(color: Palette.cardShadow, radius: 2, y: 1)
    }
}

/// Emoji in a rounded tinted square (transaction rows, 40×40 radius 14).
struct EmojiIcon: View {
    let emoji: String
    var tint: Color
    var size: CGFloat = 40

    var body: some View {
        Text(emoji)
            .font(.system(size: size * 0.45))
            .frame(width: size, height: size)
            .background(tint, in: RoundedRectangle(cornerRadius: size * 0.35, style: .continuous))
    }
}

/// Pill chip (categories, currencies, jar presets).
struct PillChip: View {
    let label: String
    var emoji: String? = nil
    var systemImage: String? = nil
    var selected = false
    var tint: Color = Palette.chip
    var selectedTint: Color = Palette.lavenderTint
    var textColor: Color = Palette.chipText
    var selectedTextColor: Color = Palette.lavenderText
    var borderColor: Color = .clear

    var body: some View {
        HStack(spacing: 6) {
            if let systemImage {
                Image(systemName: systemImage).font(.system(size: 13, weight: .bold))
            } else if let emoji {
                Text(emoji).font(.system(size: 16))
            }
            Text(label).nunito(13, .heavy).lineLimit(1).fixedSize()
        }
        .foregroundStyle(selected ? selectedTextColor : textColor)
        .padding(.horizontal, 16)
        .padding(.vertical, 10)
        .background(selected ? selectedTint : tint, in: Capsule())
        .overlay(Capsule().strokeBorder(selected ? borderColor : .clear, lineWidth: 2))
        .opacity(selected ? 1 : 0.65)
        .animation(.springFast, value: selected)
    }
}

// MARK: - Progress

/// Progress bar that fills on first appearance only (handoff rule).
struct AnimatedBar: View {
    let progress: Double
    var color: Color = Palette.mint
    var track: Color = Palette.ink.opacity(0.12)
    var height: CGFloat = 8
    var delay: Double = 0.4
    var gradient: Bool = false

    @State private var shown = false

    var body: some View {
        GeometryReader { geo in
            ZStack(alignment: .leading) {
                Capsule().fill(track)
                Capsule()
                    .fill(gradient
                        ? AnyShapeStyle(LinearGradient(colors: [color.opacity(0.65), color], startPoint: .leading, endPoint: .trailing))
                        : AnyShapeStyle(color))
                    .frame(width: geo.size.width * (shown ? progress : 0))
            }
        }
        .frame(height: height)
        .onAppear {
            withAnimation(.easeOut(duration: 1.2).delay(delay)) { shown = true }
        }
    }
}

/// Onboarding step dots (24×6 rounded bars).
struct ProgressBars: View {
    let total: Int
    let filled: Int

    var body: some View {
        HStack(spacing: 6) {
            ForEach(0..<total, id: \.self) { i in
                RoundedRectangle(cornerRadius: 3)
                    .fill(i < filled ? Palette.lavender : Palette.chip)
                    .frame(width: 24, height: 6)
            }
        }
    }
}

// MARK: - Buttons

/// The big gradient pill CTA (58pt, radius 29, glow shadow, optional ambient pulse).
struct GradientCTA: View {
    let title: String
    var mint = false
    var pulse = true
    let action: () -> Void

    var body: some View {
        Button {
            action()
        } label: {
            Text(title)
                .nunito(16, .black)
                .foregroundStyle(Palette.inkInverse)
                .frame(maxWidth: .infinity)
                .frame(height: 58)
                .background(mint ? Palette.mintButtonGradient : Palette.lavenderButtonGradient, in: Capsule())
                .shadow(color: (mint ? Color(light: 0x5FAE7D, dark: 0x5FAE7D) : Color(light: 0xA78BFA, dark: 0x9D8CE0)).opacity(0.4), radius: 12, y: 8)
        }
        .buttonStyle(.pressable)
        .modifier(ConditionalPulse(on: pulse))
    }

    private struct ConditionalPulse: ViewModifier {
        let on: Bool
        func body(content: Content) -> some View {
            if on { content.pulseGlow() } else { content }
        }
    }
}

// MARK: - Amount display

/// Blinking input caret (design: lavender bar, wiggle 1s).
struct BlinkingCursor: View {
    var height: CGFloat = 40
    @State private var visible = true

    var body: some View {
        RoundedRectangle(cornerRadius: 2)
            .fill(Palette.lavenderLight)
            .frame(width: 3, height: height)
            .opacity(visible ? 1 : 0.15)
            .onAppear {
                withAnimation(.easeInOut(duration: 0.5).repeatForever(autoreverses: true)) { visible = false }
            }
    }
}

/// Number that counts up/down over 600ms when it changes (handoff rule).
struct AmountText: View {
    let value: Double
    var prefix = ""
    var font: Font

    var body: some View {
        Text(prefix + Money.format(value))
            .font(font)
            .contentTransition(.numericText(value: value))
            .animation(.easeOut(duration: 0.6), value: value)
    }
}

// MARK: - Keypad (F3 add-spend + jar top-ups)

struct KeypadView: View {
    @Binding var text: String
    var maxDigits = 7

    private let keys = ["1", "2", "3", "4", "5", "6", "7", "8", "9", ".", "0", "⌫"]

    var body: some View {
        LazyVGrid(columns: Array(repeating: GridItem(.flexible(), spacing: 6), count: 3), spacing: 6) {
            ForEach(keys, id: \.self) { key in
                Button {
                    tap(key)
                } label: {
                    Text(key)
                        .nunito(22, .heavy)
                        .foregroundStyle(key == "." || key == "⌫" ? Palette.inkFaint : Palette.ink)
                        .frame(maxWidth: .infinity)
                        .padding(.vertical, 15)
                        .contentShape(Rectangle())
                }
                .buttonStyle(.pressable)
            }
        }
    }

    private func tap(_ key: String) {
        Haptics.selection()
        switch key {
        case "⌫":
            if !text.isEmpty { text.removeLast() }
        case ".":
            if !text.contains("."), !text.isEmpty { text.append(".") }
        default:
            let digits = text.filter(\.isNumber).count
            guard digits < maxDigits else { return }
            if text == "0" { text = key } else { text.append(key) }
        }
    }
}

// MARK: - Background blobs (onboarding / detail heroes)

struct Blob: View {
    var color: Color
    var size: CGFloat
    var period: Double = 9
    var dx: CGFloat = 14
    var dy: CGFloat = -18

    var body: some View {
        Circle()
            .fill(color)
            .frame(width: size, height: size)
            .floaty(period: period, dx: dx, dy: dy)
            .allowsHitTesting(false)
    }
}

// MARK: - Toast (F3: "logged! −₹180 treats · streak safe 🔥", tap to undo, 2s)

@Observable
final class ToastCenter {
    static let shared = ToastCenter()

    struct Toast: Identifiable, Equatable {
        let id = UUID()
        var emoji: String
        var message: String
        var accent: String? // green suffix like "streak safe 🔥"
        var undo: (() -> Void)?

        static func == (l: Toast, r: Toast) -> Bool { l.id == r.id }
    }

    var current: Toast?

    func show(emoji: String, message: String, accent: String? = nil, undo: (() -> Void)? = nil) {
        let toast = Toast(emoji: emoji, message: message, accent: accent, undo: undo)
        withAnimation(.popSpring) { current = toast }
        DispatchQueue.main.asyncAfter(deadline: .now() + 2.4) { [weak self] in
            guard self?.current?.id == toast.id else { return }
            withAnimation(.easeOut(duration: 0.25)) { self?.current = nil }
        }
    }
}

struct ToastView: View {
    let toast: ToastCenter.Toast

    var body: some View {
        HStack(spacing: 10) {
            // "sf:name" renders an SF Symbol; anything else is an emoji (category/jar identity)
            if toast.emoji.hasPrefix("sf:") {
                Image(systemName: String(toast.emoji.dropFirst(3)))
                    .font(.system(size: 15, weight: .bold))
                    .foregroundStyle(.white)
            } else {
                Text(toast.emoji).font(.system(size: 18))
            }
            Text(toast.message)
                .nunito(13.5, .heavy)
                .foregroundStyle(.white)
            if let accent = toast.accent {
                Text(accent)
                    .nunito(12, .heavy)
                    .foregroundStyle(Color(light: 0x8FD4AC, dark: 0x8FD4AC))
            }
        }
        .padding(.horizontal, 18)
        .padding(.vertical, 12)
        .background(Color(light: 0x3D3A34, dark: 0x2E2840), in: Capsule())
        .shadow(color: Color(light: 0x3D3A34, dark: 0x000000).opacity(0.3), radius: 16, y: 12)
        .onTapGesture {
            if let undo = toast.undo {
                undo()
                Haptics.soft()
            }
            withAnimation(.easeOut(duration: 0.2)) { ToastCenter.shared.current = nil }
        }
    }
}

/// Attach once at root: floats the active toast over everything.
struct ToastOverlay: ViewModifier {
    @State private var center = ToastCenter.shared

    func body(content: Content) -> some View {
        content.overlay(alignment: .top) {
            if let toast = center.current {
                ToastView(toast: toast)
                    .padding(.top, 8)
                    .transition(.asymmetric(
                        insertion: .scale(scale: 0.4).combined(with: .opacity),
                        removal: .opacity
                    ))
            }
        }
    }
}

// MARK: - Confetti (EMI celebration + jar completion)

struct ConfettiView: UIViewRepresentable {
    var intensity: Float = 6 // pieces per second per color

    func makeUIView(context: Context) -> UIView {
        let view = UIView()
        view.isUserInteractionEnabled = false
        let emitter = CAEmitterLayer()
        emitter.emitterShape = .line
        emitter.emitterPosition = CGPoint(x: UIScreen.main.bounds.width / 2, y: -20)
        emitter.emitterSize = CGSize(width: UIScreen.main.bounds.width, height: 1)

        let hexes: [UInt32] = [0x9D8CE0, 0xE88F5E, 0x5FAE7D, 0xE8A8BE, 0xE8CF7A, 0x8FD4AC]
        let colors: [UIColor] = hexes.map { hex in
            let r = CGFloat((hex >> 16) & 0xFF) / 255
            let g = CGFloat((hex >> 8) & 0xFF) / 255
            let b = CGFloat(hex & 0xFF) / 255
            return UIColor(red: r, green: g, blue: b, alpha: 1)
        }
        emitter.emitterCells = colors.flatMap { color in
            [confettiCell(color: color, round: false), confettiCell(color: color, round: true)]
        }
        view.layer.addSublayer(emitter)
        // celebration burst, then trail off — matches ~2.5s moment
        DispatchQueue.main.asyncAfter(deadline: .now() + 1.8) {
            emitter.birthRate = 0
        }
        return view
    }

    func updateUIView(_ uiView: UIView, context: Context) {}

    private func confettiCell(color: UIColor, round: Bool) -> CAEmitterCell {
        let cell = CAEmitterCell()
        cell.birthRate = intensity / 2
        cell.lifetime = 5
        cell.velocity = 160
        cell.velocityRange = 60
        cell.emissionLongitude = .pi
        cell.emissionRange = 0.6
        cell.spin = 3
        cell.spinRange = 4
        cell.scaleRange = 0.3
        cell.color = color.cgColor

        let size = round ? CGSize(width: 9, height: 9) : CGSize(width: 10, height: 15)
        let renderer = UIGraphicsImageRenderer(size: size)
        cell.contents = renderer.image { ctx in
            UIColor.white.setFill()
            if round {
                ctx.cgContext.fillEllipse(in: CGRect(origin: .zero, size: size))
            } else {
                UIBezierPath(roundedRect: CGRect(origin: .zero, size: size), cornerRadius: 3).fill()
            }
        }.cgImage
        return cell
    }
}
