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
    @AppStorage("toolCalendar") private var toolCalendar = false
    @AppStorage("toolLocation") private var toolLocation = false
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
                Text("Helps suggestions use the right names and sound like you. Saved on this iPhone; sent with your request only when cloud suggestions are on.")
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
                        if on { Task { if !(await CalendarReader.requestAccess()) { toolCalendar = false } } }
                    }
                Toggle("Where I am", isOn: $toolLocation)
                    .onChange(of: toolLocation) { _, on in if on { Locator.shared.requestPermission() } }
            } header: {
                Text("Let suggestions use")
            } footer: {
                Text("Read on this iPhone when a suggestion needs them, like your next appointment or where you are. Your location is turned into a place name by Apple. When cloud suggestions are on, what these read may be sent with a request.")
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
                Toggle("Use the cloud when on-device AI isn't available", isOn: $cloudSuggestions)
                    .onChange(of: cloudSuggestions) { _, on in if !on { bestQuality = false } }
                Toggle("Best quality (cloud first)", isOn: $bestQuality)
                    .onChange(of: bestQuality) { _, on in if on { cloudSuggestions = true } }
                Toggle("Expressive cloud voice", isOn: $cloudVoice)
            } header: {
                Text("Privacy")
            } footer: {
                Text("Best quality: the most accurate sentences, from Gemini in the cloud, with this iPhone as backup. What you type always goes to Google. When it's off, suggestions stay on this iPhone whenever they can.\n\nOn this iPhone: suggestions (when available), listening and your voice. Sent to Google only if switched on: what you type, the recent conversation, your profile, quick phrases, your tile names, how you shorten words (learned examples) and Look photos with little text, for suggestions; the name and photo of a picture tile when you tap Make picture; the one sentence you choose, for the expressive voice.")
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
