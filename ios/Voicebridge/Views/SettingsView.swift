import SwiftUI
import VoicebridgeCore

/// Settings, in the same order as the web app: About you, Quick phrases, Privacy, Your data.
/// Sync lives in its own sheet (header person button), not here.
struct SettingsView: View {
    @ObservedObject var model: AppModel
    @ObservedObject private var store: LocalStore
    @ObservedObject private var sync: Sync
    @AppStorage("cloudSuggestions") private var cloudSuggestions = false
    @AppStorage("bestQuality") private var bestQuality = false
    @AppStorage("cloudVoice") private var cloudVoice = false

    /// The two stored settings, shown as one choice.
    private var aiMode: Binding<AIMode> {
        Binding(get: { bestQuality ? .best : cloudSuggestions ? .balanced : .privateOnly },
                set: { cloudSuggestions = $0 != .privateOnly; bestQuality = $0 == .best })
    }
    @AppStorage("understand") private var understand = true
    @AppStorage("toolCalendar") private var toolCalendar = false
    @AppStorage("toolLocation") private var toolLocation = false
    @State private var calendarDenied = false
    @ObservedObject private var locator = Locator.shared
    @State private var pickingContact = false
    @State private var newPhrase = ""
    @State private var cleared = false
    @FocusState private var addingPhrase: Bool
    @Environment(\.dismiss) private var dismiss

    init(model: AppModel) {
        self.model = model
        self.store = model.store
        self.sync = model.sync
    }

    var body: some View {
        Form {
            Section {
                field("Your name", "Ravi", $store.data.profile.name)
                field("People in your life", "Meena (wife), Anu (daughter)", $store.data.profile.people)
                field("Places", "Home in Chennai", $store.data.profile.places)
                field("How you talk", "Short, polite, dry humour", $store.data.profile.style)
            } header: {
                Text("About you")
            } footer: {
                Text("Helps suggestions use the right names and sound like you. Saved on this iPhone; sent with your request only with Balanced or Best quality.")
            }
            .listRowBackground(Theme.card)

            Section {
                ForEach(store.data.phrases, id: \.self) { Text($0).font(Theme.voice(.title3)) }
                    .onDelete { store.data.phrases.remove(atOffsets: $0) }
                    .onMove { store.data.phrases.move(fromOffsets: $0, toOffset: $1) }
                HStack {
                    TextField("Add a phrase", text: $newPhrase)
                        .focused($addingPhrase)
                        .submitLabel(.done)
                        .onSubmit(addPhrase)
                    Button("Add", action: addPhrase)
                        .buttonStyle(.borderedProminent)
                        .buttonBorderShape(.capsule)
                        .disabled(newPhrase.trimmingCharacters(in: .whitespaces).isEmpty)
                }
            } header: {
                Text("Quick phrases")
            } footer: {
                Text("Shown on the home screen, ready to speak in one tap. Swipe a phrase to remove it, or tap Edit to reorder.")
            }
            .listRowBackground(Theme.card)

            Section {
                Toggle("Calendar", isOn: $toolCalendar)
                    .onChange(of: toolCalendar) { _, on in
                        calendarDenied = false
                        if on { Task { if !(await CalendarReader.requestAccess()) { toolCalendar = false; calendarDenied = true } } }
                    }
                if calendarDenied { OffInSettings(what: "Calendar access") }
                Toggle("Where I am", isOn: $toolLocation)
                    .onChange(of: toolLocation) { _, on in if on { Locator.shared.requestPermission() } }
                if toolLocation && locator.denied { OffInSettings(what: "Location access") }
            } header: {
                Text("Let suggestions use")
            } footer: {
                Text("Read on this iPhone when a suggestion needs them, like your next appointment or where you are. Your location is turned into a place name by Apple. With Balanced or Best quality, what these read may be sent with a request.")
            }
            .listRowBackground(Theme.card)

            Section {
                Toggle("Help me understand", isOn: $understand)
            } header: {
                Text("Understanding them")
            } footer: {
                Text("When they speak, show the key words with pictures and say it in plain words. With Balanced or Best quality, Gemini draws pictures for words that don't have one yet; they're kept on this iPhone.")
            }
            .listRowBackground(Theme.card)

            Section {
                ForEach(store.data.carers ?? [], id: \.self) { c in
                    LabeledContent(c.name, value: c.phone)
                }
                .onDelete { store.data.carers?.remove(atOffsets: $0) }
                Button("Add a person", systemImage: "plus") { pickingContact = true }
            } header: {
                Text("People to text")
            } footer: {
                Text("Type “tell” or “txt” and a name, like “tell mna tired”, to get a ready-to-send text. You always tap Send yourself. Kept on this iPhone only.")
            }
            .listRowBackground(Theme.card)

            Section {
                Picker("Where your sentences are made", selection: aiMode) {
                    ForEach(AIMode.allCases) { m in
                        VStack(alignment: .leading, spacing: 2) {
                            Text(m.title)
                            Text(m.text).font(.footnote).foregroundStyle(Theme.inkSoft)
                        }
                        .tag(m)
                    }
                }
                .pickerStyle(.inline)
                .labelsHidden()
                DisclosureGroup("What's sent to Google") {
                    Text("Only with Balanced (when this iPhone can't make the sentence) or Best quality: what you type, the recent conversation, your profile, quick phrases, your picture tile names, how you shorten words, Look photos with little text, and what they said (for Help me understand). Key words that need a picture: the word, to draw it. When you tap Make picture: that tile's name and photo. Listening always stays on this iPhone.")
                        .font(.footnote).foregroundStyle(Theme.inkSoft)
                }
            } header: {
                Text("Where your sentences are made")
            }
            .listRowBackground(Theme.card)

            Section {
                Toggle("Expressive cloud voice", isOn: $cloudVoice)
                if model.speaker.hasPersonalVoice {
                    Label("Speaking in your Personal Voice", systemImage: "person.wave.2")
                        .foregroundStyle(Theme.sage)
                }
            } header: {
                Text("Voice")
            } footer: {
                Text("Expressive cloud voice is for Warm, Urgent and Playful, and sends only the sentence you chose to Google. With a Personal Voice, Voicebridge always speaks in your own voice, on this iPhone.")
            }
            .listRowBackground(Theme.card)

            Section {
                Button(cleared ? "Conversation cleared" : "Clear this conversation") {
                    model.clearConversation()
                    cleared = true
                }
                .disabled(cleared)
                if !store.data.spokenCounts.isEmpty || !(store.data.learned ?? []).isEmpty {
                    Button("Forget what it learned") { store.data.spokenCounts = [:]; store.data.learned = [] }
                }
            } header: {
                Text("Your data")
            } footer: {
                Text("Conversations stay in memory only and are never saved or synced. Sentences you say often, and how you shorten words, are learned on this iPhone to make suggestions sound like you. Never synced.")
            }
            .listRowBackground(Theme.card)

            Section {
                NavigationLink("For developers: run the evaluation") { EvalView(config: model.configStore.config) }
                    .font(.footnote)
                    .foregroundStyle(Theme.inkSoft)
            }
            .listRowBackground(Color.clear)
        }
        .scrollContentBackground(.hidden)
        .background(Theme.mist.ignoresSafeArea())
        .tint(Theme.ink)
        .navigationTitle("Settings")
        .navigationBarTitleDisplayMode(.inline)
        .toolbar {
            ToolbarItem(placement: .topBarLeading) { EditButton() }
            ToolbarItem(placement: .confirmationAction) { Button("Done") { dismiss() } }
        }
        .fullScreenCover(isPresented: $pickingContact) {
            ContactPicker { carer in
                if let carer, !(store.data.carers ?? []).contains(carer) {
                    store.data.carers = (store.data.carers ?? []) + [carer]
                }
                pickingContact = false
            }
            .presentationBackground(.clear)
        }
        .onDisappear {
            if store.save(), sync.email != nil { Task { await sync.push(store) } }
        }
    }

