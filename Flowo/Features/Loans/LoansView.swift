import SwiftUI
import SwiftData

// TODO(flow-agent): replace stub with the full F5 implementation.
struct LoansView: View {
    var body: some View {
        VStack(spacing: 12) {
            Text("loans 💪").nunito(26, .black).foregroundStyle(Palette.ink)
            Text("coming soon ☁️").nunito(14, .semibold).foregroundStyle(Palette.inkSoft)
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .background(Palette.bg)
    }
}
