import SwiftUI

/// First launch. If on-device AI works, nothing is asked. If not, the user explicitly chooses
/// whether to use the cloud — conversations never go to the cloud without this choice.
struct OnboardingView: View {
    @AppStorage("onboarded") private var onboarded = false
    @AppStorage("cloudSuggestions") private var cloudSuggestions = false
    @AppStorage("cloudVoice") private var cloudVoice = false
    let speaker: Speaker

    private let device = Suggester.onDeviceStatus

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 20) {
                Text("Voicebridge").font(.largeTitle.bold())
                Text("Type a few letters. Voicebridge suggests what you might mean, and speaks the one you choose.")
                    .font(.title3)

                if device.available {
                    Label("Suggestions run privately on this iPhone, even offline.", systemImage: "bolt.fill")
                } else {
                    VStack(alignment: .leading, spacing: 12) {
                        Text("This iPhone can't run the AI privately (\(device.reason)).").font(.headline)
                        Text("Use Google's cloud for suggestions? Your typed text and the recent conversation would be sent to Google to suggest sentences.")
                        Toggle("Use Google's cloud for suggestions", isOn: $cloudSuggestions)
                    }
                    .padding()
                    .background(.thinMaterial, in: RoundedRectangle(cornerRadius: 12))
                }

                VStack(alignment: .leading, spacing: 8) {
                    Toggle("Expressive cloud voice", isOn: $cloudVoice)
                    Text("Warm, urgent or joking tones from Google's voice. Only the sentence you choose is sent. Off: everything is spoken on this iPhone.")
                        .font(.footnote).foregroundStyle(.secondary)
                }

                Button {
                    Task {
                        await speaker.requestPersonalVoice()
                        onboarded = true
                    }
                } label: {
                    Text("Start").font(.title2.bold()).frame(maxWidth: .infinity, minHeight: 56)
                }
                .buttonStyle(.borderedProminent)
                Text("If you've made a Personal Voice, Voicebridge will ask to speak with it.")
                    .font(.footnote).foregroundStyle(.secondary)
            }
            .padding()
        }
    }
}
