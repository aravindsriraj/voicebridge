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
  reply_template: string;
  structured_output: boolean;
  tiles_template: string;
  image_model: string;
  understand_template: string;
};
/** Something they typed and the sentence they then chose to speak ("sounds like me"). */
export type Learned = { typed: string; chosen: string };
export type PromptInput = {
  typed: string;
  partner: string;
  turns: Turn[];
  profile: Profile;
  phrases: string[];
  /** What a photo showed (Look), already read into text. */
  scene?: string;
  /** Current date and time, e.g. "Tuesday 24 November 2026, 3:40 pm". */
  now?: string;
  /** Their own past typed→chosen pairs; the closest few become examples. */
  learned?: Learned[];
  /** Labels of their personal picture tiles. */
  words?: string[];
  /** Built-in example bank (shared/examples.json); the closest two are shown with the request. */
  bank?: Learned[];
};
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
  return fillPrompt(cfg.prompt_template, input, cfg);
}

/** Replies to what the other person just said, before anything is typed. */
export function buildReplyPrompt(input: PromptInput, cfg: Config): string {
  return fillPrompt(cfg.reply_template, input, cfg);
}

/** Sentences from tapped picture tiles, in order. */
export function buildTilesPrompt(input: PromptInput, labels: string[], cfg: Config): string {
  const tiles = labels.slice(0, 12).map((l) => head(l.trim(), 30)).join(", ");
  return fillPrompt(cfg.tiles_template, { ...input, typed: "", learned: [], bank: [] }, cfg, { tiles });
}

const tokens = (s: string) => s.toLowerCase().split(/[^\p{L}\p{N}]+/u).filter(Boolean);

/** The k past pairs most like what they're typing now: whole words shared first, then shared prefixes, then newest. */
export function pickExamples(learned: Learned[], typed: string, k: number): Learned[] {
  const now = tokens(typed);
  if (now.length === 0) return [];
  return learned
    .map((pair, i) => {
      let score = 0;
      for (const t of tokens(pair.typed)) {
        if (now.includes(t)) score += 10;
        else if (now.some((u) => len(t) >= 2 && len(u) >= 2 && (t.startsWith(u) || u.startsWith(t)))) score += 1;
      }
      return { pair, i, score };
    })
    .filter((x) => x.score > 0)
    .sort((a, b) => b.score - a.score || a.i - b.i)
    .slice(0, k)
    .map((x) => x.pair);
}

/** Adds a typed→chosen pair at the front (replacing the same typing), capped; skips empty or unexpanded ones. */
export function recordLearned(learned: Learned[], typed: string, chosen: string, max: number): Learned[] {
  const t = typed.trim();
  const c = chosen.trim();
  if (!t || !c || normalize(t) === normalize(c)) return learned;
  const rest = learned.filter((p) => normalize(p.typed) !== normalize(t));
  return [{ typed: head(t, 40), chosen: head(c, 120) }, ...rest].slice(0, max);
}

