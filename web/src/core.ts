// Pure logic shared (by behaviour) with ios/Core/Sources/VoicebridgeCore/Core.swift.
// Both are tested against shared/vectors.json; change them together.

export type Speaker = "me" | "them";
export type Turn = { speaker: Speaker; text: string };
export type Profile = { name: string; people: string; places: string; style: string };
export type Tone = "neutral" | "warm" | "urgent" | "joking";
export type Config = {
  instructions: string;
  prompt_template: string;
  candidate_count: number;
  context_turns: number;
  max_context_chars: number;
  cloud_model: string;
  tts_model: string;
  tts_voice: string;
  debounce_ms: number;
};
export type PromptInput = { typed: string; partner: string; turns: Turn[]; profile: Profile; phrases: string[] };
export type Option = { text: string; literal: boolean };

/** Length in Unicode code points (matches Swift's unicodeScalars.count). */
const len = (s: string) => [...s].length;

export function fillTemplate(template: string, vars: Record<string, string>): string {
  return template.replace(/\{\{(\w+)\}\}/g, (m, key: string) => (key in vars ? vars[key] : m));
}

export function trimTurns(turns: Turn[], maxTurns: number, maxChars: number): Turn[] {
  const kept = turns.slice(-maxTurns);
  const total = () => kept.reduce((n, t) => n + len(t.text), 0);
  while (kept.length > 1 && total() > maxChars) kept.shift();
  if (kept.length === 1 && len(kept[0].text) > maxChars) {
    kept[0] = { ...kept[0], text: [...kept[0].text].slice(-maxChars).join("") };
  }
  return kept;
}

const head = (s: string, n: number) => [...s].slice(0, n).join("");
const tail = (s: string, n: number) => [...s].slice(-n).join("");

export function buildPrompt(input: PromptInput, cfg: Config): string {
  // Every field is capped; conversation turns get whatever budget is left, so the prompt stays bounded.
  const p = input.profile;
  const profile = [
    ["Name", p.name],
    ["People", p.people],
    ["Places", p.places],
    ["Style", p.style],
  ]
    .filter(([, v]) => v.trim())
    .map(([k, v]) => `${k}: ${head(v.trim(), 150)}`)
    .join("\n");
  const phrases = input.phrases.slice(0, 10).map((ph) => head(ph, 80)).join("; ");
  const partner = tail(input.partner.trim(), 300); // the latest words matter most
  const typed = head(input.typed.trim(), 200);
  // The partner's latest line is shown on its own; don't repeat it as the last turn.
  let turns = input.turns;
  const last = turns[turns.length - 1];
  if (last && last.speaker === "them" && last.text.trim() === input.partner.trim()) turns = turns.slice(0, -1);
  const budget = Math.max(0, cfg.max_context_chars - len(profile) - len(phrases) - len(partner) - len(typed));
  const turnText = trimTurns(turns, cfg.context_turns, budget)
    .map((t) => `${t.speaker === "me" ? "Me" : "Them"}: ${t.text}`)
    .join("\n");
  return fillTemplate(cfg.prompt_template, {
    profile: profile || "(none)",
    phrases: phrases || "(none)",
    turns: turnText || "(none)",
    partner: partner || "(nothing yet)",
    typed,
    n: String(cfg.candidate_count),
  });
}

/** Fixed rules + examples, sent as the session's system instructions. */
export function buildInstructions(cfg: Config): string {
  return fillTemplate(cfg.instructions, { n: String(cfg.candidate_count) });
}

export function normalize(s: string): string {
  return s
    .toLowerCase()
    .replace(/[^\p{L}\p{N}\s]/gu, "")
    .replace(/\s+/g, " ")
    .trim();
}

export function candidateOptions(raw: string, typed: string, n: number): Option[] {
  const literal = typed.trim();
  const seen = new Set([normalize(literal)]);
  const out: Option[] = [];
  for (const line of raw.split("\n")) {
    const text = line
      .replace(/\*\*|__/g, "") // markdown emphasis
      .replace(/^\s*(?:[-*•]|\d+[.)])\s+/u, "") // list markers need a space after: keeps "4.30 is fine."
      .trim()
      .replace(/^["“”']+|["“”']+$/gu, "")
      .trim();
    const key = normalize(text);
    // Skip empty/punctuation-only lines, preambles ("Here are 3 sentences:") and duplicates.
    if (!key || text.endsWith(":") || seen.has(key)) continue;
    seen.add(key);
    out.push({ text, literal: false });
    if (out.length === n) break;
  }
  if (literal) out.push({ text: literal, literal: true });
  return out;
}

export function hitAtK(texts: string[], expected: string, k: number): boolean {
  const want = normalize(expected);
  return texts.slice(0, k).some((t) => normalize(t) === want);
}

export function keystrokeSavings(keysTyped: number, spoken: string): { saved: number; total: number } {
  const total = len(spoken);
  return { saved: Math.max(0, total - keysTyped), total };
}

export function voicePath(a: {
  tone: Tone;
  hasPersonalVoice: boolean;
  cloudVoiceOn: boolean;
  online: boolean;
}): "local" | "localTone" | "cloud" {
  if (a.tone === "neutral") return "local";
  if (a.hasPersonalVoice) return "localTone";
  return a.cloudVoiceOn && a.online ? "cloud" : "localTone";
}

const PROSODY: Record<Tone, { rate: number; pitch: number }> = {
  neutral: { rate: 1, pitch: 1 },
  warm: { rate: 0.9, pitch: 0.95 },
  urgent: { rate: 1.15, pitch: 1.1 },
  joking: { rate: 1.05, pitch: 1.15 },
};
export const toneProsody = (t: Tone) => PROSODY[t];


export function topPhrases(saved: string[], counts: Record<string, number>, limit: number): string[] {
  const learned = Object.entries(counts)
    .filter(([text, n]) => n >= 2 && !saved.includes(text))
    .sort(([a, x], [b, y]) => y - x || (a < b ? -1 : a > b ? 1 : 0))
    .map(([text]) => text);
  return [...saved, ...learned].slice(0, limit);
}

const round2 = (x: number) => Math.round(x * 100) / 100;

export function summarizeEval(
  rs: { hit: boolean; ms: number; source: string; typedKeys: number; expected: string }[],
): { n: number; hitRate: number; avgMs: number; savedPct: number; onDevicePct: number } {
  const n = rs.length;
  if (n === 0) return { n: 0, hitRate: 0, avgMs: 0, savedPct: 0, onDevicePct: 0 };
  const hits = rs.filter((r) => r.hit);
  const saved = hits.reduce((s, r) => s + keystrokeSavings(r.typedKeys, r.expected).saved, 0);
  const total = hits.reduce((s, r) => s + len(r.expected), 0);
  return {
    n,
    hitRate: round2(hits.length / n),
    avgMs: Math.round(rs.reduce((s, r) => s + r.ms, 0) / n),
    savedPct: total ? round2(saved / total) : 0,
    onDevicePct: round2(rs.filter((r) => r.source === "on-device").length / n),
  };
}

/**
 * Sync merge for profile + phrases (last write wins). Never push on a tie: pushing re-stamps the
 * cloud copy as "newest" and could overwrite a newer offline edit made on another device.
 */
export function syncAction(a: { remoteExists: boolean; remoteAt: number; localAt: number; dirty: boolean }): "pull" | "push" | "none" {
  if (!a.remoteExists) return "push";
  if (a.remoteAt > a.localAt) return "pull";
  return a.dirty ? "push" : "none";
}
