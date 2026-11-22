import FirebaseAppCheck
import FirebaseCore
import SwiftUI

@main
struct VoicebridgeApp: App {
    @StateObject private var configStore: ConfigStore
    @StateObject private var model: AppModel
    @AppStorage("onboarded") private var onboarded = false
    private let autoEval = ProcessInfo.processInfo.arguments.contains("--auto-eval")

    init() {
        // Debug provider: the token prints in the Xcode console; register it in App Check.
        // ponytail: debug provider only (no paid Apple account for App Attest); add App Attest for a store release.
        AppCheck.setAppCheckProviderFactory(AppCheckDebugProviderFactory())
        FirebaseApp.configure()
        let config = ConfigStore()
        _configStore = StateObject(wrappedValue: config)
        _model = StateObject(wrappedValue: AppModel(store: LocalStore(), configStore: config))
    }

    var body: some Scene {
        WindowGroup {
            Group {
                if autoEval {
                    NavigationStack { EvalView(config: configStore.config) }
                } else if onboarded {
                    ContentView(model: model)
                } else {
                    OnboardingView(speaker: model.speaker)
                }
            }
            .task { await configStore.refresh() }
        }
    }
}
