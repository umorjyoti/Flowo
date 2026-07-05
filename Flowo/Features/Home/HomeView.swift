import SwiftUI
import SwiftData

// TODO(flow-agent): replace stub with the full F2 implementation.
struct HomeView: View {
    var body: some View {
        VStack(spacing: 12) {
            Text("home").nunito(22, .black).foregroundStyle(Palette.ink)
            Text("coming soon ☁️").nunito(14, .semibold).foregroundStyle(Palette.inkSoft)
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .background(Palette.bg)
    }
}
