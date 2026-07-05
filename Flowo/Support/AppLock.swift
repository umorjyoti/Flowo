import LocalAuthentication
import SwiftUI

/// Face ID gate: covers the app until authenticated; re-locks on background.
struct AppLockGate: ViewModifier {
    @Environment(AppSettings.self) private var settings
    @Environment(\.scenePhase) private var scenePhase
    @State private var unlocked = false

    func body(content: Content) -> some View {
        ZStack {
            content
            if settings.appLockEnabled && !unlocked {
                lockScreen
            }
        }
        .onChange(of: scenePhase) { _, phase in
            if phase == .background { unlocked = false }
            if phase == .active, settings.appLockEnabled, !unlocked { authenticate() }
        }
        .onAppear {
            if settings.appLockEnabled { authenticate() }
        }
    }

    private var lockScreen: some View {
        ZStack {
            Palette.bg.ignoresSafeArea()
            VStack(spacing: 16) {
                Image(systemName: "lock.fill")
                    .font(.system(size: 40, weight: .semibold))
                    .foregroundStyle(Palette.lavender)
                    .bobble()
                Text("flowo is locked").nunito(20, .black).foregroundStyle(Palette.ink)
                Button {
                    authenticate()
                } label: {
                    PillChip(label: "unlock", systemImage: "faceid", selected: true)
                }
                .buttonStyle(.pressable)
            }
        }
        .transition(.opacity)
    }

    private func authenticate() {
        let ctx = LAContext()
        var error: NSError?
        guard ctx.canEvaluatePolicy(.deviceOwnerAuthentication, error: &error) else {
            unlocked = true // no biometrics/passcode on device — don't brick the app
            return
        }
        ctx.evaluatePolicy(.deviceOwnerAuthentication, localizedReason: "Unlock Flowo") { ok, _ in
            DispatchQueue.main.async {
                withAnimation(.easeOut(duration: 0.25)) { unlocked = ok }
            }
        }
    }
}
