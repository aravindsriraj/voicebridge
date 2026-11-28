import { buildPrompt, buildReplyPrompt, buildTilesPrompt, canDraw, matchTile, normalize, wordTileId, recordLearned, keystrokeSavings, topPhrases, type Config, type Option, type Tone, type Turn } from "./core";
import { initOnDevice, makeGenerate, makeUnderstand, onDeviceAvailability, onDeviceImageAvailability, type Generate, type Source } from "./ai";
import { readScene, SCENE_TTL_MS, type Scene } from "./look";
import { createLatest } from "./latest";
import { Listener, listenLanguage } from "./listen";
import { loadLocal, loadSettings, saveLocal, saveSettings, type LocalData, type Settings } from "./store";
import { suggest } from "./suggest";
import { speak, stopSpeaking } from "./voice";
import { builtInTiles, wordPictures, MY_GROUP, TILE_GROUPS, TILE_STYLE, tilesKey, type InputMode, type Tile } from "./tiles";
import { squareJpeg, tileStore } from "./tile-store";
import EXAMPLE_BANK from "../../shared/examples.json";
import { makeTileImage } from "./tile-art";

const WORD_PICTURES = wordPictures();

/** The web app: same loop as iOS — type, pick a sentence, it's spoken. Nothing speaks without a click. */

type Availability = Awaited<ReturnType<typeof onDeviceAvailability>>;

const TONES: { tone: Tone; label: string; icon: string }[] = [
  { tone: "neutral", label: "Plain", icon: "bubble" },
  { tone: "warm", label: "Warm", icon: "heart" },
  { tone: "urgent", label: "Urgent", icon: "bang" },
  { tone: "joking", label: "Playful", icon: "smile" },
];

/** Where sentences are made: Private = on-device only; Balanced = cloud when on-device isn't available; Best = cloud first. */
const AI_MODES = [
  { value: "private", title: "Private", text: "Only in this browser. Nothing you type leaves it." },
  { value: "balanced", title: "Balanced", text: "In this browser first; Gemini in the cloud only when it can't." },
  { value: "best", title: "Best quality", text: "Gemini in the cloud first, this browser as backup. What you type goes to Google." },
];

const ICONS: Record<string, string> = {
  gear: '<path d="M12 15.5a3.5 3.5 0 1 0 0-7 3.5 3.5 0 0 0 0 7Z"/><path d="M19.4 15a1.7 1.7 0 0 0 .3 1.8l.1.1a2 2 0 1 1-2.8 2.8l-.1-.1a1.7 1.7 0 0 0-1.8-.3 1.7 1.7 0 0 0-1 1.5V21a2 2 0 1 1-4 0v-.1a1.7 1.7 0 0 0-1.1-1.5 1.7 1.7 0 0 0-1.8.3l-.1.1a2 2 0 1 1-2.8-2.8l.1-.1a1.7 1.7 0 0 0 .3-1.8 1.7 1.7 0 0 0-1.5-1H3a2 2 0 1 1 0-4h.1a1.7 1.7 0 0 0 1.5-1.1 1.7 1.7 0 0 0-.3-1.8l-.1-.1a2 2 0 1 1 2.8-2.8l.1.1a1.7 1.7 0 0 0 1.8.3H9a1.7 1.7 0 0 0 1-1.5V3a2 2 0 1 1 4 0v.1a1.7 1.7 0 0 0 1 1.5 1.7 1.7 0 0 0 1.8-.3l.1-.1a2 2 0 1 1 2.8 2.8l-.1.1a1.7 1.7 0 0 0-.3 1.8V9a1.7 1.7 0 0 0 1.5 1H21a2 2 0 1 1 0 4h-.1a1.7 1.7 0 0 0-1.5 1Z"/>',
  lock: '<rect x="5" y="11" width="14" height="10" rx="2"/><path d="M8 11V7a4 4 0 0 1 8 0v4"/>',
  cloud: '<path d="M17.5 19H8a5 5 0 1 1 .9-9.9A6 6 0 0 1 20 11a4 4 0 0 1-2.5 8Z"/>',
  warn: '<path d="M12 3 2 20h20L12 3Z"/><path d="M12 10v4M12 17h.01"/>',
  speaker: '<path d="M4 9v6h4l5 4V5L8 9H4Z"/><path d="M16 9a3 3 0 0 1 0 6M18.5 6.5a7 7 0 0 1 0 11"/>',
  bubble: '<path d="M4 5h16v11H9l-5 4V5Z"/>',
  heart: '<path d="M12 20s-7-4.4-7-10a4 4 0 0 1 7-2.6A4 4 0 0 1 19 10c0 5.6-7 10-7 10Z"/>',
  bang: '<path d="M9 4v10M15 4v10M9 19h.01M15 19h.01"/>',
  smile: '<circle cx="12" cy="12" r="9"/><path d="M8.5 14a4 4 0 0 0 7 0M9 9.5h.01M15 9.5h.01"/>',
  x: '<path d="M7 7l10 10M17 7 7 17"/>',
  person: '<circle cx="12" cy="8" r="4"/><path d="M4 21a8 8 0 0 1 16 0"/>',
  pictures: '<rect x="3" y="3" width="7.5" height="7.5" rx="1.5"/><rect x="13.5" y="3" width="7.5" height="7.5" rx="1.5"/><rect x="3" y="13.5" width="7.5" height="7.5" rx="1.5"/><rect x="13.5" y="13.5" width="7.5" height="7.5" rx="1.5"/>',
  camera: '<path d="M4 8h3l2-3h6l2 3h3v11H4V8Z"/><circle cx="12" cy="13" r="3.5"/>',
  ear: '<path d="M6 8.5a6 6 0 1 1 12 0c0 3.5-3 4.5-3 7.5a3.5 3.5 0 0 1-6.6 1.6"/><path d="M9 9a3 3 0 0 1 6 0c0 1.5-1.5 2-1.5 3.5"/>',
};
const icon = (name: string) =>
  `<svg class="icon" viewBox="0 0 24 24" aria-hidden="true" fill="none" stroke="currentColor" stroke-width="2" stroke-linecap="round" stroke-linejoin="round">${ICONS[name]}</svg>`;
