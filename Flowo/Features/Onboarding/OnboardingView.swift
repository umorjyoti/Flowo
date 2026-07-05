import SwiftUI
import SwiftData

// TODO(flow-agent): replace stub with the full F1 implementation.
struct OnboardingView: View {
    @Environment(AppSettings.self) private var settings

    var body: some View {
        VStack(spacing: 12) {
            Text("Flowo").nunito(30, .black).foregroundStyle(Palette.ink)
            GradientCTA(title: "take me home ☁️") {
                settings.onboarded = true
            }
            .padding(.horizontal, 26)
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .background(Palette.bg)
    }
}