    private func addPhrase() {
        let p = newPhrase.trimmingCharacters(in: .whitespacesAndNewlines)
        if !p.isEmpty && !store.data.phrases.contains(p) { store.data.phrases.append(p) }
        newPhrase = ""
        addingPhrase = true
    }

    /// A labelled field: the label stays visible while typing (placeholders alone disappear).
    private func field(_ label: String, _ prompt: String, _ text: Binding<String>) -> some View {
        VStack(alignment: .leading, spacing: 4) {
            Text(label).font(.subheadline.weight(.semibold)).foregroundStyle(Theme.inkSoft)
            TextField(label, text: text, prompt: Text(prompt), axis: .vertical)
                .labelsHidden()
        }
        .padding(.vertical, 2)
    }
}

/// Where sentences are made: Private = on-device only; Balanced = cloud when on-device isn't available; Best = cloud first.
enum AIMode: String, CaseIterable, Identifiable {
    case privateOnly, balanced, best
    var id: Self { self }
    var title: String {
        switch self { case .privateOnly: "Private"; case .balanced: "Balanced"; case .best: "Best quality" }
    }
    var text: String {
        switch self {
        case .privateOnly: "Only on this iPhone. Nothing you type leaves it."
        case .balanced: "On this iPhone first; Gemini in the cloud only when it can't."
        case .best: "Gemini in the cloud first, this iPhone as backup. What you type goes to Google."
        }
    }
}

/// Shown when iOS has access turned off for Voicebridge: asking again does nothing, only iOS Settings can change it.
private struct OffInSettings: View {
    let what: String
    @Environment(\.openURL) private var openURL
    var body: some View {
        VStack(alignment: .leading, spacing: 6) {
            Text("\(what) is off for Voicebridge in iOS Settings.").font(.footnote).foregroundStyle(.secondary)
            Button("Open iOS Settings") { openURL(URL(string: UIApplication.openSettingsURLString)!) }.font(.footnote)
        }
    }
}
