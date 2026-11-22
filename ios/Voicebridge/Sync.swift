import FirebaseAuth
import FirebaseFirestore
import Foundation
import VoicebridgeCore

/// Optional sync of profile + saved phrases between devices (users/{uid}).
/// Conversations and learned phrases are never synced. Last write wins by updatedAt.
/// ponytail: email/password avoids the GoogleSignIn SDK; switch to Google sign-in if passwords prove a burden.
@MainActor
final class Sync: ObservableObject {
    @Published private(set) var email: String?
    @Published var note = ""

    private var db: Firestore { Firestore.firestore() }

    init() { email = Auth.auth().currentUser?.email }

    func signIn(email: String, password: String, create: Bool, store: LocalStore) async {
        do {
            let result = create
                ? try await Auth.auth().createUser(withEmail: email, password: password)
                : try await Auth.auth().signIn(withEmail: email, password: password)
            self.email = result.user.email
            note = ""
            await reconcile(store)
        } catch {
            note = Self.message(error)
        }
    }

    func signOut() {
        try? Auth.auth().signOut()
        email = nil
    }

    /// Uploads profile + phrases and clears `dirty` on success; a failed upload stays dirty for next launch.
    func push(_ store: LocalStore) async {
        guard let uid = Auth.auth().currentUser?.uid else { return }
        let data = store.data
        let profile = ["name": data.profile.name, "people": data.profile.people,
                       "places": data.profile.places, "style": data.profile.style]
        do {
            try await db.collection("users").document(uid).setData(
                ["profile": profile, "phrases": data.phrases, "updatedAt": FieldValue.serverTimestamp()])
            store.data.dirty = false
            store.save(markEdited: false)
        } catch {}
    }

    /// Merge on sign-in/launch (see core syncAction): pull a newer cloud copy, push an unsynced edit.
    func reconcile(_ store: LocalStore) async {
        guard let uid = Auth.auth().currentUser?.uid else { return }
        // From the server: a stale cached copy must not overwrite newer local edits.
        guard let snap = try? await db.collection("users").document(uid).getDocument(source: .server) else { return }
        let remote = snap.data()
        let remoteAt = (remote?["updatedAt"] as? Timestamp)?.dateValue().timeIntervalSince1970 ?? 0
        switch syncAction(remoteExists: remote != nil, remoteAt: remoteAt,
                          localAt: store.data.updatedAt ?? 0, dirty: store.data.dirty ?? false) {
        case .pull:
            guard let p = remote?["profile"] as? [String: String], let phrases = remote?["phrases"] as? [String] else { return }
            store.data.profile = Profile(name: p["name"] ?? "", people: p["people"] ?? "",
                                         places: p["places"] ?? "", style: p["style"] ?? "")
            store.data.phrases = phrases
            store.data.updatedAt = remoteAt
            store.data.dirty = false
            store.save(markEdited: false)
        case .push:
            await push(store)
        case .none:
            break
        }
    }

    static func message(_ error: Error) -> String {
        switch AuthErrorCode(rawValue: (error as NSError).code) {
        case .wrongPassword, .userNotFound, .invalidCredential: "That email and password don't match an account."
        case .emailAlreadyInUse: "An account with that email already exists. Sign in instead."
        case .weakPassword: "Use a password of at least 6 characters."
        case .invalidEmail: "That email address doesn't look right."
        case .operationNotAllowed: "Sign-in isn't switched on for this project yet."
        default: "Couldn't sync right now. Your phrases are still saved on this iPhone."
        }
    }
}
