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

    var icon: String {
        switch self {
        case .home: "house.fill"
        case .jars: "archivebox.fill"
        case .insights: "chart.bar.fill"
        case .profile: "person.fill"
        }
    }

    var label: String {
        switch self {
        case .home: "home"
        case .jars: "jars"
        case .insights: "insights"
        case .profile: "you"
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
            .overlay(alignment: .top) {
                // fade content out under the status bar (no nav chrome in this design)
                LinearGradient(colors: [Palette.bg, Palette.bg.opacity(0)], startPoint: .top, endPoint: .bottom)
                    .frame(height: 54)
                    .ignoresSafeArea(edges: .top)
                    .allowsHitTesting(false)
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

/// Floating capsule tab bar (SF Symbols per user request — design's emoji tabs
/// overlapped scrolling content and read as content themselves).
struct FlowoTabBar: View {
    @Binding var tab: FlowoTab
    let onAdd: () -> Void

    var body: some View {
        HStack(spacing: 0) {
            tabButton(.home)
            tabButton(.jars)

            Button(action: onAdd) {
                Image(systemName: "plus")
                    .font(.system(size: 22, weight: .bold))
                    .foregroundStyle(Palette.inkInverse)
                    .frame(width: 56, height: 56)
                    .background(Palette.lavenderButtonGradient, in: Circle())
                    .shadow(color: Color(light: 0xA78BFA, dark: 0x9D8CE0).opacity(0.45), radius: 12, y: 6)
            }
            .buttonStyle(.pressable)
            .offset(y: -18)
            .padding(.horizontal, 6)
            .accessibilityLabel("Add spend")

            tabButton(.insights)
            tabButton(.profile)
        }
        .padding(.horizontal, 14)
        .padding(.vertical, 8)
        .background(Palette.surface, in: Capsule())
        .shadow(color: Color(light: 0x3D3A34, dark: 0x000000).opacity(0.14), radius: 18, y: 8)
        .padding(.horizontal, 24)
        .padding(.bottom, 6)
        .background(
            // canvas fade so scrolling rows dim out behind the floating bar
            LinearGradient(stops: [
                .init(color: Palette.bg.opacity(0), location: 0),
                .init(color: Palette.bg.opacity(0.9), location: 0.5),
                .init(color: Palette.bg, location: 1),
            ], startPoint: .top, endPoint: .bottom)
            .padding(.top, -34)
            .ignoresSafeArea(edges: .bottom)
        )
    }

    private func tabButton(_ target: FlowoTab) -> some View {
        let active = tab == target
        return Button {
            guard !active else { return }
            Haptics.selection()
            withAnimation(.springFast) { tab = target }
        } label: {
            VStack(spacing: 3) {
                Image(systemName: target.icon)
                    .font(.system(size: 19, weight: .semibold))
                Text(target.label).nunito(9.5, .heavy)
            }
            .foregroundStyle(active ? Palette.lavender : Palette.inkFaint.opacity(0.7))
            .frame(maxWidth: .infinity)
            .frame(height: 48)
            .contentShape(Rectangle())
        }
        .buttonStyle(.pressable)
    }
}
