import SwiftUI
import VoicebridgeCore

/// Main screen, top to bottom in conversation order: their words, what you're saying,
/// your options, then quick phrases, tone and typing at the thumb.
struct ContentView: View {
    @ObservedObject var model: AppModel
    @ObservedObject private var speaker: Speaker
    @ObservedObject private var listener: Listener
    @FocusState private var typing: Bool
    @State private var showSettings = false
    @State private var showSync = false
    /// Look: which picker is open (the choice travels with the sheet, so it can't be stale).
    @State private var composing: Draft?
    @State private var photoSource: PhotoSource?
    enum PhotoSource: Identifiable { case camera, library; var id: Self { self } }
    @ObservedObject private var sync: Sync

    init(model: AppModel) {
        self.model = model
        self.speaker = model.speaker
        self.listener = model.listener
        self.sync = model.sync
    }

    private var isEmpty: Bool {
        model.typed.trimmingCharacters(in: .whitespaces).isEmpty && model.options.isEmpty && !model.thinking
    }

    var body: some View {
        VStack(spacing: 0) {
                header
                Picker("Talk with", selection: $model.mode) {
                    Label("Letters", systemImage: "keyboard").tag(AppModel.InputMode.letters)
                    Label("Pictures", systemImage: "square.grid.2x2").tag(AppModel.InputMode.pictures)
                }
                .pickerStyle(.segmented)
                .padding(.horizontal, 20)
                .padding(.bottom, 6)
                .onChange(of: model.mode) { _, mode in typing = mode == .letters }
                ScrollView {
                    VStack(alignment: .leading, spacing: 18) {
                        if listener.isOn && !listener.partial.isEmpty {
                            PartnerLine(text: listener.partial, live: true)
                        } else if !model.partner.isEmpty {
                            PartnerLine(text: model.partner, live: false)
                            if model.understanding == model.partner {
                                HStack(spacing: 8) { ProgressView(); Text("Making it simpler") }.foregroundStyle(Theme.inkSoft)
                            } else if let u = model.understood, u.to == model.partner {
                                UnderstandCard(model: model, understood: u)
                            }
                        }
                        if let reason = listener.unavailableReason {
                            Text(reason).font(.footnote).foregroundStyle(Theme.rust)
                        }
                        // While typing, the last sentence steps aside to give suggestions room.
                        if let line = speaker.nowSpeaking, model.speaking || model.typed.isEmpty {
                            SpokenLine(text: line, range: speaker.spokenRange, active: model.speaking,
                                       cloud: speaker.usedCloudVoice)
                        }
                        if model.reading || model.currentScene != nil { sceneChip }
                        if model.mode == .pictures {
                            // The strip and sentences stay in view; only the grid below scrolls.
                            if model.tapped.isEmpty && !model.thinking && model.options.isEmpty {
                                Text("Tap pictures in order, like **me**, **drink**, **tea**. Your sentence appears here.")
                                    .foregroundStyle(Theme.inkSoft)
                            } else {
                                if !model.tapped.isEmpty { TappedStrip(model: model) }
                                suggestions
                            }
                        } else if isEmpty { home } else { suggestions }
                    }
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .padding(.horizontal, 20)
                    .padding(.vertical, 12)
                }
                .scrollDismissesKeyboard(.interactively)  // scroll to see more phrases
                // Fixed height in Pictures: the grid below never moves while sentences arrive,
                // so the next tap lands on the picture the person aimed at.
                // Before the first tap only the hint shows (no reserved space); after it, a fixed height.
                .frame(height: model.mode != .pictures ? nil
                       : model.tapped.isEmpty && model.options.isEmpty && !model.thinking ? 84 : 280)
                if model.mode == .pictures {
                    Divider()
                    ScrollView {
                        PictureGrid(model: model).padding(.horizontal, 20).padding(.vertical, 12)
                    }
                }
                if model.mode == .pictures {
                    ToneBar(tone: $model.tone).padding(.horizontal, 16).padding(.vertical, 10)
                        .background(Theme.card, ignoresSafeAreaEdges: .bottom)
                } else {
                    dock
                }
            }
        .background(Theme.mist.ignoresSafeArea())
        .sensoryFeedback(.impact(weight: .medium), trigger: speaker.nowSpeaking)
        .onAppear { typing = true }
        .sheet(isPresented: $showSettings, onDismiss: { typing = true }) {
            NavigationStack { SettingsView(model: model) }
        }
        .fullScreenCover(item: $photoSource, onDismiss: { typing = true }) { source in
            CameraView(library: source == .library) { image in Task { await model.look(at: image) } }.ignoresSafeArea()
        }
        .sheet(item: $composing, onDismiss: { typing = true }) { draft in
            MessageComposer(draft: draft) { composing = nil; model.clearTypedByUser() }.ignoresSafeArea()
        }
        .sheet(isPresented: $showSync, onDismiss: { typing = true }) {
            SyncView(sync: sync, store: model.store)
        }
        .tint(Theme.ink)
    }