function fillPrompt(template: string, input: PromptInput, cfg: Config, extra: Record<string, string> = {}): string {
  // Every field is capped; conversation turns get whatever budget is left, so the prompt stays bounded.
  const p = input.profile;
  const profileLines = [
    ["Name", p.name],
    ["People", p.people],
    ["Places", p.places],
    ["Style", p.style],
  ]
    .filter(([, v]) => v.trim())
    .map(([k, v]) => `${k}: ${head(v.trim(), 150)}`)
    .join("\n");
  const words = (input.words ?? []).slice(0, 10).map((w) => head(w.trim(), 30)).filter(Boolean).join("; ");
  const profile = [profileLines, words ? `Their words: ${words}` : ""].filter(Boolean).join("\n");
  const pair = (p: Learned) => `"${p.typed}" → "${p.chosen}"`;
  const theirs = pickExamples(input.learned ?? [], input.typed, 3);
  const similar = pickExamples(
    (input.bank ?? []).filter((b) => !theirs.some((t) => normalize(t.typed) === normalize(b.typed))),
    input.typed,
    2,
  );
  const examples = [
    theirs.length ? `Their own past examples:\n${theirs.map(pair).join("\n")}` : "",
    similar.length ? `Examples of similar typing:\n${similar.map(pair).join("\n")}` : "",
  ]
    .filter(Boolean)
    .join("\n");
  const phrases = input.phrases.slice(0, 10).map((ph) => head(ph, 80)).join("; ");
  const partner = tail(input.partner.trim(), 300); // the latest words matter most
  const typed = head(input.typed.trim(), 200);
  const scene = input.scene?.trim() ? `In view: ${head(input.scene.trim(), 400)}` : "";
  const now = input.now?.trim() ? `Now: ${head(input.now.trim(), 300)}` : ""; // time, and upcoming events on iPhone
  // The partner's latest line is shown on its own; don't repeat it as the last turn.
  let turns = input.turns;
  const last = turns[turns.length - 1];
  if (last && last.speaker === "them" && last.text.trim() === input.partner.trim()) turns = turns.slice(0, -1);
  const budget = Math.max(
    0,
    cfg.max_context_chars - len(profile) - len(phrases) - len(partner) - len(typed) - len(scene) - len(now) - len(examples),
  );
  const turnText = trimTurns(turns, cfg.context_turns, budget)
    .map((t) => `${t.speaker === "me" ? "Me" : "Them"}: ${t.text}`)
    .join("\n");
  return fillTemplate(template, {
    profile: profile || "(none)",
    phrases: phrases || "(none)",
    turns: turnText || "(none)",
    partner: partner || "(nothing yet)",
    typed,
    scene,
    now,
    examples,
    n: String(cfg.candidate_count),
    ...extra,
  });
}

const OUTPUT_PLAIN = "- Write exactly {{n}} sentences, one per line, as they would say them. No numbering, no quotes, no other text.";
const OUTPUT_JSON =
  '- Write exactly {{n}} sentences as they would say them, plainest first. Answer only with JSON: {"sentences": [the sentences], "urgent": true or false}. Urgent is true only for pain, breathing, falls or emergencies.';

/** Fixed rules + examples, sent as the session's system instructions; the output rule matches the format asked for. */
export function buildInstructions(cfg: Config, structured: boolean): string {
  const rule = structured ? OUTPUT_JSON : OUTPUT_PLAIN;
  const filled = fillTemplate(cfg.instructions, { output: rule, n: String(cfg.candidate_count) }).replace(
    /\{\{n\}\}/g,
    String(cfg.candidate_count),
  );
  return structured ? examplesAsJSON(filled) : filled;
}

const quote = (s: string) => `"${s.replace(/\\/g, "\\\\").replace(/"/g, '\\"')}"`;

/** Examples shown in the shape the answer must take: each example's sentence lines become one JSON line. */
export function examplesAsJSON(text: string): string {
  const lines = text.split("\n");
  const out: string[] = [];
  for (let i = 0; i < lines.length; i++) {
    out.push(lines[i]);
    if (!/^The other person said: .* They typed: /.test(lines[i])) continue;
    const sentences: string[] = [];
    while (i + 1 < lines.length && lines[i + 1].trim()) sentences.push(lines[++i].trim());
    out.push(`{"sentences": [${sentences.map(quote).join(", ")}], "urgent": false}`);
  }
  return out.join("\n");
}

export function normalize(s: string): string {
  return s
    .toLowerCase()
    .replace(/[^\p{L}\p{N}\s]/gu, "")
    .replace(/\s+/g, " ")
    .trim();
}

export function candidateOptions(raw: string, typed: string, n: number): Option[] {
  return suggestionOptions(raw.split("\n"), typed, n);
}

