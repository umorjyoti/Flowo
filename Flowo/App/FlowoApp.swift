import SwiftUI
import SwiftData

@main
struct FlowoApp: App {
    let container = FlowoStore.container()
    @State private var settings = AppSettings.shared

    var body: some Scene {
        WindowGroup {
            Group {
                if settings.onboarded {
                    RootView()
                } else {
                    OnboardingView()
                }
            }
            .environment(settings)
            .modifier(ToastOverlay())
            .preferredColorScheme(colorScheme)
            .onAppear {
                SpendCategory.seedDefaults(in: container.mainContext)
            }
        }
        .modelContainer(container)
    }

    private var colorScheme: ColorScheme? {
        switch settings.themeOverride {
        case "light": .light
        case "dark": .dark
        default: nil
        }
    }
}