    // MARK: Header

    private var header: some View {
        HStack {
            PrivacyChip(source: model.source)
            Spacer()

            Menu {
                Button("Take a photo", systemImage: "camera") { photoSource = .camera }
                Button("Choose a photo", systemImage: "photo") { photoSource = .library }
            } label: {
                Image(systemName: "camera").font(.title3).foregroundStyle(Theme.inkSoft).frame(width: 44, height: 44)
            }
            .accessibilityLabel("Look: use a photo for suggestions")
            ListenButton(isOn: listener.isOn) { Task { await model.toggleListening() } }
            Button { showSync = true } label: {
                Image(systemName: sync.email == nil ? "person.circle" : "person.crop.circle.badge.checkmark")
                    .font(.title3)
                    .foregroundStyle(sync.email == nil ? Theme.inkSoft : Theme.sage)
                    .frame(width: 44, height: 44)
            }
            .accessibilityLabel(sync.email == nil ? "Sync across your devices" : "Sync is on")
            Button { showSettings = true } label: {
                Image(systemName: "gearshape")
                    .font(.title3)
                    .foregroundStyle(Theme.inkSoft)
                    .frame(width: 44, height: 44)
            }
            .accessibilityLabel("Settings")
        }
        .padding(.horizontal, 12)
    }

    // MARK: Empty state: quick phrases are the home screen

    private var home: some View {
        VStack(alignment: .leading, spacing: 10) {
            if model.savedTotal.total == 0 {
                Text("Type a few letters, like “ok bt tird”, and pick the sentence you mean.")
                    .font(.body)
                    .foregroundStyle(Theme.inkSoft)
                    .padding(.bottom, 4)
            }
            ForEach(model.quickPhrases.prefix(8), id: \.self) { phrase in
                SentenceTile(text: phrase) { Task { await model.speak(Option(text: phrase, literal: false)) } }
            }
            if model.quickPhrases.isEmpty {
                Text("Sentences you save or say often will appear here, ready to speak in one tap.")
                    .font(.footnote)
                    .foregroundStyle(Theme.inkSoft)
            }
        }
    }

    // MARK: Text a carer

    /// A prepared text: tapping opens Messages with it filled in; the user sends it there.
    private func messageTile(_ draft: Draft) -> some View {
        Button { composing = draft } label: {
            HStack(alignment: .top, spacing: 12) {
                Image(systemName: "message.fill").font(.title3).foregroundStyle(Theme.sky)
                VStack(alignment: .leading, spacing: 4) {
                    Text(MessageComposer.canSend ? "Text \(draft.carer.name)" : "Messages isn't set up on this iPhone")
                        .font(.subheadline.weight(.semibold)).foregroundStyle(Theme.inkSoft)
                    Text(draft.text).font(Theme.voice(.title3)).foregroundStyle(Theme.ink).multilineTextAlignment(.leading)
                }
                Spacer(minLength: 0)
            }
            .padding(16)
            .frame(maxWidth: .infinity, alignment: .leading)
            .background(Theme.card, in: RoundedRectangle(cornerRadius: 18, style: .continuous))
            .overlay(RoundedRectangle(cornerRadius: 18, style: .continuous).stroke(Theme.sky.opacity(0.5), lineWidth: 1.5))
        }
        .buttonStyle(.plain)
        .disabled(!MessageComposer.canSend)
        .accessibilityLabel("Text \(draft.carer.name): \(draft.text)")
    }

    // MARK: Look

