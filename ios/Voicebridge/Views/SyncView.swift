import SwiftUI

/// "Use Voicebridge on all your devices": its own sheet, reached from the header — not buried in Settings.
struct SyncView: View {
    @ObservedObject var sync: Sync
    let store: LocalStore
    @Environment(\.dismiss) private var dismiss
    @State private var email = ""
    @State private var password = ""
    @State private var creating = false
    @State private var busy = false
    @FocusState private var focus: Field?
    private enum Field { case email, password }

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(alignment: .leading, spacing: 16) {
                    if let signedIn = sync.email {
                        HStack(spacing: 12) {
                            Image(systemName: "checkmark.circle.fill").font(.title).foregroundStyle(Theme.sage)
                            VStack(alignment: .leading) {
                                Text(signedIn).font(.headline).foregroundStyle(Theme.ink)
                                Text("Profile and phrases stay the same on the web app and here.")
                                    .font(.footnote).foregroundStyle(Theme.inkSoft)
                            }
                        }
                        Button("Sign out") { sync.signOut() }
                            .buttonStyle(.bordered)
                    } else {
                        Text(creating ? "Create an account to keep your profile and quick phrases the same on the web app and here."
                                      : "Sign in to keep your profile and quick phrases the same on the web app and here.")
                            .foregroundStyle(Theme.inkSoft)
                        labeled("Email") {
                            TextField("", text: $email)
                                .textContentType(.username).keyboardType(.emailAddress)
                                .textInputAutocapitalization(.never).autocorrectionDisabled()
                                .focused($focus, equals: .email).submitLabel(.next)
                                .onSubmit { focus = .password }
                        }
                        labeled("Password") {
                            SecureField("", text: $password)
                                .textContentType(creating ? .newPassword : .password)
                                .focused($focus, equals: .password).submitLabel(.go)
                                .onSubmit { submit() }
                        }
                        if !sync.note.isEmpty {
                            Text(sync.note).font(.footnote).foregroundStyle(Theme.rust)
                        }
                        Button(action: submit) {
                            Text(busy ? "One moment…" : creating ? "Create account" : "Sign in")
                                .font(.headline).foregroundStyle(Theme.card)
                                .frame(maxWidth: .infinity, minHeight: 50)
                                .background(Theme.ink, in: Capsule())
                        }
                        .buttonStyle(.plain)
                        .disabled(busy)
                        Button(creating ? "I already have an account" : "New here? Create an account") {
                            creating.toggle()
                            sync.note = ""
                        }
                        .frame(maxWidth: .infinity)
                        .foregroundStyle(Theme.ink)
                    }
                    Text("Only your profile and quick phrases sync. Conversations and learned phrases are never synced or saved online.")
                        .font(.footnote).foregroundStyle(Theme.inkSoft)
                }
                .padding(20)
            }
            .background(Theme.mist.ignoresSafeArea())
            .navigationTitle(sync.email == nil ? "Use on all your devices" : "Sync is on")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar { ToolbarItem(placement: .confirmationAction) { Button("Done") { dismiss() } } }
            .onAppear { if sync.email == nil { focus = .email } }
        }
        .tint(Theme.ink)
        .presentationDetents([.medium, .large])
    }

    private func submit() {
        guard !email.isEmpty, !password.isEmpty else {
            sync.note = "Enter your email and a password."
            return
        }
        busy = true
        Task {
            await sync.signIn(email: email, password: password, create: creating, store: store)
            busy = false
        }
    }

    private func labeled<Content: View>(_ label: String, @ViewBuilder _ field: () -> Content) -> some View {
        VStack(alignment: .leading, spacing: 6) {
            Text(label).font(.subheadline.weight(.semibold)).foregroundStyle(Theme.inkSoft)
            field()
                .font(.body)
                .padding(12)
                .background(Theme.card, in: RoundedRectangle(cornerRadius: 12, style: .continuous))
        }
    }
}
