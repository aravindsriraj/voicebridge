import FirebaseAppCheck
import FirebaseCore
import SwiftUI

@main
struct VoicebridgeApp: App {
    init() {
        // Debug provider: the token prints in the Xcode console; register it in App Check.
        // ponytail: debug provider only (no paid Apple account for App Attest); add App Attest for a store release.
        AppCheck.setAppCheckProviderFactory(AppCheckDebugProviderFactory())
        FirebaseApp.configure()
    }

    @StateObject private var configStore = ConfigStore()

    var body: some Scene {
        WindowGroup {
            // Temporary root until Task 5: the evaluation screen.
            NavigationStack { EvalView(config: configStore.config) }
                .task { await configStore.refresh() }
        }
    }
}
