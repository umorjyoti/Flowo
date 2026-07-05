import SwiftUI
import SwiftData

// TODO(flow-agent): replace stub with the full F3 implementation.
struct AddSpendSheet: View {
    @Environment(\.dismiss) private var dismiss

    var body: some View {
        VStack(spacing: 12) {
            Text("new spend").nunito(16, .heavy).foregroundStyle(Palette.ink)
            Text("coming soon ☁️").nunito(14, .semibold).foregroundStyle(Palette.inkSoft)
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .background(Palette.bg)
    }
}
