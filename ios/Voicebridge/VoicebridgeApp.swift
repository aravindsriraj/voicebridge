import FirebaseAppCheck
import FirebaseCore
import SwiftUI

@main
struct VoicebridgeApp: App {
    @StateObject private var model = AppModel()
    @AppStorage("onboarded") private var onboarded = false
    private let autoEval = ProcessInfo.processInfo.arguments.contains("--auto-eval")

    init() {
        // Debug provider: the token prints in the Xcode console; register it in App Check.
        // ponytail: debug provider only (no paid Apple account for App Attest); add App Attest for a store release.
        AppCheck.setAppCheckProviderFactory(AppCheckDebugProviderFactory())
        FirebaseApp.configure()
    }

    var body: some Scene {
        WindowGroup {
            Group {
                if autoEval {
                    NavigationStack { EvalView(config: model.configStore.config) }
                } else if onboarded {
                    ContentView(model: model)
                } else {
                    OnboardingView(speaker: model.speaker)
                }
            }
            .task {
                await model.configStore.refresh()
                // Signed in on this iPhone: pull a newer profile/phrases edited on the web.
                if model.sync.email != nil { await model.sync.reconcile(model.store) }
            }
        }
    }
}