    /// The photo shaping suggestions: thumbnail, where it was read, what was found, and a way to remove it.
    private var sceneChip: some View {
        HStack(spacing: 12) {
            if model.reading {
                ProgressView()
                Text("Reading the photo").foregroundStyle(Theme.inkSoft)
                Spacer()
            } else if let scene = model.currentScene {
                Image(uiImage: scene.thumb).resizable().scaledToFill()
                    .frame(width: 52, height: 52).clipShape(RoundedRectangle(cornerRadius: 10, style: .continuous))
                VStack(alignment: .leading, spacing: 2) {
                    Text(scene.via == .cloud ? "Looked with cloud" : "Read on this iPhone")
                        .font(.caption).foregroundStyle(Theme.inkSoft)
                    Text(scene.text).font(.footnote).foregroundStyle(Theme.ink).lineLimit(2)
                }
                Spacer(minLength: 0)
                Button { model.removeScene() } label: {
                    Image(systemName: "xmark").font(.footnote.weight(.semibold)).foregroundStyle(Theme.inkSoft)
                        .frame(width: 36, height: 36)
                }
                .accessibilityLabel("Remove photo")
            }
        }
        .padding(10)
        .background(Theme.card, in: RoundedRectangle(cornerRadius: 14, style: .continuous))
    }

    // MARK: Suggestions

    private var suggestions: some View {
        VStack(alignment: .leading, spacing: 10) {
            if let draft = model.draft { messageTile(draft) }
            if model.replying {
                Text("Reply to: “\(model.partner)”").font(.subheadline).foregroundStyle(Theme.inkSoft)
            }
            ForEach(model.options, id: \.self) { option in
                if option.literal {
                    LiteralTile(text: option.text) { Task { await model.speak(option) } }
                } else {
                    SentenceTile(text: option.text) { Task { await model.speak(option) } }
                }
            }
            if model.thinking && model.options.isEmpty {
                HStack(spacing: 8) {
                    ProgressView()
                    Text(model.replying ? "Finding replies" : "Finding sentences").foregroundStyle(Theme.inkSoft)
                }
                .padding(.vertical, 8)
            }
            if !model.status.isEmpty {
                Text(model.status).font(.footnote).foregroundStyle(Theme.rust)
            }
        }
        .opacity(model.thinking && !model.options.isEmpty ? 0.55 : 1)
        .animation(.easeOut(duration: 0.15), value: model.thinking)
    }

    // MARK: Dock

    private var dock: some View {
        VStack(alignment: .leading, spacing: 10) {
            ToneBar(tone: $model.tone)
            HStack(spacing: 8) {
                TextField("Type here", text: $model.typed, axis: .vertical)
                    .font(.title2)
                    .lineLimit(1...3)
                    // Abbreviations must not be "corrected".
                    .textInputAutocapitalization(.never)
                    .autocorrectionDisabled()
                    .focused($typing)
                    .foregroundStyle(Theme.ink)
                if !model.typed.isEmpty {
                    Button { model.clearTypedByUser() } label: {
                        Image(systemName: "xmark.circle.fill").font(.title2).foregroundStyle(Theme.inkSoft)
                            .frame(width: 44, height: 44)
                    }
                    .accessibilityLabel("Clear")
                }
            }
            .padding(.leading, 16)
            .padding(.trailing, 4)
            .padding(.vertical, 6)
            .background(Theme.mist, in: RoundedRectangle(cornerRadius: 18, style: .continuous))
            if model.savedTotal.total > 0 {
                Text("\(model.savedTotal.saved) of \(model.savedTotal.total) letters saved")
                    .font(.footnote)
                    .foregroundStyle(Theme.inkSoft)
                    .accessibilityLabel("You saved \(model.savedTotal.saved) of \(model.savedTotal.total) letters")
            }
        }
        .padding(.horizontal, 16)
        .padding(.top, 12)
        .padding(.bottom, 8)
        .background(Theme.card.shadow(.drop(color: .black.opacity(0.06), radius: 12, y: -2)), ignoresSafeAreaEdges: .bottom)
    }
}

// MARK: - Pieces

/// The other person's words: interface type, no tile. Live words are shown softer until they pause.
private struct PartnerLine: View {
    let text: String
    let live: Bool
    var body: some View {
        VStack(alignment: .leading, spacing: 2) {
            Text(live ? "Listening" : "They said").font(.footnote).foregroundStyle(live ? Theme.sage : Theme.inkSoft)
            Text(text).font(.title3).foregroundStyle(live ? Theme.inkSoft : Theme.ink)
        }
        .accessibilityElement(children: .combine)
    }
}

