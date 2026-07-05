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
            .modifier(ToastOverlay())
            .modifier(AppLockGate())
            .environment(settings) // outermost: AppLockGate reads it too
            .preferredColorScheme(colorScheme)
            .onAppear {
                SpendCategory.seedDefaults(in: container.mainContext)
                Reminders.rescheduleEMIs(context: container.mainContext)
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
