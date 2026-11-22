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
            VStack(alignment: .leading, spacing: 28) {
                Text("Voicebridge")
                    .font(.largeTitle.bold())
                    .foregroundStyle(Theme.ink)
                    .padding(.top, 24)

                example

                Text("Type a few letters. Pick the sentence you mean. Voicebridge says it out loud.")
                    .font(.title3)
                    .foregroundStyle(Theme.ink)

                privacy

                VStack(alignment: .leading, spacing: 6) {
                    Toggle(isOn: $cloudVoice) {
                        Text("Expressive cloud voice").font(.body.weight(.semibold)).foregroundStyle(Theme.ink)
                    }
                    Text("Warm, urgent or playful tones from Google's voice. Only the sentence you choose is sent.")
                        .font(.footnote)
                        .foregroundStyle(Theme.inkSoft)
                }
                .padding(16)
                .background(Theme.card, in: RoundedRectangle(cornerRadius: 16, style: .continuous))

                Button {
                    Task {
                        await speaker.requestPersonalVoice()
                        onboarded = true
                    }
                } label: {
                    Text("Start talking")
                        .font(.title3.bold())
                        .foregroundStyle(Theme.card)
                        .frame(maxWidth: .infinity, minHeight: 60)
                        .background(Theme.ink, in: Capsule())
                }
                .buttonStyle(.plain)

                Text("If you've made a Personal Voice, Voicebridge will ask to speak with it.")
                    .font(.footnote)
                    .foregroundStyle(Theme.inkSoft)
            }
            .padding(.horizontal, 24)
            .padding(.bottom, 24)
        }
        .background(Theme.mist.ignoresSafeArea())
        .tint(Theme.ink)
    }

    /// The whole idea in one picture: what you type, and what gets said.
    private var example: some View {
        VStack(alignment: .leading, spacing: 14) {
            HStack(spacing: 2) {
                Text("ok bt tird").font(.title3).foregroundStyle(Theme.inkSoft)
                Rectangle().fill(Theme.inkSoft).frame(width: 2, height: 22)
            }
            HStack(alignment: .top, spacing: 14) {
                Capsule().fill(Theme.marigold).frame(width: 5)
                Text("It was okay, but I'm tired.")
                    .font(Theme.voice(.title, weight: .semibold))
                    .foregroundStyle(Theme.ink)
                    .fixedSize(horizontal: false, vertical: true)
            }
        }
        .padding(20)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(Theme.card, in: RoundedRectangle(cornerRadius: 22, style: .continuous))
        .accessibilityElement(children: .ignore)
        .accessibilityLabel("Example: typing ok bt tird becomes: It was okay, but I'm tired.")
    }

    @ViewBuilder private var privacy: some View {
        if device.available {
            Label("Suggestions are made on this iPhone, even offline.", systemImage: "lock.fill")
                .font(.body)
                .foregroundStyle(Theme.sage)
        } else {
            VStack(alignment: .leading, spacing: 10) {
                Text("This iPhone can't make suggestions privately: \(device.reason).")
                    .font(.body.weight(.semibold))
                    .foregroundStyle(Theme.ink)
                Text("You can use Google's cloud instead. What you type, the recent conversation, your profile, quick phrases and Look photos with little text are sent to make suggestions.")
                    .font(.callout)
                    .foregroundStyle(Theme.inkSoft)
                Toggle(isOn: $cloudSuggestions) {
                    Text("Use Google's cloud for suggestions").foregroundStyle(Theme.ink)
                }
            }
            .padding(16)
            .background(Theme.card, in: RoundedRectangle(cornerRadius: 16, style: .continuous))
        }
    }
}