/// Help me understand: key words with pictures (a large word card when there's none yet), then the line in plain words.
private struct UnderstandCard: View {
    @ObservedObject var model: AppModel
    let understood: Understood
    var body: some View {
        VStack(alignment: .leading, spacing: 10) {
            ScrollView(.horizontal, showsIndicators: false) {
                HStack(spacing: 8) {
                    ForEach(understood.words, id: \.self) { word in
                        let picture = model.picture(for: word)
                        VStack(spacing: 4) {
                            if let picture {
                                Image(uiImage: picture).resizable().scaledToFit().frame(width: 72, height: 72)
                                    .background(.white).clipShape(RoundedRectangle(cornerRadius: 10))
                            }
                            Text(word).font(.title3.bold()).foregroundStyle(Theme.ink).multilineTextAlignment(.center)
                        }
                        .frame(minWidth: 96, minHeight: picture == nil ? 110 : nil)
                        .padding(.horizontal, 8).padding(.vertical, 6)
                        .background(picture == nil ? Theme.marigoldWash : Theme.card, in: RoundedRectangle(cornerRadius: 14))
                        .overlay(RoundedRectangle(cornerRadius: 14).stroke(picture == nil ? .clear : Theme.line))
                        .opacity(model.drawing == wordTileId(word) ? 0.6 : 1)
                    }
                }
            }
            if !understood.simple.isEmpty {
                Text(understood.simple).font(Theme.voice(.title2)).foregroundStyle(Theme.ink)
            }
        }
        .accessibilityElement(children: .ignore)
        .accessibilityLabel("In short: \(understood.words.joined(separator: ", ")). \(understood.simple)")
    }
}

/// Microphone toggle for hearing the other person.
private struct ListenButton: View {
    let isOn: Bool
    let action: () -> Void
    var body: some View {
        Button(action: action) {
            Label(isOn ? "Listening" : "Listen", systemImage: isOn ? "ear.fill" : "ear")
                .font(.footnote.weight(.semibold))
                .foregroundStyle(isOn ? Theme.card : Theme.ink)
                .padding(.horizontal, 12)
                .frame(minHeight: 36)
                .background(isOn ? Theme.sage : Theme.card, in: Capsule())
        }
        .buttonStyle(.plain)
        .frame(minHeight: 44)
        .accessibilityLabel(isOn ? "Stop listening to the other person" : "Listen to the other person")
    }
}

/// The user's voice. Each word lights up in marigold as it is spoken, so the other person can read along.
private struct SpokenLine: View {
    let text: String
    let range: NSRange?
    let active: Bool
    let cloud: Bool

    var body: some View {
        HStack(alignment: .top, spacing: 14) {
            Capsule().fill(Theme.marigold).frame(width: 5)
            VStack(alignment: .leading, spacing: 6) {
                Text(attributed)
                    .font(Theme.voice(.title, weight: .semibold))
                    .fixedSize(horizontal: false, vertical: true)
                if cloud {
                    Label("Expressive voice from Google", systemImage: "cloud.fill")
                        .font(.caption)
                        .foregroundStyle(Theme.sky)
                }
            }
        }
        .padding(.vertical, 14)
        .padding(.trailing, 16)
        .padding(.leading, 12)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(active ? Theme.marigoldWash : Theme.card,
                    in: RoundedRectangle(cornerRadius: 20, style: .continuous))
        .animation(.easeOut(duration: 0.2), value: active)
        .accessibilityLabel(active ? "Speaking: \(text)" : "You said: \(text)")
    }

    private var attributed: AttributedString {
        var a = AttributedString(text)
        a.foregroundColor = Theme.ink
        guard active, let range, let r = Range(range, in: text) else { return a }
        if let done = Range(text.startIndex..<r.lowerBound, in: a) { a[done].foregroundColor = Theme.ink }
        if let rest = Range(r.upperBound..<text.endIndex, in: a) { a[rest].foregroundColor = Theme.inkSoft.opacity(0.7) }
        if let word = Range(r, in: a) {
            a[word].foregroundColor = Theme.ink
            a[word].backgroundColor = Theme.marigold.opacity(0.55)
        }
        return a
    }
}

/// A sentence the user might say: serif, large, full width, marigold edge.
private struct SentenceTile: View {
    let text: String
    let action: () -> Void