/** Cleans model sentences into tiles: no markers/quotes/preambles/duplicates/echo of the typed text; typed text last. */
export function suggestionOptions(sentences: string[], typed: string, n: number): Option[] {
  const literal = typed.trim();
  const seen = new Set([normalize(literal)]);
  const out: Option[] = [];
  for (const line of sentences) {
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

/** Structured suggestions `{sentences, urgent}` from a model response; null when there's no usable JSON. */
export function parseSuggestions(raw: string): { sentences: string[]; urgent: boolean } | null {
  const start = raw.indexOf("{");
  const end = raw.lastIndexOf("}");
  if (start < 0 || end < start) return null;
  let obj: unknown;
  try {
    obj = JSON.parse(raw.slice(start, end + 1));
  } catch {
    return null;
  }
  const o = obj as { sentences?: unknown; urgent?: unknown };
  if (!Array.isArray(o.sentences)) return null;
  const sentences = o.sentences
    .filter((x): x is string => typeof x === "string")
    .map((x) => x.trim())
    .filter(Boolean)
    .slice(0, 3);
  return sentences.length ? { sentences, urgent: o.urgent === true } : null;
}

/** Sentences already complete in a streamed, unfinished JSON response (closing quote arrived). */
export function partialSentences(rawSoFar: string): string[] {
  const key = rawSoFar.indexOf('"sentences"');
  if (key < 0) return [];
  let i = rawSoFar.indexOf("[", key);
  if (i < 0) return [];
  const out: string[] = [];
  for (i++; i < rawSoFar.length; i++) {
    const c = rawSoFar[i];
    if (c === "]") break;
    if (c !== '"') continue;
    let j = i + 1;
    while (j < rawSoFar.length && rawSoFar[j] !== '"') j += rawSoFar[j] === "\\" ? 2 : 1;
    if (j >= rawSoFar.length) break; // string still streaming
    try {
      const text = (JSON.parse(rawSoFar.slice(i, j + 1)) as string).trim();
      if (text) out.push(text);
    } catch {
      // malformed escape: skip
    }
    i = j;
  }
  return out;
}

const CUES = new Set(["txt", "text", "tell", "msg"]);

/** "tell mna tired" -> "Meena": a cue word first, then a name (full, prefix, or letters-in-order of ≥3). */
export function carerCue(typed: string, names: string[]): string | null {
  const [cue, who] = typed.trim().toLowerCase().split(/\s+/);
  if (!cue || !CUES.has(cue) || !who || [...who].length < 3) return null;
  const inOrder = (w: string, n: string) => {
    let k = 0;
    for (const ch of n) if (ch === w[k]) k++;
    return k === w.length;
  };
  return (
    names.find((name) => {
      const n = name.toLowerCase();
      return n === who || n.startsWith(who) || (n[0] === who[0] && inOrder(who, n));
    }) ?? null
  );
}

// ---------- Understand: the other person's line as key words and one plain sentence ----------

export function buildUnderstandPrompt(partner: string, cfg: Config): string {
  return fillTemplate(cfg.understand_template, { partner: partner.trim() });
}

/** Key words as shown: trimmed, no surrounding punctuation, 1–3 words of at most 24 characters, no repeats, at most 4. */
export function cleanKeyWords(words: string[]): string[] {
  const out: string[] = [];
  for (const w of words) {
    const t = w.replace(/\s+/g, " ").trim().replace(/^[\s.,!?;:"'“”‘’]+|[\s.,!?;:"'“”‘’]+$/g, "");
    if (!t || len(t) > 24 || t.split(" ").length > 3) continue;
    if (out.some((o) => o.toLowerCase() === t.toLowerCase())) continue;
    out.push(t);
    if (out.length === 4) break;
  }
  return out;
}

/** `{simple, words}` from a structured response; null when it isn't usable JSON. */
export function parseUnderstand(raw: string): { simple: string; words: string[] } | null {
  try {
    const j = JSON.parse(raw) as { simple?: unknown; words?: unknown };
    const simple = typeof j.simple === "string" ? j.simple.trim() : "";
    const words = cleanKeyWords(Array.isArray(j.words) ? j.words.filter((w): w is string => typeof w === "string") : []);
    return simple || words.length ? { simple, words } : null;
  } catch {
    return null;
  }
}

/** The tile for a key word: same label, its singular ("doctors"), or one of its words ("your doctor"). */
export function matchTile(word: string, tiles: { id: string; label: string }[]): string | null {
  const w = word.trim().toLowerCase();
  const tokens = w.split(/\s+/).reverse(); // the last word is usually the noun
  const forms = [w, ...tokens].flatMap((t) => (t.length > 3 && t.endsWith("s") ? [t, t.slice(0, -1)] : [t]));
  for (const f of forms) {
    const hit = tiles.find((t) => t.label.toLowerCase() === f);
    if (hit) return hit.id;
  }
  return null;
}

/** Where a picture drawn for a key word is kept: "w-physio-clinic". */
export const wordTileId = (word: string) =>
  "w-" + word.toLowerCase().replace(/[^a-z0-9]+/g, "-").replace(/^-+|-+$/g, "");

/** Changes of plan and times read better as words: a drawing of "moved" shows someone moving house. */
const NO_DRAW = new Set(["moved", "cancelled", "canceled", "postponed", "changed", "late", "early", "soon", "later", "now", "today", "tomorrow", "tonight", "yesterday", "morning", "afternoon", "evening", "week", "weekend", "twice", "again"]);

/** Worth drawing: a common word. Not times ("3 pm"), and not names, days or places (capitalised): a drawn face for
 *  "Meena" would mislead, so those stay word cards. */
export const canDraw = (word: string) => {
  const w = word.trim();
  return !/\d/.test(w) && len(w) >= 2 && w[0] === w[0].toLowerCase() && wordTileId(w) !== "w-" && !NO_DRAW.has(w.toLowerCase());
};

/** Eval: every must-have ("physio, Thursday, 3") appears in the key words; "a|b" accepts either. Spaces ignored ("3pm"). */
export function understandHit(words: string[], expected: string): boolean {
  const flat = (t: string) => t.toLowerCase().replace(/\s+/g, "");
  const got = flat(words.join("|"));
  return words.length > 0 && expected.split(",").every((must) => must.split("|").some((alt) => got.includes(flat(alt))));
}

const NUMBER_WORDS = ["zero", "one", "two", "three", "four", "five", "six", "seven", "eight", "nine", "ten", "eleven", "twelve"];
/** "3" or "3:30" was said as digits or as a word ("three"). */
function saidNumber(token: string, said: string): boolean {
  const n = token.match(/\d+/)![0];
  return new RegExp(`\\b${n}\\b`).test(said) || new RegExp(`\\b${NUMBER_WORDS[Number(n)] ?? "-"}\\b`).test(said)
    || (n === "20" && said.includes("twenty")) || (n === "30" && said.includes("thirty"));
}

const FILLER = new Set(["the", "a", "an", "your", "my", "our", "his", "her", "their", "you", "i", "me", "we", "he", "she", "they", "it",
  "is", "are", "was", "were", "am", "be", "been", "will", "would", "can", "could", "should", "shall", "do", "does", "did", "have", "has", "had", "to", "of", "and", "or", "but", "with", "for", "on", "in", "at", "what", "how", "why", "who", "this", "that", "there", "here", "so", "then", "just", "very"]);

/** Only key words that were actually said: a made-up name ("Emma") would mislead the person most relying on it.
 *  Times may be rewritten ("three" → "3 pm"); filler alone ("you") is dropped. The start of the sentence is
 *  capitalised anyway, so a word found there is lower-cased. */
export function groundedKeyWords(words: string[], said: string): string[] {
  const s = said.toLowerCase();
  return words
    .filter((w) => {
      // "3:30": only the hour has to have been said ("half past three").
      const real = w.toLowerCase().replace(/(\d+):\d+/g, "$1").split(/[^\p{L}\p{N}]+/u).filter((t) => t && !FILLER.has(t));
      return real.length > 0 && real.every((t) => (/\d/.test(t) ? saidNumber(t, s) : t === "am" || t === "pm" || s.includes(t)));
    })
    .map((w) => {
      // Casing as it was said ("MEENA", "Physio" → "Meena", "physio"): names stay capitalised, other words don't,
      // which decides whether a picture may be drawn. Not found, or at the sentence start: ALL CAPS → lower case.
      const i = s.indexOf(w.toLowerCase());
      if (i > 0) return said.slice(i, i + w.length);
      return /\p{L}{2}/u.test(w) && w === w.toUpperCase() ? w.toLowerCase() : w;
    });
}
