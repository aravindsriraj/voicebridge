import {
  createUserWithEmailAndPassword,
  getAuth,
  onAuthStateChanged,
  signInWithEmailAndPassword,
  signOut,
  type User,
} from "firebase/auth";
import { doc, getDoc, getFirestore, serverTimestamp, setDoc, type Timestamp } from "firebase/firestore";
import { app } from "./firebase";
import { syncAction } from "./core";
import type { LocalData } from "./store";

/**
 * Optional sync of profile + saved phrases between devices (users/{uid}). Loaded lazily.
 * Conversations and learned phrases are never synced. Last write wins by updatedAt.
 * ponytail: email/password keeps iOS free of extra SDKs; switch to Google sign-in if passwords prove a burden.
 */
const auth = getAuth(app);
const db = getFirestore(app);

export const user = (): User | null => auth.currentUser;
export const ready = new Promise<User | null>((resolve) => {
  const off = onAuthStateChanged(auth, (u) => {
    off();
    resolve(u);
  });
});

export async function signIn(email: string, password: string, create: boolean): Promise<void> {
  if (create) await createUserWithEmailAndPassword(auth, email, password);
  else await signInWithEmailAndPassword(auth, email, password);
}

export const signOutUser = () => signOut(auth);

/** Uploads profile + phrases; true on success (the caller then clears `dirty`). */
export async function push(data: LocalData): Promise<boolean> {
  const u = auth.currentUser;
  if (!u) return false;
  try {
    await setDoc(doc(db, "users", u.uid), { profile: data.profile, phrases: data.phrases, updatedAt: serverTimestamp() });
    return true;
  } catch {
    return false;
  }
}

/** Merge on sign-in/launch (see core syncAction). Mutates `data`; the caller saves it. */
export async function reconcile(data: LocalData): Promise<"pull" | "push" | "none"> {
  const u = auth.currentUser;
  if (!u) return "none";
  const snap = await getDoc(doc(db, "users", u.uid));
  const remote = snap.data() as { profile: LocalData["profile"]; phrases: string[]; updatedAt?: Timestamp } | undefined;
  const remoteAt = remote?.updatedAt?.toMillis() ?? 0;
  const action = syncAction({ remoteExists: !!remote, remoteAt, localAt: data.updatedAt ?? 0, dirty: !!data.dirty });
  if (action === "pull" && remote) {
    data.profile = remote.profile;
    data.phrases = remote.phrases;
    data.updatedAt = remoteAt;
    data.dirty = false;
  } else if (action === "push" && (await push(data))) {
    data.dirty = false;
  }
  return action;
}

/** Friendly message for the common sign-in errors. */
export function message(e: unknown): string {
  const code = (e as { code?: string }).code ?? "";
  if (code.includes("invalid-credential") || code.includes("wrong-password") || code.includes("user-not-found"))
    return "That email and password don't match an account.";
  if (code.includes("email-already-in-use")) return "An account with that email already exists. Sign in instead.";
  if (code.includes("weak-password")) return "Use a password of at least 6 characters.";
  if (code.includes("invalid-email")) return "That email address doesn't look right.";
  if (code.includes("operation-not-allowed")) return "Sign-in isn't switched on for this project yet.";
  return "Couldn't sync right now. Your phrases are still saved in this browser.";
}