    var body: some View {
        Button(action: action) {
            HStack(spacing: 14) {
                RoundedRectangle(cornerRadius: 2).fill(Theme.marigold).frame(width: 4)
                Text(text)
                    .font(Theme.voice(.title2))
                    .foregroundStyle(Theme.ink)
                    .multilineTextAlignment(.leading)
                    .fixedSize(horizontal: false, vertical: true)
                Spacer(minLength: 0)
                Image(systemName: "speaker.wave.2.fill").font(.callout).foregroundStyle(Theme.inkSoft.opacity(0.6))
            }
            .padding(.vertical, 16)
            .padding(.horizontal, 14)
            .frame(maxWidth: .infinity, minHeight: 64, alignment: .leading)
            .background(Theme.card, in: RoundedRectangle(cornerRadius: 14, style: .continuous))
            .contentShape(RoundedRectangle(cornerRadius: 14))
        }
        .buttonStyle(PressStyle())
        .accessibilityLabel(text)
        .accessibilityHint("Speaks this sentence")
    }
}

/// Exactly what was typed: always available, deliberately quiet.
private struct LiteralTile: View {
    let text: String
    let action: () -> Void

    var body: some View {
        Button(action: action) {
            HStack {
                Text(text).font(.title3).foregroundStyle(Theme.ink)
                Spacer()
                Text("Say as typed").font(.footnote).foregroundStyle(Theme.inkSoft)
            }
            .padding(.vertical, 12)
            .padding(.horizontal, 16)
            .frame(maxWidth: .infinity, minHeight: 56, alignment: .leading)
            .overlay(RoundedRectangle(cornerRadius: 14, style: .continuous).strokeBorder(Theme.line, lineWidth: 1.5))
            .contentShape(RoundedRectangle(cornerRadius: 14))
        }
        .buttonStyle(PressStyle())
        .accessibilityLabel("\(text), as typed")
        .accessibilityHint("Speaks exactly what you typed")
    }
}

private struct ToneBar: View {
    @Binding var tone: Tone

    var body: some View {
        HStack(spacing: 6) {
            ForEach(Tone.allCases, id: \.self) { t in
                Button { tone = t } label: {
                    Label(t.label, systemImage: t.icon)
                        .font(.subheadline.weight(tone == t ? .semibold : .regular))
                        .labelStyle(.titleAndIcon)
                        .foregroundStyle(tone == t ? Theme.card : Theme.ink)
                        .frame(maxWidth: .infinity, minHeight: 40)
                        .background(tone == t ? Theme.ink : Color.clear, in: Capsule())
                        .contentShape(Capsule())
                }
                .buttonStyle(.plain)
                .accessibilityLabel("\(t.label) tone")
                .accessibilityAddTraits(tone == t ? .isSelected : [])
            }
        }
        .padding(3)
        .background(Theme.mist, in: Capsule())
    }
}

/// Where suggestions run right now.
private struct PrivacyChip: View {
    let source: Source?
    @AppStorage("bestQuality") private var bestQuality = false

    var body: some View {
        let (text, icon, color) = content
        Label(text, systemImage: icon)
            .font(.footnote.weight(.semibold))
            .foregroundStyle(color)
            .padding(.horizontal, 10)
            .padding(.vertical, 6)
            .background(color.opacity(0.12), in: Capsule())
            .accessibilityLabel("Suggestions: \(text)")
    }

    private var content: (String, String, Color) {
        switch source {
        case .cloud: ("Cloud", "cloud.fill", Theme.sky)
        case .error: ("No suggestions", "exclamationmark.triangle.fill", Theme.rust)
        case .onDevice: ("On this iPhone", "lock.fill", Theme.sage)
        case nil where bestQuality:
            ("Cloud first", "cloud.fill", Theme.sky)  // Best quality: the next request goes to Google first
        case nil:
            Suggester.onDeviceStatus.available
                ? ("On this iPhone", "lock.fill", Theme.sage)
                : ("On-device AI off", "lock.slash", Theme.inkSoft)
        }
    }
}

private struct PressStyle: ButtonStyle {
    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .scaleEffect(configuration.isPressed ? 0.98 : 1)
            .opacity(configuration.isPressed ? 0.85 : 1)
    }
}

extension Tone {
    var label: String {
        switch self {
        case .neutral: "Plain"
        case .warm: "Warm"
        case .urgent: "Urgent"
        case .joking: "Playful"
        }
    }

    var icon: String {
        switch self {
        case .neutral: "text.bubble"
        case .warm: "heart"
        case .urgent: "exclamationmark.2"
        case .joking: "face.smiling"
        }
    }
}