const esc = (s: string) => s.replace(/[&<>"']/g, (c) => `&#${c.charCodeAt(0)};`);
const len = (s: string) => [...s].length;

export async function mountApp(root: HTMLElement, cfg: Config): Promise<void> {
  const settings = loadSettings();
  const device = await onDeviceAvailability();
  if (!settings.onboarded) renderOnboarding(root, cfg, settings, device);
  else renderMain(root, cfg, settings, device, await listenLanguage());
}

// MARK: Onboarding

function renderOnboarding(root: HTMLElement, cfg: Config, settings: Settings, device: Availability) {
  const local = device !== "unavailable";
  root.innerHTML = `
    <main class="onboard">
      <h1>Voicebridge</h1>
      <div class="example" role="img" aria-label="Example: typing ok bt tird becomes: It was okay, but I'm tired.">
        <p class="example-typed">ok bt tird<span class="caret"></span></p>
        <p class="voice-line"><span class="bar"></span>It was okay, but I'm tired.</p>
      </div>
      <p class="lead">Type a few letters. Pick the sentence you mean. Voicebridge says it out loud.</p>
      ${
        local
          ? `<p class="private">${icon("lock")} Suggestions are made in this browser, even offline.${
              device === "available" ? "" : " The first start downloads the model once."
            }</p>`
          : `<div class="card">
              <p class="card-title">This browser can't make suggestions privately yet.</p>
              <p class="muted">You can use Google's cloud instead. What you type, the recent conversation, your profile, quick phrases and photos you use with Look are sent to make suggestions.</p>
              <label class="switch"><input type="checkbox" id="ob-cloud"> <span>Use Google's cloud for suggestions</span></label>
              <details><summary>Turn on Chrome's built-in AI instead</summary>
                <p class="muted">In Chrome 139 or later on a computer, open <code>chrome://flags/#prompt-api-for-gemini-nano-multimodal-input</code>, choose Enabled, then restart Chrome.</p>
              </details>
            </div>`
      }
      <div class="card">
        <label class="switch"><input type="checkbox" id="ob-voice"> <span><strong>Expressive cloud voice</strong></span></label>
        <p class="muted">A more natural voice from Google for Warm, Urgent and Playful. Only the sentence you choose is sent.</p>
      </div>
      <button class="primary" id="ob-start">Start talking</button>
      <p class="muted" id="ob-progress" aria-live="polite"></p>
    </main>`;
  const $ = <T extends HTMLElement>(id: string) => root.querySelector<T>(`#${id}`);
  $<HTMLButtonElement>("ob-start")!.addEventListener("click", async () => {
    settings.cloudSuggestions = $<HTMLInputElement>("ob-cloud")?.checked ?? false;
    settings.cloudVoice = $<HTMLInputElement>("ob-voice")!.checked;
    if (local) {
      // Must run inside this click (Chrome user-activation rule); the model may download once.
      const progress = $("ob-progress")!;
      try {
        await initOnDevice(cfg, (pct) => (progress.textContent = `Getting the on-device model ready: ${pct}%`));
      } catch {
        progress.textContent = "The on-device model isn't ready yet; it will keep downloading in the background.";
      }
    }
    settings.onboarded = true;
    saveSettings(settings);
    renderMain(root, cfg, settings, await onDeviceAvailability(), await listenLanguage());
  });
}

// MARK: Main

type ListenLang = Awaited<ReturnType<typeof listenLanguage>>;

function renderMain(root: HTMLElement, cfg: Config, settings: Settings, device: Availability, listen: ListenLang) {
  const data: LocalData = loadLocal();
  const latest = createLatest();
  let generate: Generate = makeGenerate(settings.cloudSuggestions, cfg, settings.bestQuality);
  let understand = makeUnderstand(settings.cloudSuggestions, cfg, settings.bestQuality);
  let initStarted = false;

  const s = {
    typed: "",
    partner: "",
    turns: [] as Turn[],
    options: [] as Option[],
    source: null as Source | "error" | null,
    thinking: false,
    status: "",
    keysTyped: 0,
    saved: 0,
    total: 0,
    tone: "neutral" as Tone,
    spoken: null as string | null,
    speaking: false,
    range: null as [number, number] | null,
    usedCloud: false,
    hearing: "",
    /** "reply": options answer what the other person said (nothing typed yet). */
    mode: "suggest" as "suggest" | "reply",
    /** The partner line the user already answered: no replies are offered for it again. */
    repliedTo: "",
    replies: null as { to: string; options: Option[] } | null,
    /** Look: a photo read into text; shapes suggestions until removed or 10 minutes pass. */
    scene: null as Scene | null,
    reading: false,
    /** Letters (typing) or Pictures (tapping tiles). */
    input: "letters" as InputMode,
    /** Tiles tapped so far, in order. */
    tapped: [] as Tile[],
    /** Help me understand: the other person's line as key words and one plain sentence. */
    understood: null as { to: string; simple: string; words: string[] } | null,
    understanding: "",
  };
  let tiles: Tile[] = builtInTiles();
  const pictures = tileStore();
  const myWords = () => (data.myTiles ?? []).map((t) => t.label);
  /** Personal tiles' pictures come back from IndexedDB as blob: URLs. */
  async function loadMine() {
    const st = await pictures;
    const mine: Tile[] = [];
    for (const t of data.myTiles ?? []) {
      const blob = await st.get(t.id).catch(() => undefined);
      if (blob) mine.push({ ...t, builtIn: false, src: URL.createObjectURL(blob) });
    }
    tiles.filter((t) => !t.builtIn).forEach((t) => URL.revokeObjectURL(t.src));
    tiles = [...builtInTiles(), ...mine];
    if (s.input === "pictures") renderBoard();
  }
  void loadMine();

  root.innerHTML = `
    <main class="app">
      <header class="top">
        <span id="chip"></span>
        <span class="top-actions">
          <span class="seg" id="mode" role="radiogroup" aria-label="Talk with">
            <button role="radio" data-mode="letters" aria-checked="true" aria-label="Letters">${icon("bubble")}<span>Letters</span></button>
            <button role="radio" data-mode="pictures" aria-checked="false" aria-label="Pictures">${icon("pictures")}<span>Pictures</span></button>
          </span>
          <button class="icon-btn" id="look" aria-label="Look: use a photo for suggestions" hidden>${icon("camera")}</button>
          <input type="file" id="look-file" accept="image/*" capture="environment" hidden>
          ${listen ? `<button class="listen" id="listen" aria-pressed="false">${icon("ear")}<span>Listen</span></button>` : ""}
          <button class="icon-btn account-btn" id="open-account" aria-label="Sync across your devices">${icon("person")}<span class="dot" hidden></span></button>
          <button class="icon-btn" id="open-settings" aria-label="Settings">${icon("gear")}</button>
        </span>
      </header>
      <section class="stage">
        <label class="said-field"><span>What did they say?</span>
          <input id="partner-input" placeholder="Type it and press Enter (optional)" autocomplete="off">
        </label>
        <div id="partner"></div>
        <div id="spoken" aria-live="polite"></div>
        <div id="scene"></div>
        <div id="strip"></div>
        <div id="options"></div>
        <p id="status" class="status" role="status"></p>
        <div id="board" hidden></div>
      </section>
      <footer class="dock">
        <div class="tones" role="radiogroup" aria-label="Tone for the next sentence">
          ${TONES.map(
            (t) =>
              `<button class="tone" role="radio" data-tone="${t.tone}" aria-label="${t.label}" aria-checked="${t.tone === "neutral"}">${icon(t.icon)}<span>${t.label}</span></button>`,
          ).join("")}
        </div>
        <div class="field">
          <textarea id="typed" rows="1" placeholder="Type here" autocomplete="off" autocapitalize="off" spellcheck="false" aria-label="Type a few letters"></textarea>
          <button class="icon-btn" id="clear" aria-label="Clear" hidden>${icon("x")}</button>
        </div>
        <p id="saved" class="muted"></p>
      </footer>
    </main>
    <dialog id="settings" aria-labelledby="settings-title"></dialog>
    <dialog id="account" class="compact" aria-labelledby="account-title"></dialog>
    <dialog id="add-tile" class="compact" aria-labelledby="add-tile-title"></dialog>`;

  const $ = <T extends HTMLElement>(id: string) => root.querySelector<T>(`#${id}`)!;
  const typedEl = $<HTMLTextAreaElement>("typed");
  const quick = () => topPhrases(data.phrases, data.spokenCounts, 10);

  // ---------- rendering ----------
  function renderChip() {
    const [text, ic, cls] =
      s.source === "cloud"
        ? ["Cloud", "cloud", "sky"]
        : s.source === "error"
          ? ["No suggestions", "warn", "rust"]
          : settings.bestQuality && !s.source
            ? ["Cloud first", "cloud", "sky"] // Best quality: the next request goes to Google first
            : s.source === "on-device" || device !== "unavailable"
            ? ["In this browser", "lock", "sage"]
            : settings.cloudSuggestions
              ? ["Cloud", "cloud", "sky"]
              : ["On-device AI off", "lock", "soft"];
    $("chip").innerHTML = `<span class="chip ${cls}" aria-label="Suggestions: ${text}">${icon(ic)}${text}</span>`;
  }

  function renderStage() {
    const sc = currentScene();
    $("scene").innerHTML = s.reading
      ? `<p class="thinking"><span class="spinner"></span>Reading the photo</p>`
      : sc
        ? `<div class="scene-chip"><img src="${sc.thumb}" alt=""><div><p class="small">${sc.via === "on-device" ? "Read in this browser" : "Looked with cloud"}</p><p class="scene-text">${esc(sc.text)}</p></div><button class="icon-btn" id="scene-remove" aria-label="Remove photo">${icon("x")}</button></div>`
        : "";
    $("partner").innerHTML = s.hearing
      ? `<p class="small listening-label">Listening</p><p class="partner live">${esc(s.hearing)}</p>`
      : s.partner
        ? `<p class="muted small">They said</p><p class="partner">${esc(s.partner)}</p>` + understandCard()
        : "";
    const showSpoken = s.spoken && (s.speaking || !s.typed.trim());
    if (showSpoken) {
      const t = s.spoken!;
      const [a, b] = s.speaking && s.range ? s.range : [t.length, t.length];
      $("spoken").innerHTML = `
        <div class="spoken ${s.speaking ? "active" : ""}">
          <span class="bar"></span>
          <div><p class="voice-line big">${esc(t.slice(0, a))}<mark>${esc(t.slice(a, b))}</mark><span class="${s.speaking ? "later" : ""}">${esc(t.slice(b))}</span></p>
          ${s.usedCloud ? `<p class="cloud-note">${icon("cloud")} Expressive voice from Google</p>` : ""}</div>
        </div>`;
    } else $("spoken").innerHTML = "";

    const pictures = s.input === "pictures";
    root.querySelector(".app")?.classList.toggle("tapped", pictures && s.tapped.length > 0);
    $("strip").innerHTML = pictures && s.tapped.length
      ? `<div class="strip">${s.tapped.map((t, i) => `<button class="strip-tile" data-index="${i}" aria-label="Remove ${esc(t.label)}"><img src="${t.src}" alt=""></button>`).join("")}<button class="icon-btn" id="strip-clear" aria-label="Clear pictures">${icon("x")}</button></div>`
      : "";
    const empty = !pictures && !s.typed.trim() && s.options.length === 0 && !s.thinking;
    const pictureHint =
      pictures && !s.tapped.length && !s.options.length && !s.thinking
        ? `<p class="hint">Tap pictures in order, like <strong>me</strong>, <strong>drink</strong>, <strong>tea</strong>. Your sentence appears here.</p>`
        : "";
    const replyLabel =
      s.mode === "reply" && !s.typed.trim() && (s.options.length || s.thinking)
        ? `<p class="reply-label">Reply to: “${esc(s.partner)}”</p>`
        : "";
    const tiles = empty
      ? (s.total === 0 ? `<p class="hint">Type a few letters, like “ok bt tird”, and pick the sentence you mean.</p>` : "") +
        quick()
          .slice(0, 8)
          .map((p) => tile({ text: p, literal: false }))
          .join("")
      : pictureHint + replyLabel +
        s.options.map(tile).join("") +
        (s.thinking && s.options.length === 0
          ? `<p class="thinking"><span class="spinner"></span>${s.mode === "reply" ? "Finding replies" : "Finding sentences"}</p>`
          : "");
    const opts = $("options");
    opts.innerHTML = tiles;
    opts.classList.toggle("stale", s.thinking && s.options.length > 0);
    $("status").textContent = s.status;
    $("saved").textContent = s.total ? `${s.saved} of ${s.total} letters saved` : "";
    $<HTMLButtonElement>("clear").hidden = !s.typed;
  }

  /** Key words with pictures (a large word card when there's none yet) and the line in plain words. */
  function understandCard() {
    if (s.understanding === s.partner) return `<p class="thinking small"><span class="spinner"></span>Making it simpler</p>`;
    const u = s.understood;
    if (!u || u.to !== s.partner) return "";
    const words = u.words
      .map((w) => {
        const src = pictureFor(w);
        const busy = drawing === wordTileId(w);
        return `<span class="kw${src ? "" : " word"}${busy ? " drawing" : ""}">${src ? `<img src="${src}" alt="">` : ""}<span>${esc(w)}</span></span>`;
      })
      .join("");
    return `<div class="understand" aria-label="In short: ${esc(u.words.join(", "))}. ${esc(u.simple)}">
      ${words ? `<div class="kws">${words}</div>` : ""}${u.simple ? `<p class="simple">${esc(u.simple)}</p>` : ""}</div>`;
  }

  function tile(o: Option) {
    return o.literal
      ? `<button class="tile literal" data-text="${esc(o.text)}" data-literal="1" aria-label="${esc(o.text)}, as ${s.input === "pictures" ? "tapped" : "typed"}"><span>${esc(o.text)}</span><small>Say as ${s.input === "pictures" ? "tapped" : "typed"}</small></button>`
      : `<button class="tile" data-text="${esc(o.text)}" aria-label="${esc(o.text)}"><span class="bar"></span><span class="voice-line">${esc(o.text)}</span>${icon("speaker")}</button>`;
  }

  // ---------- behaviour ----------
  let timer: number | undefined;
  /** Suggestions for what's typed; with nothing typed, replies to what the other person just said. */
  function scheduleSuggest() {
    clearTimeout(timer);
    if (s.input === "pictures") return scheduleTiles();
    const replyTo = !s.typed.trim() && s.partner && s.partner !== s.repliedTo ? s.partner : "";
    if (!s.typed.trim() && !replyTo) {
      Object.assign(s, { options: [], source: null, thinking: false, status: "", mode: "suggest" });
      renderStage();
      renderChip();
      return;
    }
    if (replyTo && s.replies?.to === replyTo) {
      // Typed, then cleared: bring the replies back without asking again.
      Object.assign(s, { options: s.replies.options, thinking: false, status: "", mode: "reply" });
      renderStage();
      return;
    }
    s.mode = replyTo ? "reply" : "suggest";
    timer = window.setTimeout(async () => {
      s.thinking = true;
      renderStage();
      const input = {
        typed: s.typed,
        partner: s.partner,
        turns: s.turns,
        profile: data.profile,
        phrases: quick(),
        scene: currentScene()?.text,
        words: myWords(),
        learned: data.learned ?? [],
        bank: EXAMPLE_BANK,
      };
      const fresh = () => s.input === "letters" && input.typed === s.typed && input.partner === s.partner;
      const prompt = replyTo ? buildReplyPrompt(input, cfg) : buildPrompt(input, cfg);
      const r = await latest.run(
        suggest(
          generate,
          input,
          cfg,
          (partial) => {
            if (!fresh() || !s.thinking) return; // stale stream
            s.options = partial; // shown dimmed until the full answer arrives
            renderStage();
          },
          prompt,
        ),
      );
      // Superseded, the text changed, or the user already spoke (replies must not come back after answering).
      if (!r || !fresh() || !s.thinking || (replyTo && s.repliedTo === replyTo)) return;
      if (replyTo && r.source !== "error") s.replies = { to: replyTo, options: r.options };
      Object.assign(s, { thinking: false, options: r.options, source: r.source });
      if (r.urgent && s.tone === "neutral") setTone("urgent"); // the user can still change it
      s.status =
        r.source !== "error"
          ? ""
          : device === "unavailable" && !settings.cloudSuggestions
            ? "This browser can't run the AI privately. You can still speak what you typed, or choose Balanced in Settings."
            : "Couldn't get suggestions right now. You can still speak what you typed.";
      renderStage();
      renderChip();
    }, replyTo ? 0 : cfg.debounce_ms); // the partner's line arrives whole: no need to wait
  }

  /** Sentences from the tapped tiles; answers for an older strip or the other mode are dropped. */
  function scheduleTiles() {
    s.mode = "suggest";
    if (!s.tapped.length) {
      Object.assign(s, { options: [], source: null, thinking: false, status: "" });
      renderStage();
      renderChip();
      return;
    }
    // Sentences for the old strip go at once: nothing stale can be tapped while the new ones are made.
    Object.assign(s, { options: [], thinking: true, status: "" });
    renderStage();
    const key = tilesKey(s.input, s.tapped);
    const fresh = () => tilesKey(s.input, s.tapped) === key;
    const labels = s.tapped.map((t) => t.label);
    // One answer tile ("yes", "wait") can be said as is.
    const one = s.tapped.length === 1 && s.tapped[0].group === "Answers" ? s.tapped[0].label : "";
    const literal: Option[] = one ? [{ text: one[0].toUpperCase() + one.slice(1) + ".", literal: true }] : [];
    timer = window.setTimeout(async () => {
      s.thinking = true;
      renderStage();
      const input = { typed: "", partner: s.partner, turns: s.turns, profile: data.profile, phrases: quick(), scene: currentScene()?.text, words: myWords() };
      const r = await latest.run(
        suggest(generate, input, cfg, (partial) => {
          if (!fresh() || !s.thinking) return;
          s.options = partial;
          renderStage();
        }, buildTilesPrompt(input, labels, cfg)),
      );
      if (!r || !fresh() || !s.thinking) return;
      const sentences = r.options.filter((o) => !o.literal);
      const extra = literal.filter((l) => !sentences.some((o) => normalize(o.text) === normalize(l.text)));
      Object.assign(s, { thinking: false, options: [...sentences, ...extra], source: r.source });
      if (r.urgent && s.tone === "neutral") setTone("urgent");
      s.status = r.source !== "error" ? "" : "Couldn't get sentences right now. Try again, or choose Balanced in Settings.";
      renderStage();
      renderChip();
    }, cfg.debounce_ms);
  }

  function renderBoard() {
    $("board").innerHTML = TILE_GROUPS.map((g) => {
      const inGroup = tiles.filter((t) => t.group === g);
      const mine = g === MY_GROUP;
      if (!inGroup.length && !mine) return "";
      return `<h3 class="board-group">${esc(g)}</h3><div class="grid">${inGroup
        .map(
          (t) =>
            `<span class="pic-wrap"><button class="pic" data-tile="${esc(t.id)}"><img src="${t.src}" alt=""><span>${esc(t.label)}</span></button>${
              t.builtIn ? "" : `<button class="pic-del" data-delete="${esc(t.id)}" aria-label="Delete ${esc(t.label)}">${icon("x")}</button>`
            }</span>`,
        )
        .join("")}${mine ? `<button class="pic add" id="add-tile-btn" aria-label="Add a picture tile"><span class="plus">+</span><span>Add</span></button>` : ""}</div>`;
    }).join("");
  }

  function setInput(mode: InputMode) {
    s.input = mode;
    const pictures = mode === "pictures";
    root.querySelectorAll<HTMLButtonElement>("#mode [data-mode]").forEach((b) => b.setAttribute("aria-checked", String(b.dataset.mode === mode)));
    root.querySelector(".app")!.classList.toggle("pictures", pictures);
    $("board").hidden = !pictures;
    root.querySelector<HTMLElement>(".field")!.hidden = pictures;
    if (pictures) renderBoard();
    Object.assign(s, { options: [], source: null, status: "", thinking: false });
    scheduleSuggest();
    renderStage();
    renderChip();
    if (!pictures) typedEl.focus();
  }
  $("mode").addEventListener("click", (e) => {
    const m = (e.target as HTMLElement).closest<HTMLElement>("[data-mode]")?.dataset.mode as InputMode | undefined;
    if (m && m !== s.input) setInput(m);
  });
  $("board").addEventListener("click", async (e) => {
    const target = e.target as HTMLElement;
    if (target.closest("#add-tile-btn")) return openAddTile();
    const del = target.closest<HTMLElement>("[data-delete]")?.dataset.delete;
    if (del) {
      const t = tiles.find((x) => x.id === del);
      if (!t || !confirm(`Delete the “${t.label}” tile?`)) return;
      data.myTiles = (data.myTiles ?? []).filter((x) => x.id !== del);
      saveLocal(data);
      await (await pictures).remove(del).catch(() => {});
      s.tapped = s.tapped.filter((x) => x.id !== del);
      await loadMine();
      scheduleSuggest();
      return;
    }
    const id = target.closest<HTMLElement>("[data-tile]")?.dataset.tile;
    const t = tiles.find((x) => x.id === id);
    if (!t) return;
    if (!initStarted) {
      initStarted = true; // a tap is user activation: start the on-device model once
      if (device !== "unavailable") initOnDevice(cfg, () => {}).catch(() => {});
    }
    s.tapped = [...s.tapped, t];
    scheduleSuggest();
    renderStage();
  });
  $("strip").addEventListener("click", (e) => {
    const el = e.target as HTMLElement;
    if (el.closest("#strip-clear")) s.tapped = [];
    else {
      const i = el.closest<HTMLElement>("[data-index]")?.dataset.index;
      if (i === undefined) return;
      s.tapped = s.tapped.filter((_, j) => j !== Number(i));
    }
    scheduleSuggest();
    renderStage();
  });

  /** A personal tile: name, group and a picture: Gemini's drawing (cloud on, after Make picture), the photo, or a plain tile. */
  async function openAddTile() {
    const dlg = $<HTMLDialogElement>("add-tile");
    const st = await pictures;
    let photo: Blob | null = null;
    let drawn: Blob | null = null;
    dlg.innerHTML = `
      <form method="dialog" class="add-tile">
        <h2 id="add-tile-title">New picture tile</h2>
        <label>Name <input id="at-label" placeholder="Like “Bruno” or “my mug”" autocomplete="off" required></label>
        <label>Group <select id="at-group">${TILE_GROUPS.map((g) => `<option${g === MY_GROUP ? " selected" : ""}>${esc(g)}</option>`).join("")}</select></label>
        <div class="at-row"><div id="at-preview" class="at-preview" aria-hidden="true">?</div>
          <label class="at-photo">${icon("camera")}<span>Add a photo (optional)</span><input type="file" id="at-file" accept="image/*" hidden></label></div>
        ${settings.cloudSuggestions ? `<button type="button" id="at-draw" class="secondary">Make picture</button>
          <button type="button" id="at-own" class="link-btn" hidden>Use my photo instead</button>
          <p class="muted small" id="at-consent">Make picture sends the name to Google's Gemini to draw it. The picture is then kept in this browser.</p>` : ""}
        ${settings.cloudSuggestions ? "" : `<p class="muted small">To have Gemini draw the picture in the same style as the others, choose Balanced or Best quality in Settings. Without it, your photo or the name is used.</p>`}
        ${st.persistent ? "" : `<p class="small rust">These tiles will be lost when you close this window.</p>`}
        <p class="small rust" id="at-error" role="alert"></p>
        <div class="actions"><button type="button" id="at-save" class="primary">Save tile</button><button type="button" id="at-cancel" class="link-btn">Cancel</button></div>
      </form>`;
    const q = <T extends HTMLElement>(id: string) => dlg.querySelector<T>(`#${id}`)!;
    const label = () => q<HTMLInputElement>("at-label").value.trim();
    const show = (blob: Blob | null) => {
      const el = q("at-preview");
      el.innerHTML = blob ? `<img src="${URL.createObjectURL(blob)}" alt="">` : esc(label() || "?");
    };
    const toBase64 = async (b: Blob) => {
      const bytes = new Uint8Array(await b.arrayBuffer());
      let bin = "";
      for (let i = 0; i < bytes.length; i += 0x8000) bin += String.fromCharCode(...bytes.subarray(i, i + 0x8000));
      return btoa(bin);
    };
    q("at-label").addEventListener("input", () => !photo && !drawn && show(null));
    q<HTMLInputElement>("at-file").addEventListener("change", async (e) => {
      const f = (e.target as HTMLInputElement).files?.[0];
      if (!f) return;
      try {
        photo = await squareJpeg(f, 1024);
        drawn = null;
        show(photo);
        const consent = dlg.querySelector("#at-consent");
        if (consent) consent.textContent = "Make picture sends the name and this photo to Google's Gemini to draw it. The picture is then kept in this browser.";
      } catch {
        q("at-error").textContent = "Couldn't open that photo.";
      }
    });
    dlg.querySelector("#at-draw")?.addEventListener("click", async (e) => {
      const btn = e.currentTarget as HTMLButtonElement;
      if (!label()) return void (q("at-error").textContent = "Give the tile a name first.");
      btn.disabled = true;
      btn.textContent = "Drawing…";
      q("at-error").textContent = "";
      try {
        const img = await makeTileImage(label(), TILE_STYLE, cfg.image_model,
          photo ? { mimeType: "image/jpeg", data: await toBase64(photo) } : undefined);
        drawn = await squareJpeg(await (await fetch(`data:${img.mimeType};base64,${img.data}`)).blob(), 256);
        show(drawn);
        q("at-own").hidden = !photo;
      } catch (err) {
        q("at-error").textContent = /429/.test(String(err))
          ? `Gemini is busy right now. Try again in a minute, or save with ${photo ? "your photo" : "a plain tile"}.`
          : `Couldn't draw that picture. Try again, or save with ${photo ? "your photo" : "a plain tile"}.`;
      } finally {
        btn.disabled = false;
        btn.textContent = drawn ? "Try again" : "Make picture";
      }
    });
    dlg.querySelector("#at-own")?.addEventListener("click", () => {
      drawn = null;
      show(photo);
      q("at-own").hidden = true;
    });
    q("at-cancel").addEventListener("click", () => dlg.close());
    // Enter in the name field saves (it must never close the sheet and lose the picture).
    q("at-label").addEventListener("keydown", (e) => {
      if ((e as KeyboardEvent).key === "Enter") {
        e.preventDefault();
        q("at-save").click();
      }
    });
    q("at-save").addEventListener("click", async () => {
      if (!label()) return void (q("at-error").textContent = "Give the tile a name first.");
      try {
        const picture = drawn ?? (photo ? await squareJpeg(photo, 512) : await plainTile(label()));
        const id = crypto.randomUUID();
        await st.put(id, picture);
        data.myTiles = [...(data.myTiles ?? []), { id, label: label(), group: q<HTMLSelectElement>("at-group").value }];
        saveLocal(data);
        await loadMine();
        dlg.close();
      } catch {
        q("at-error").textContent = "Couldn't save the tile.";
      }
    });
    dlg.showModal();
    q("at-label").focus();
  }

  /** No photo, no cloud: a plain tile with the name. */
  async function plainTile(text: string): Promise<Blob> {
    const c = new OffscreenCanvas(256, 256);
    const g = c.getContext("2d")!;
    g.fillStyle = "#fff3dc";
    g.fillRect(0, 0, 256, 256);
    g.fillStyle = "#1b2340";
    g.font = "600 40px system-ui, sans-serif";
    g.textAlign = "center";
    g.textBaseline = "middle";
    g.fillText(text.slice(0, 12), 128, 128, 232);
    return c.convertToBlob({ type: "image/png" });
  }

  function currentScene(): Scene | null {
    if (s.scene && Date.now() - s.scene.at > SCENE_TTL_MS) s.scene = null; // old photos stop shaping suggestions
    return s.scene;
  }

  /** Look is offered when Nano can take images here, or the user allowed the cloud. */
  let imageOnDevice = false;
  void onDeviceImageAvailability().then((a) => {
    imageOnDevice = a !== "unavailable";
    updateLook();
  });
  function updateLook() {
    $<HTMLButtonElement>("look").hidden = !imageOnDevice && !settings.cloudSuggestions;
  }
  $("look").addEventListener("click", () => $<HTMLInputElement>("look-file").click());
  $<HTMLInputElement>("look-file").addEventListener("change", async (e) => {
    const input = e.target as HTMLInputElement;
    const file = input.files?.[0];
    input.value = "";
    if (!file) return;
    Object.assign(s, { reading: true, status: "" });
    renderStage();
    try {
      s.scene = await readScene(file, settings.cloudSuggestions, cfg);
      if (!s.scene) s.status = "Couldn't read anything in that photo.";
    } catch {
      s.status = "Couldn't read that photo. Try again, or choose Balanced in Settings.";
    }
    s.reading = false;
    s.replies = null; // the photo changes what fits
    scheduleSuggest();
    renderStage();
    typedEl.focus();
  });
  $("scene").addEventListener("click", (e) => {
    if (!(e.target as HTMLElement).closest("#scene-remove")) return;
    s.scene = null;
    s.replies = null;
    scheduleSuggest();
    renderStage();
  });

  function clearTyped() {
    typedEl.value = "";
    Object.assign(s, { typed: "", keysTyped: 0, options: [], source: null, status: "", thinking: false });
    clearTimeout(timer);
  }

  async function speakText(text: string, literal = false) {
    text = text.trim();
    if (!text) return;
    // Sounds like me: remember how this typing was expanded (letters only; not "Say as typed", phrases or replies).
    if (s.input === "letters" && !literal && s.typed.trim()) data.learned = recordLearned(data.learned ?? [], s.typed, text, 50);
    const k = keystrokeSavings(s.keysTyped, text);
    s.saved += k.saved;
    s.total += k.total;
    s.turns.push({ speaker: "me", text });
    data.spokenCounts[text] = (data.spokenCounts[text] ?? 0) + 1;
    s.repliedTo = s.partner; // answered: don't offer replies to that line again
    saveLocal(data);
    clearTyped();
    s.tapped = [];
    const tone = s.tone;
    setTone("neutral"); // a tone applies to the next sentence only
    Object.assign(s, { spoken: text, speaking: true, range: null, usedCloud: false });
    renderStage();
    listener?.pause(); // never transcribe our own voice as the other person
    const used = await speak(text, tone, cfg, settings.cloudVoice, (a, b) => {
      s.range = [a, b];
      renderStage();
    });
    if (used === "superseded") return; // a newer sentence owns the voice, listener and panel
    listener?.resume();
    Object.assign(s, { speaking: false, range: null, usedCloud: used === "cloud" });
    renderStage();
    typedEl.focus();
  }

  function setTone(t: Tone) {
    s.tone = t;
    root.querySelectorAll<HTMLButtonElement>(".tone").forEach((b) => b.setAttribute("aria-checked", String(b.dataset.tone === t)));
  }

  typedEl.addEventListener("input", () => {
    if (!initStarted) {
      initStarted = true; // keystrokes are user activation: start the on-device model once
      if (device !== "unavailable") initOnDevice(cfg, () => {}).catch(() => {});
    }
    const v = typedEl.value;
    s.keysTyped += Math.abs(len(v) - len(s.typed));
    s.typed = v;
    scheduleSuggest();
  });

  // Keyboard: ArrowUp from the text field jumps to the options; arrows move between them.
  typedEl.addEventListener("keydown", (e) => {
    if (e.key !== "ArrowUp") return;
    const tiles = [...root.querySelectorAll<HTMLButtonElement>(".tile")];
    if (tiles.length) {
      e.preventDefault();
      tiles[tiles.length - 1].focus();
    }
  });
  $("options").addEventListener("keydown", (e) => {
    const tiles = [...root.querySelectorAll<HTMLButtonElement>(".tile")];
    const i = tiles.indexOf(document.activeElement as HTMLButtonElement);
    if (i < 0 || (e.key !== "ArrowUp" && e.key !== "ArrowDown")) return;
    e.preventDefault();
    const next = e.key === "ArrowUp" ? i - 1 : i + 1;
    (next >= tiles.length ? typedEl : tiles[Math.max(0, next)]).focus();
  });
  $("options").addEventListener("click", (e) => {
    const b = (e.target as HTMLElement).closest<HTMLButtonElement>(".tile");
    if (b) void speakText(b.dataset.text ?? "", b.dataset.literal === "1");
  });
  root.querySelector(".tones")!.addEventListener("click", (e) => {
    const b = (e.target as HTMLElement).closest<HTMLButtonElement>(".tone");
    if (b) setTone(b.dataset.tone as Tone);
  });
  $("clear").addEventListener("click", () => {
    clearTyped();
    scheduleSuggest(); // brings back replies to the other person, if any
    renderStage();
    renderChip();
    typedEl.focus();
  });
  function heard(text: string) {
    s.partner = text;
    s.hearing = "";
    s.turns.push({ speaker: "them", text });
    renderStage();
    scheduleSuggest();
    void runUnderstand(text);
  }

  // ---------- Help me understand ----------
  /** Pictures Gemini drew for key words (kept in this browser as w-<word>), as blob: URLs. */
  const drawn = new Map<string, string>();
  const drawFailed = new Set<string>();
  let drawing = "";
  let drawQueue = Promise.resolve();
  function pictureFor(word: string): string | null {
    const id = matchTile(word, tiles);
    const common = id ? null : matchTile(word, WORD_PICTURES);
    return (id && tiles.find((t) => t.id === id)?.src) || (common && `/tiles/tile-${common}.png`) || drawn.get(wordTileId(word)) || null;
  }
  async function runUnderstand(text: string) {
    if (settings.understand === false) return;
    s.understanding = text;
    renderStage();
    const r = await understand(text).catch(() => null);
    if (s.partner !== text) return; // they spoke again meanwhile
    s.understanding = "";
    s.understood = r && { to: text, simple: r.simple, words: r.words };
    renderStage();
    if (!r) return;
    const st = await pictures;
    for (const w of r.words) {
      const id = wordTileId(w);
      if (pictureFor(w) || !canDraw(w)) continue;
      const blob = await st.get(id).catch(() => undefined);
      if (blob) drawn.set(id, URL.createObjectURL(blob));
    }
    renderStage();
    // Missing pictures: drawn by Gemini in the tile style, one at a time, only when the cloud is allowed.
    if (!settings.cloudSuggestions) return;
    for (const w of r.words.filter((w) => !pictureFor(w) && canDraw(w) && !drawFailed.has(wordTileId(w))).slice(0, 3)) {
      drawQueue = drawQueue.then(() => drawWord(w));
    }
  }
  async function drawWord(word: string) {
    const id = wordTileId(word);
    if (pictureFor(word) || drawFailed.has(id)) return;
    drawing = id;
    renderStage();
    try {
      // Gemini's image model is often busy (429): two more tries, 15 s apart, before the word card stays.
      let img;
      for (let tries = 0; ; tries++) {
        try {
          img = await makeTileImage(word, TILE_STYLE, cfg.image_model);
          break;
        } catch (e) {
          if (tries === 2 || !/429/.test(String(e))) throw e;
          await new Promise((r) => setTimeout(r, 15_000));
        }
      }
      const blob = await squareJpeg(await (await fetch(`data:${img.mimeType};base64,${img.data}`)).blob(), 256);
      await (await pictures).put(id, blob).catch(() => {});
      drawn.set(id, URL.createObjectURL(blob));
    } catch {
      drawFailed.add(id); // busy (429) or blocked: the word card stays; not retried this session
    } finally {
      drawing = "";
      renderStage();
    }
  }
  $<HTMLInputElement>("partner-input").addEventListener("keydown", (e) => {
    const input = e.target as HTMLInputElement;
    if (e.key !== "Enter" || !input.value.trim()) return;
    heard(input.value.trim());
    input.value = "";
    typedEl.focus();
  });

  // Listening (on-device only; the button exists only when this browser supports it).
  const listener = listen
    ? new Listener(
        listen.lang,
        (partial) => {
          s.hearing = partial;
          renderStage();
        },
        heard,
        (message) => {
          s.status = message;
          setListening(false);
          renderStage();
        },
      )
    : undefined;
  function setListening(on: boolean) {
    const b = root.querySelector<HTMLButtonElement>("#listen");
    if (!b) return;
    b.setAttribute("aria-pressed", String(on));
    b.querySelector("span")!.textContent = on ? "Listening" : "Listen";
  }
  root.querySelector("#listen")?.addEventListener("click", async () => {
    if (!listener || !listen) return;
    if (listener.isOn) {
      listener.stop();
      setListening(false);
      return;
    }
    await listener.start(listen.state !== "available");
    listen.state = "available";
    setListening(listener.isOn);
  });
  $("open-settings").addEventListener("click", () => openSettings());
  $("open-account").addEventListener("click", () => openAccount());

  // ---------- sync (optional, lazily loaded) ----------
  let syncEmail = "";
  let syncNote = "";
  let syncMode: "in" | "create" = "in";
  let syncBusy = false;
  let emailDraft = "";
  // Only real edits to profile/phrases move updatedAt (last-write-wins must not be fooled by UI events).
  const synced = () => JSON.stringify([data.profile, data.phrases]);
  let lastSaved = synced();

  function syncSection() {
    if (settings.synced && syncEmail) {
      return `<div class="signed-in">
          <span class="check">${icon("lock")}</span>
          <div><p><strong>${esc(syncEmail)}</strong></p><p class="muted small">Profile and phrases stay the same on your iPhone and here.</p></div>
        </div>
        <button type="button" class="secondary" id="sync-out">Sign out</button>`;
    }
    const create = syncMode === "create";
    return `<p class="muted small">${create ? "Create an account to keep" : "Sign in to keep"} your profile and quick phrases the same on your iPhone and here.</p>
      <label class="field-label">Email<input class="box" id="sync-email" type="email" autocomplete="email" value="${esc(emailDraft)}"></label>
      <label class="field-label">Password<input class="box" id="sync-password" type="password" autocomplete="${create ? "new-password" : "current-password"}"></label>
      ${syncNote ? `<p class="status" role="alert">${esc(syncNote)}</p>` : ""}
      <button type="button" class="primary small-primary" id="sync-go" ${syncBusy ? "disabled" : ""}>${
        syncBusy ? "One moment…" : create ? "Create account" : "Sign in"
      }</button>
      <button type="button" class="link-btn" id="sync-mode">${create ? "I already have an account" : "New here? Create an account"}</button>`;
  }

  async function syncSubmit() {
    const d = root.querySelector<HTMLDialogElement>("#account")!;
    emailDraft = d.querySelector<HTMLInputElement>("#sync-email")!.value.trim();
    const password = d.querySelector<HTMLInputElement>("#sync-password")!.value;
    if (!emailDraft || !password) {
      syncNote = "Enter your email and a password.";
      return openAccount();
    }
    syncBusy = true;
    openAccount();
    try {
      const m = await import("./sync");
      try {
        await m.signIn(emailDraft, password, syncMode === "create");
        settings.synced = true;
        syncEmail = m.user()?.email ?? emailDraft;
        syncNote = "";
        saveSettings(settings);
        await m.reconcile(data);
        saveLocal(data);
        lastSaved = synced();
      } catch (e) {
        syncNote = m.message(e);
      }
    } catch {
      syncNote = "Couldn't reach the sync service. Check your connection and try again.";
    }
    syncBusy = false;
    openAccount();
  }

  if (settings.synced) {
    // Restore the session and pull any newer profile/phrases from another device.
    void import("./sync").then(async (m) => {
      const u = await m.ready;
      if (!u) return;
      syncEmail = u.email ?? "";
      renderAccountDot();
      const action = await m.reconcile(data);
      saveLocal(data);
      lastSaved = synced();
      if (action === "pull") renderStage();
    }).catch(() => {});
  }

  // ---------- account / sync sheet ----------
  function renderAccountDot() {
    root.querySelector<HTMLElement>("#open-account .dot")!.hidden = !(settings.synced && syncEmail);
  }
  let accountListeners: AbortController | undefined;
  function openAccount(focusId?: string) {
    const d = $<HTMLDialogElement>("account");
    accountListeners?.abort();
    accountListeners = new AbortController();
    const signal = accountListeners.signal;
    const on = settings.synced && !!syncEmail;
    d.innerHTML = `
      <div class="settings">
        <header class="settings-head">
          <h2 id="account-title">${on ? "Sync is on" : "Use Voicebridge on all your devices"}</h2>
          <button type="button" class="pill" id="acc-done">Done</button>
        </header>
        <div class="settings-body">
          <div class="card stack">${syncSection()}</div>
          <p class="muted small">Only your profile and quick phrases sync. Conversations and learned phrases are never synced or saved online.</p>
        </div>
      </div>`;
    const q = <T extends HTMLElement>(id: string) => d.querySelector<T>(`#${id}`);
    q(focusId ?? (on ? "acc-done" : "sync-email"))?.focus();
    d.addEventListener("keydown", (e) => {
      const id = (e.target as HTMLElement).id;
      if (e.key === "Enter" && (id === "sync-email" || id === "sync-password")) {
        e.preventDefault();
        void syncSubmit();
      }
    }, { signal });
    d.addEventListener("click", (e) => {
      const t = (e.target as HTMLElement).closest<HTMLElement>("button");
      if (!t) return;
      if (t.id === "acc-done") return d.close();
      if (t.id === "sync-go") return void syncSubmit();
      if (t.id === "sync-mode") {
        emailDraft = q<HTMLInputElement>("sync-email")?.value.trim() ?? emailDraft;
        syncMode = syncMode === "in" ? "create" : "in";
        syncNote = "";
        return openAccount("sync-email");
      }
      if (t.id === "sync-out") {
        void import("./sync").then(async (m) => {
          await m.signOutUser();
          settings.synced = false;
          syncEmail = "";
          saveSettings(settings);
          renderAccountDot();
          openAccount();
        });
      }
    }, { signal });
    d.addEventListener("close", () => {
      renderStage();
      typedEl.focus();
    }, { once: true, signal });
    renderAccountDot();
    if (!d.open) d.showModal();
  }

  // ---------- settings ----------
  let settingsListeners: AbortController | undefined;
  /** The two stored settings, shown as one choice. */
  const aiMode = () => (settings.bestQuality ? "best" : settings.cloudSuggestions ? "balanced" : "private");

  function openSettings(focusId?: string) {
    const d = $<HTMLDialogElement>("settings");
    const scroll = d.querySelector(".settings-body")?.scrollTop ?? 0; // keep the place on re-render
    settingsListeners?.abort(); // re-rendering the dialog must not stack listeners
    settingsListeners = new AbortController();
    const signal = settingsListeners.signal;
    const p = data.profile;
    const learned = Object.keys(data.spokenCounts).length > 0 || (data.learned?.length ?? 0) > 0;
    d.innerHTML = `
      <div class="settings">
        <header class="settings-head"><h2 id="settings-title">Settings</h2><button type="button" class="pill" id="set-done">Done</button></header>
        <div class="settings-body">
          <section>
            <h3>About you</h3>
            <p class="muted small">Helps suggestions use the right names and sound like you. Saved in this browser; used by the AI on this device, or sent with your request with Balanced or Best quality.</p>
            <div class="card stack">
              <label class="field-label">Your name<input class="box" id="set-name" maxlength="500" value="${esc(p.name)}"></label>
              <label class="field-label">People in your life<input class="box" id="set-people" maxlength="500" placeholder="Meena (wife), Anu (daughter)" value="${esc(p.people)}"></label>
              <label class="field-label">Places<input class="box" id="set-places" maxlength="500" placeholder="Home in Chennai" value="${esc(p.places)}"></label>
              <label class="field-label">How you talk<input class="box" id="set-style" maxlength="500" placeholder="Short, polite, dry humour" value="${esc(p.style)}"></label>
            </div>
          </section>

          <section>
            <h3>Quick phrases</h3>
            <p class="muted small">Shown on the home screen, ready to speak in one tap.</p>
            <div class="card">
              <ul class="phrases">${data.phrases
                .map(
                  (ph, i) =>
                    `<li><span>${esc(ph)}</span><button type="button" class="remove" data-del="${i}" aria-label="Remove ${esc(ph)}">${icon("x")}</button></li>`,
                )
                .join("")}</ul>
              <div class="add-row">
                <input class="box" id="set-new" maxlength="200" placeholder="Add a phrase" aria-label="New phrase">
                <button type="button" class="pill" id="set-add">Add</button>
              </div>
            </div>
          </section>

          <section>
            <h3>Where your sentences are made</h3>
            <div class="card choices" role="radiogroup" aria-label="Where your sentences are made">
              ${AI_MODES.map(
                (m) => `<label class="choice"><input type="radio" name="set-ai" value="${m.value}" ${aiMode() === m.value ? "checked" : ""}>
                  <span><strong>${m.title}</strong><small>${m.text}</small></span></label>`,
              ).join("")}
            </div>
            <details class="sent">
              <summary>What's sent to Google</summary>
              <p class="muted small">Only with Balanced (when this browser can't make the sentence) or Best quality: what you type, the recent conversation, your profile, quick phrases, your picture tile names, how you shorten words, Look photos, and what they said (for Help me understand). Key words that need a picture: the word, to draw it. When you tap Make picture: that tile's name and photo. Listening always stays in this browser.</p>
            </details>
          </section>


          <section>
            <h3>Understanding them</h3>
            <div class="card">
              <label class="switch"><input type="checkbox" id="set-understand" ${settings.understand !== false ? "checked" : ""}> <span>Help me understand<small class="muted">When they speak, show the key words with pictures and say it in plain words. With Balanced or Best quality, Gemini draws pictures for words that don't have one yet.</small></span></label>
            </div>
          </section>

          <section>
            <h3>Voice</h3>
            <div class="card">
              <label class="switch"><input type="checkbox" id="set-voice" ${settings.cloudVoice ? "checked" : ""}> <span>Expressive cloud voice<small class="muted">For Warm, Urgent and Playful. Sends only the sentence you chose to Google.</small></span></label>
            </div>
          </section>

          <section>
            <h3>Your data</h3>
            <div class="card actions">
              <button type="button" class="secondary" id="set-clear-convo">Clear this conversation</button>
              ${learned ? `<button type="button" class="secondary" id="set-forget">Forget what it learned</button>` : ""}
            </div>
            <p class="muted small">Conversations stay in memory only and are never saved or synced. Sentences you say often, and how you shorten words, are learned in this browser to make suggestions sound like you.</p>
          </section>

          <p class="dev-link"><a href="#eval">For developers: run the evaluation</a></p>
        </div>
      </div>`;
    const q = <T extends HTMLElement>(id: string) => d.querySelector<T>(`#${id}`);
    d.querySelector(".settings-body")!.scrollTop = scroll;
    if (focusId) q(focusId)?.focus();
    const persist = () => {
      const mode = d.querySelector<HTMLInputElement>('input[name="set-ai"]:checked')?.value ?? "private";
      settings.cloudSuggestions = mode !== "private";
      settings.cloudVoice = q<HTMLInputElement>("set-voice")!.checked;
      settings.understand = q<HTMLInputElement>("set-understand")!.checked;
      Object.assign(data.profile, {
        name: q<HTMLInputElement>("set-name")!.value,
        people: q<HTMLInputElement>("set-people")!.value,
        places: q<HTMLInputElement>("set-places")!.value,
        style: q<HTMLInputElement>("set-style")!.value,
      });
      saveSettings(settings);
      settings.bestQuality = mode === "best";
      saveSettings(settings);
      generate = makeGenerate(settings.cloudSuggestions, cfg, settings.bestQuality);
      understand = makeUnderstand(settings.cloudSuggestions, cfg, settings.bestQuality);
      updateLook();
      if (synced() === lastSaved) return;
      lastSaved = synced();
      data.updatedAt = Date.now();
      data.dirty = true;
      saveLocal(data);
      if (settings.synced) {
        void import("./sync")
          .then(async (m) => {
            if (await m.push(data)) {
              data.dirty = false;
              saveLocal(data);
            }
          })
          .catch(() => {}); // stays dirty: uploaded on the next launch
      }
    };
    const addPhrase = () => {
      const v = q<HTMLInputElement>("set-new")!.value.trim();
      if (v && !data.phrases.includes(v)) data.phrases.push(v);
      persist();
      openSettings("set-new");
    };
    d.addEventListener("change", persist, { signal });
    // Enter acts on the field it was pressed in.
    d.addEventListener("keydown", (e) => {
      const id = (e.target as HTMLElement).id;
      if (e.key !== "Enter") return;
      if (id === "set-new") {
        e.preventDefault();
        addPhrase();
      }
    }, { signal });
    d.addEventListener("click", (e) => {
      const t = (e.target as HTMLElement).closest<HTMLElement>("button");
      if (!t) return;
      if (t.id === "set-done") return d.close();
      if (t.id === "set-add") return addPhrase();
      if (t.dataset.del) data.phrases.splice(Number(t.dataset.del), 1);
      else if (t.id === "set-forget") {
        data.spokenCounts = {};
        data.learned = [];
        saveLocal(data);
      }
      else if (t.id === "set-clear-convo") Object.assign(s, { turns: [], partner: "", scene: null, replies: null, understood: null });
      else return;
      persist();
      openSettings();
    }, { signal });
    d.addEventListener(
      "close",
      () => {
        persist();
        renderStage();
        renderChip();
        typedEl.focus();
      },
      { once: true, signal },
    );
    if (!d.open) d.showModal();
  }

  window.addEventListener("beforeunload", stopSpeaking);
  renderChip();
  renderStage();
  typedEl.focus();
}
