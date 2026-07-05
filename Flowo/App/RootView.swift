import SwiftUI

/// Cross-tab navigation requests (Home's jar/loan cards, widget deep links).
@Observable
final class AppNav {
    static let shared = AppNav()
    var tab: FlowoTab = .home
    var showAddSpend = false
}

enum FlowoTab: CaseIterable {
    case home, jars, insights, profile

    var emoji: String {
        switch self {
        case .home: "🏠"
        case .jars: "🫙"
        case .insights: "📊"
        case .profile: "🙂"
        }
    }
}

struct RootView: View {
    @State private var nav = AppNav.shared

    var body: some View {
        @Bindable var nav = nav
        NavigationStack {
            ZStack(alignment: .bottom) {
                Palette.bg.ignoresSafeArea()

                Group {
                    switch nav.tab {
                    case .home: HomeView()
                    case .jars: JarsView()
                    case .insights: InsightsView()
                    case .profile: ProfileView()
                    }
                }
                .frame(maxWidth: .infinity, maxHeight: .infinity)

                FlowoTabBar(tab: $nav.tab) {
                    Haptics.soft()
                    nav.showAddSpend = true
                }
            }
        }
        .sheet(isPresented: $nav.showAddSpend) {
            AddSpendSheet()
        }
        .onOpenURL { url in
            // widgets deep-link: flowo://add
            if url.host == "add" || url.path.contains("add") {
                nav.showAddSpend = true
            }
        }
    }
}

/// Custom tab bar per design: emoji tabs, inactive at 35% opacity,
/// center + FAB raised 24pt with ambient pulse.
struct FlowoTabBar: View {
    @Binding var tab: FlowoTab
    let onAdd: () -> Void

    var body: some View {
        HStack {
            tabButton(.home)
            Spacer()
            tabButton(.jars)
            Spacer()

            Button(action: onAdd) {
                Text("+")
                    .nunito(26, .heavy)
                    .foregroundStyle(Palette.inkInverse)
                    .frame(width: 58, height: 58)
                    .background(Palette.lavenderButtonGradient, in: Circle())
                    .shadow(color: Color(light: 0xA78BFA, dark: 0x9D8CE0).opacity(0.45), radius: 12, y: 8)
            }
            .buttonStyle(.pressable)
            .pulseGlow()
            .offset(y: -24)
            .accessibilityLabel("Add spend")

            Spacer()
            tabButton(.insights)
            Spacer()
            tabButton(.profile)
        }
        .padding(.horizontal, 28)
        .padding(.top, 10)
        .padding(.bottom, 14)
        .background(
            // cream fade so scrolling rows don't collide with the tabs
            LinearGradient(stops: [
                .init(color: Palette.bg.opacity(0), location: 0),
                .init(color: Palette.bg.opacity(0.95), location: 0.4),
                .init(color: Palette.bg, location: 1),
            ], startPoint: .top, endPoint: .bottom)
            .padding(.top, -28)
            .ignoresSafeArea(edges: .bottom)
        )
    }

    private func tabButton(_ target: FlowoTab) -> some View {
        Button {
            guard tab != target else { return }
            Haptics.selection()
            withAnimation(.springFast) { tab = target }
        } label: {
            Text(target.emoji)
                .font(.system(size: 22))
                .opacity(tab == target ? 1 : 0.35)
                .frame(width: 44, height: 44)
                .contentShape(Rectangle())
        }
        .buttonStyle(.pressable)
    }
}
