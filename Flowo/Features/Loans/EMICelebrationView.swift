import SwiftUI

/// Data captured at pay-time so the celebration is stable while the model keeps updating.
struct EMICelebration: Identifiable {
    let id = UUID()
    let userName: String
    let loanName: String
    let emiNumber: Int
    let emisLeft: Int
    let paidCount: Int
    let totalEMIs: Int
    let oldDate: Date
    let newDate: Date
    let isFinal: Bool

    var headline: String {
        let name = userName.trimmingCharacters(in: .whitespaces)
        if isFinal { return name.isEmpty ? "debt-free!!" : "debt-free, \(name)!! 🏁" }
        return name.isEmpty ? "EMI #\(emiNumber) done!" : "EMI #\(emiNumber) done, \(name)!"
    }
    /// Shared text — amounts must never appear (handoff rule).
    var shareText: String {
        "\(paidCount)/\(totalEMIs) EMIs done on my \(loanName) — no amounts, just momentum. (Flowo)"
    }
    var dateMoved: Bool { !Calendar.current.isDate(oldDate, inSameDayAs: newDate) }
}

struct EMICelebrationView: View {
    let data: EMICelebration
    let onClose: () -> Void

    var body: some View {
        ZStack {
            LinearGradient(colors: [Palette.lavenderTint, Palette.mintTint],
                           startPoint: .topTrailing, endPoint: .bottomLeading)
                .ignoresSafeArea()

            // tap anywhere to close
            Color.clear.contentShape(Rectangle())
                .onTapGesture { onClose() }

            ConfettiView(intensity: data.isFinal ? 12 : 6).ignoresSafeArea().allowsHitTesting(false)

            VStack(spacing: 0) {
                Spacer()
                Image(systemName: data.isFinal ? "flag.checkered.circle.fill" : "party.popper.fill")
                    .font(.system(size: 72, weight: .semibold))
                    .foregroundStyle(Palette.lavender)
                    .popIn(0.2)

                Text(data.headline)
                    .nunito(32, .black).foregroundStyle(Palette.ink)
                    .multilineTextAlignment(.center)
                    .padding(.top, 18)
                    .riseIn(0.4)

                subtitle
                    .multilineTextAlignment(.center)
                    .padding(.top, 12)
                    .riseIn(0.55)

                dateCard
                    .padding(.top, 26)
                    .popIn(0.7)

                Text("\(data.paidCount) EMIs, zero missed. that's rare. 🌟")
                    .nunito(13, .bold).foregroundStyle(Palette.inkSoft)
                    .padding(.top, 22)
                    .riseIn(0.85)

                Spacer()

                ShareLink(item: data.shareText) {
                    Text("share the win ↗ · or tap anywhere to close")
                        .nunito(15, .black).foregroundStyle(.white)
                        .frame(maxWidth: .infinity).frame(height: 56)
                        .background(Color(light: 0x3D3A34, dark: 0x2E2840), in: Capsule())
                }
                .buttonStyle(.pressable)
                .padding(.horizontal, 26).padding(.bottom, 40)
                .riseIn(1.0)
            }
            .padding(.horizontal, 34)
        }
        .task {
            try? await Task.sleep(for: .seconds(3))
            onClose()
        }
    }

    private var subtitle: some View {
        Group {
            if data.emisLeft == 0 {
                Text("that was the LAST one").nunito(15, .bold).foregroundStyle(Palette.inkSoft)
            } else {
                Text("only ").font(Fonts.nunito(15, .bold)).foregroundStyle(Palette.inkSoft)
                + Text("\(data.emisLeft) EMI\(data.emisLeft == 1 ? "" : "s")").font(Fonts.nunito(15, .bold)).foregroundStyle(Palette.lavender)
                + Text(" left on your \(data.loanName)").font(Fonts.nunito(15, .bold)).foregroundStyle(Palette.inkSoft)
            }
        }
    }

    private var dateCard: some View {
        VStack(spacing: 6) {
            Text("DEBT-FREE DAY MOVED")
                .nunito(12, .heavy).foregroundStyle(Palette.inkSoft)
                .tracking(0.4)
            if data.dateMoved {
                HStack(spacing: 10) {
                    Text(LoanDate.short(data.oldDate))
                        .nunito(16, .heavy).foregroundStyle(Palette.inkFaint)
                        .strikethrough()
                    Text("→").font(.system(size: 18))
                    Text(LoanDate.short(data.newDate))
                        .nunito(22, .black).foregroundStyle(Palette.mint)
                }
            } else {
                Text("still \(LoanDate.short(data.newDate)) — right on plan")
                    .nunito(16, .heavy).foregroundStyle(Palette.mint)
            }
        }
        .padding(.horizontal, 22).padding(.vertical, 16)
        .background(.ultraThinMaterial, in: RoundedRectangle(cornerRadius: 24, style: .continuous))
    }
}
