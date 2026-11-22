import SwiftUI
import VoicebridgeCore

/// Main screen: what they said, suggestions, quick phrases, tone, typing.
struct ContentView: View {
    @ObservedObject var model: AppModel
    @FocusState private var typing: Bool

    var body: some View {
        NavigationStack {
            VStack(alignment: .leading, spacing: 12) {
                if !model.partner.isEmpty {
                    Text("They said: “\(model.partner)”")
                        .font(.title3)
                        .padding(12)
                        .frame(maxWidth: .infinity, alignment: .leading)
                        .background(.thinMaterial, in: RoundedRectangle(cornerRadius: 12))
                        .accessibilityLabel("They said: \(model.partner)")
                }

                ScrollView {
                    VStack(spacing: 8) {
                        ForEach(model.options, id: \.self) { option in
                            OptionButton(option: option) { Task { await model.speak(option) } }
                        }
                    }
                }
                .frame(maxHeight: .infinity)

                if !model.quickPhrases.isEmpty {
                    ScrollView(.horizontal, showsIndicators: false) {
                        HStack {
                            ForEach(model.quickPhrases.prefix(6), id: \.self) { phrase in
                                Button(phrase) { Task { await model.speak(Option(text: phrase, literal: false)) } }
                                    .buttonStyle(.bordered)
                                    .frame(minHeight: 44)
                            }
                        }
                    }
                }

                Picker("Tone", selection: $model.tone) {
                    ForEach(Tone.allCases, id: \.self) { Text($0.rawValue.capitalized).tag($0) }
                }
                .pickerStyle(.segmented)
                .accessibilityLabel("Tone for the next sentence")

                HStack(alignment: .bottom) {
                    TextField("Type a few letters…", text: $model.typed, axis: .vertical)
                        .font(.title2)
                        .lineLimit(1...3)
                        // Abbreviations must not be "corrected".
                        .textInputAutocapitalization(.never)
                        .autocorrectionDisabled()
                        .focused($typing)
                        .padding(10)
                        .background(.background.secondary, in: RoundedRectangle(cornerRadius: 12))
                    SourceBadge(source: model.source)
                }

                HStack {
                    Text("Saved \(model.savedTotal.saved) of \(model.savedTotal.total) keys")
                    Spacer()
                    if model.speaking { Label("Speaking", systemImage: "speaker.wave.2.fill") }
                }
                .font(.footnote)
                .foregroundStyle(.secondary)

                if !model.status.isEmpty {
                    Text(model.status).font(.footnote).foregroundStyle(.orange)
                }
            }
            .padding()
            .navigationTitle("Voicebridge")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                NavigationLink { SettingsView(model: model) } label: {
                    Image(systemName: "gearshape").accessibilityLabel("Settings")
                }
            }
            .onAppear { typing = true }
        }
    }
}

private struct OptionButton: View {
    let option: Option
    let action: () -> Void

    var body: some View {
        Button(action: action) {
            HStack(spacing: 12) {
                Image(systemName: "play.fill").foregroundStyle(.tint)
                Text(option.text).font(.title3).multilineTextAlignment(.leading)
                Spacer(minLength: 0)
                if option.literal { Text("as typed").font(.caption).foregroundStyle(.secondary) }
            }
            .frame(maxWidth: .infinity, minHeight: 60, alignment: .leading)
            .contentShape(Rectangle())
        }
        .buttonStyle(.bordered)
        .accessibilityLabel(option.literal ? "\(option.text), as typed" : option.text)
        .accessibilityHint("Speaks this sentence")
    }
}

private struct SourceBadge: View {
    let source: Source?

    var body: some View {
        switch source {
        case .onDevice: badge("On-device", "bolt.fill", .green)
        case .cloud: badge("Cloud", "cloud.fill", .blue)
        case .error: badge("No AI", "exclamationmark.triangle.fill", .orange)
        case nil: EmptyView()
        }
    }

    private func badge(_ text: String, _ icon: String, _ color: Color) -> some View {
        Label(text, systemImage: icon)
            .font(.caption.bold())
            .foregroundStyle(color)
            .padding(.bottom, 12)
            .accessibilityLabel("Suggestions: \(text)")
    }
}
