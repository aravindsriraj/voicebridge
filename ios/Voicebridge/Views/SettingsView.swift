import SwiftUI
import VoicebridgeCore

struct SettingsView: View {
    @ObservedObject var model: AppModel
    @ObservedObject private var store: LocalStore
    @AppStorage("cloudSuggestions") private var cloudSuggestions = false
    @AppStorage("cloudVoice") private var cloudVoice = false
    @State private var newPhrase = ""
    @ObservedObject private var sync: Sync
    @State private var email = ""
    @State private var password = ""
    @Environment(\.dismiss) private var dismiss

    init(model: AppModel) {
        self.model = model
        self.store = model.store
        self.sync = model.sync
    }

    var body: some View {
        Form {
            Section {
                Toggle("Use cloud when on-device AI isn't available", isOn: $cloudSuggestions)
                Toggle("Expressive cloud voice", isOn: $cloudVoice)
            } header: {
                Text("Privacy")
            } footer: {
                Text("Runs on this iPhone: suggestions (when available), listening, your voice. Sent to Google only if switched on: your typed text and conversation for suggestions; the one sentence you chose for expressive voice.")
            }
            .listRowBackground(Theme.card)

            Section("About you") {
                TextField("Your name", text: $store.data.profile.name)
                TextField("People in your life, e.g. Meena (wife)", text: $store.data.profile.people, axis: .vertical)
                TextField("Places", text: $store.data.profile.places)
                TextField("How you talk, e.g. short, dry humour", text: $store.data.profile.style, axis: .vertical)
            }
            .listRowBackground(Theme.card)

            Section {
                ForEach(store.data.phrases, id: \.self) { Text($0) }
                    .onDelete { store.data.phrases.remove(atOffsets: $0) }
                    .onMove { store.data.phrases.move(fromOffsets: $0, toOffset: $1) }
                HStack {
                    TextField("Add a phrase", text: $newPhrase)
                    Button("Add") {
                        let p = newPhrase.trimmingCharacters(in: .whitespacesAndNewlines)
                        if !p.isEmpty && !store.data.phrases.contains(p) { store.data.phrases.append(p) }
                        newPhrase = ""
                    }
                    .disabled(newPhrase.trimmingCharacters(in: .whitespaces).isEmpty)
                }
                if !store.data.spokenCounts.isEmpty {
                    Button("Forget learned phrases", role: .destructive) { store.data.spokenCounts = [:] }
                }
            } header: {
                Text("Saved phrases")
            } footer: {
                Text("Sentences you say often are learned on this iPhone and added to your quick phrases.")
            }
            .listRowBackground(Theme.card)

            Section {
                if let signedIn = sync.email {
                    Text("Signed in as \(signedIn)")
                    Button("Sign out", role: .destructive) { sync.signOut() }
                } else {
                    TextField("Email", text: $email)
                        .textContentType(.username).keyboardType(.emailAddress)
                        .textInputAutocapitalization(.never).autocorrectionDisabled()
                    SecureField("Password", text: $password).textContentType(.password)
                    HStack {
                        Button("Sign in") { Task { await sync.signIn(email: email, password: password, create: false, store: store) } }
                        Spacer()
                        Button("Create account") { Task { await sync.signIn(email: email, password: password, create: true, store: store) } }
                    }
                    .buttonStyle(.borderless)
                    if !sync.note.isEmpty { Text(sync.note).font(.footnote).foregroundStyle(Theme.rust) }
                }
            } header: {
                Text("Sync")
            } footer: {
                Text("Sign in to use the same profile and saved phrases on the web app. Conversations and learned phrases are never synced.")
            }
            .listRowBackground(Theme.card)

            Section {
                Button("Clear conversation", role: .destructive) { model.clearConversation() }
            } footer: {
                Text("The conversation is kept in memory only and is never saved or synced.")
            }
            .listRowBackground(Theme.card)

            Section("Developer") {
                NavigationLink("Run evaluation") { EvalView(config: model.configStore.config) }
            }
            .listRowBackground(Theme.card)
        }
        .scrollContentBackground(.hidden)
        .background(Theme.mist.ignoresSafeArea())
        .tint(Theme.ink)
        .navigationTitle("Settings")
        .toolbar {
            ToolbarItem(placement: .topBarLeading) { EditButton() }
            ToolbarItem(placement: .confirmationAction) { Button("Done") { dismiss() } }
        }
        .onDisappear {
            if store.save(), sync.email != nil { Task { await sync.push(store.data) } }
        }
    }
}
