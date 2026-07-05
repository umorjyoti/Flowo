import LocalAuthentication
import SwiftUI

/// Shared Face ID / passcode auth. Used by the app-lock gate and the balance reveal.
enum Biometrics {
    /// Runs biometric auth. If the device has no biometrics/passcode, succeeds
    /// (so features never brick on such devices/simulators).
    static func authenticate(reason: String, completion: @escaping (Bool) -> Void) {
        let ctx = LAContext()
        var error: NSError?
        guard ctx.canEvaluatePolicy(.deviceOwnerAuthentication, error: &error) else {
            completion(true)
            return
        }
        ctx.evaluatePolicy(.deviceOwnerAuthentication, localizedReason: reason) { ok, _ in
            DispatchQueue.main.async { completion(ok) }
        }
    }
}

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
        Biometrics.authenticate(reason: "Unlock Flowo") { ok in
            withAnimation(.easeOut(duration: 0.25)) { unlocked = ok }
        }
    }
}
