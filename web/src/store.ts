import type { Learned, Profile } from "./core";

/** Profile, saved phrases and spoken-sentence counts: this browser only. Conversation is never stored. */
export type LocalData = {
  profile: Profile;
  phrases: string[];
  spokenCounts: Record<string, number>;
  /** ms; last edit of profile/phrases, for last-write-wins sync. */
  updatedAt?: number;
  /** An edit not yet uploaded (sync pushes only real, unsynced edits). */
  dirty?: boolean;
  /** Personal picture tiles (pictures in tile-store.ts). This browser only: never synced. */
  myTiles?: { id: string; label: string; group: string }[];
  /** "Sounds like me": what they typed and the sentence they chose. This browser only: never synced. */
  learned?: Learned[];
};
export type Settings = {
  onboarded: boolean;
  cloudSuggestions: boolean;
  cloudVoice: boolean;
  synced?: boolean;
  /** Best quality: Gemini in the cloud answers first, the on-device model is the backup. Implies cloudSuggestions. */
  bestQuality?: boolean;
  /** Help me understand: key words and a plain sentence for what the other person said. On unless switched off. */
  understand?: boolean;
};

// Same starter phrases as the iOS app (ios/Voicebridge/LocalStore.swift).
const STARTERS = ["Yes.", "No.", "Thank you.", "Please wait, I'm typing.", "Can you repeat that?", "I need help."];
const DATA_KEY = "voicebridge.data";
const SETTINGS_KEY = "voicebridge.settings";

function read<T extends object>(key: string, fallback: T): T {
  try {
    const raw = localStorage.getItem(key);
    return raw ? { ...fallback, ...JSON.parse(raw) } : fallback;
  } catch {
    return fallback; // private window, blocked storage, corrupt JSON
  }
}

function write(key: string, value: unknown): void {
  try {
    localStorage.setItem(key, JSON.stringify(value));
  } catch {
    // storage unavailable: keep working in memory
  }
}

export const loadLocal = (): LocalData =>
  read(DATA_KEY, {
    profile: { name: "", people: "", places: "", style: "" },
    phrases: [...STARTERS],
    spokenCounts: {} as Record<string, number>,
  });
export const saveLocal = (d: LocalData) => write(DATA_KEY, d);
export const loadSettings = (): Settings =>
  read(SETTINGS_KEY, { onboarded: false, cloudSuggestions: false, cloudVoice: false });
export const saveSettings = (s: Settings) => write(SETTINGS_KEY, s);
