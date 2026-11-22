import { keystrokeSavings, topPhrases, type Config, type Option, type Tone, type Turn } from "./core";
import { initOnDevice, makeGenerate, onDeviceAvailability, type Generate, type Source } from "./ai";
import { createLatest } from "./latest";
import { Listener, listenLanguage } from "./listen";
import { loadLocal, loadSettings, saveLocal, saveSettings, type LocalData, type Settings } from "./store";
import { suggest } from "./suggest";
import { speak, stopSpeaking } from "./voice";

/** The web app: same loop as iOS — type, pick a sentence, it's spoken. Nothing speaks without a click. */

type Availability = Awaited<ReturnType<typeof onDeviceAvailability>>;

const TONES: { tone: Tone; label: string; icon: string }[] = [
  { tone: "neutral", label: "Plain", icon: "bubble" },
  { tone: "warm", label: "Warm", icon: "heart" },
  { tone: "urgent", label: "Urgent", icon: "bang" },
  { tone: "joking", label: "Playful", icon: "smile" },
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
              <p class="muted">You can use Google's cloud instead. Your typed text and the recent conversation are sent to make suggestions.</p>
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
  let generate: Generate = makeGenerate(settings.cloudSuggestions, cfg);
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
  };

  root.innerHTML = `
    <main class="app">
      <header class="top">
        <span id="chip"></span>
        <span class="top-actions">
          ${listen ? `<button class="listen" id="listen" aria-pressed="false">${icon("ear")}<span>Listen</span></button>` : ""}
          <button class="icon-btn" id="open-settings" aria-label="Settings">${icon("gear")}</button>
        </span>
      </header>
      <section class="stage">
        <label class="said-field"><span>They said</span>
          <input id="partner-input" placeholder="What did they say? Press Enter (optional)" autocomplete="off">
        </label>
        <div id="partner"></div>
        <div id="spoken" aria-live="polite"></div>
        <div id="options"></div>
        <p id="status" class="status" role="status"></p>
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
    <dialog id="settings" aria-labelledby="settings-title"></dialog>`;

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
          : s.source === "on-device" || device !== "unavailable"
            ? ["In this browser", "lock", "sage"]
            : settings.cloudSuggestions
              ? ["Cloud", "cloud", "sky"]
              : ["On-device AI off", "lock", "soft"];
    $("chip").innerHTML = `<span class="chip ${cls}" aria-label="Suggestions: ${text}">${icon(ic)}${text}</span>`;
  }

  function renderStage() {
    $("partner").innerHTML = s.hearing
      ? `<p class="small listening-label">Listening</p><p class="partner live">${esc(s.hearing)}</p>`
      : s.partner
        ? `<p class="muted small">They said</p><p class="partner">${esc(s.partner)}</p>`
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

    const empty = !s.typed.trim() && s.options.length === 0;
    const tiles = empty
      ? (s.total === 0 ? `<p class="hint">Type a few letters, like “ok bt tird”, and pick the sentence you mean.</p>` : "") +
        quick()
          .slice(0, 8)
          .map((p) => tile({ text: p, literal: false }))
          .join("")
      : s.options.map(tile).join("") +
        (s.thinking && s.options.length === 0 ? `<p class="thinking"><span class="spinner"></span>Finding sentences</p>` : "");
    const opts = $("options");
    opts.innerHTML = tiles;
    opts.classList.toggle("stale", s.thinking && s.options.length > 0);
    $("status").textContent = s.status;
    $("saved").textContent = s.total ? `${s.saved} of ${s.total} letters saved` : "";
    $<HTMLButtonElement>("clear").hidden = !s.typed;
  }

  function tile(o: Option) {
    return o.literal
      ? `<button class="tile literal" data-text="${esc(o.text)}" data-literal="1" aria-label="${esc(o.text)}, as typed"><span>${esc(o.text)}</span><small>Say as typed</small></button>`
      : `<button class="tile" data-text="${esc(o.text)}" aria-label="${esc(o.text)}"><span class="bar"></span><span class="voice-line">${esc(o.text)}</span>${icon("speaker")}</button>`;
  }

  // ---------- behaviour ----------
  let timer: number | undefined;
  function scheduleSuggest() {
    clearTimeout(timer);
    if (!s.typed.trim()) {
      Object.assign(s, { options: [], source: null, thinking: false, status: "" });
      renderStage();
      renderChip();
      return;
    }
    timer = window.setTimeout(async () => {
      s.thinking = true;
      renderStage();
      const input = { typed: s.typed, partner: s.partner, turns: s.turns, profile: data.profile, phrases: quick() };
      const r = await latest.run(suggest(generate, input, cfg));
      if (!r) return; // a newer request superseded this one
      Object.assign(s, { thinking: false, options: r.options, source: r.source });
      s.status =
        r.source !== "error"
          ? ""
          : device === "unavailable" && !settings.cloudSuggestions
            ? "This browser can't run the AI privately. You can still speak what you typed, or turn on cloud suggestions in Settings."
            : "Couldn't get suggestions right now. You can still speak what you typed.";
      renderStage();
      renderChip();
    }, cfg.debounce_ms);
  }

  function clearTyped() {
    typedEl.value = "";
    Object.assign(s, { typed: "", keysTyped: 0, options: [], source: null, status: "", thinking: false });
    clearTimeout(timer);
  }

  async function speakText(text: string) {
    text = text.trim();
    if (!text) return;
    const k = keystrokeSavings(s.keysTyped, text);
    s.saved += k.saved;
    s.total += k.total;
    s.turns.push({ speaker: "me", text });
    data.spokenCounts[text] = (data.spokenCounts[text] ?? 0) + 1;
    saveLocal(data);
    clearTyped();
    const tone = s.tone;
    setTone("neutral"); // a tone applies to the next sentence only
    Object.assign(s, { spoken: text, speaking: true, range: null, usedCloud: false });
    renderStage();
    listener?.pause(); // never transcribe our own voice as the other person
    const used = await speak(text, tone, cfg, settings.cloudVoice, (a, b) => {
      s.range = [a, b];
      renderStage();
    });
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
    if (b) void speakText(b.dataset.text ?? "");
  });
  root.querySelector(".tones")!.addEventListener("click", (e) => {
    const b = (e.target as HTMLElement).closest<HTMLButtonElement>(".tone");
    if (b) setTone(b.dataset.tone as Tone);
  });
  $("clear").addEventListener("click", () => {
    clearTyped();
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

  // ---------- sync (optional, lazily loaded) ----------
  let syncEmail = "";
  let syncNote = "";
  // Only real edits to profile/phrases move updatedAt (last-write-wins must not be fooled by UI events).
  const synced = () => JSON.stringify([data.profile, data.phrases]);
  let lastSaved = synced();
  function syncCard() {
    return settings.synced && syncEmail
      ? `<p>Signed in as <strong>${esc(syncEmail)}</strong></p>
         <button type="button" class="text-btn danger" id="sync-out">Sign out</button>`
      : `<div class="fields">
           <input id="sync-email" type="email" autocomplete="email" placeholder="Email">
           <input id="sync-password" type="password" autocomplete="current-password" placeholder="Password">
         </div>
         <div class="add"><button type="button" class="text-btn" id="sync-in">Sign in</button>
         <button type="button" class="text-btn" id="sync-create">Create account</button></div>
         ${syncNote ? `<p class="status">${esc(syncNote)}</p>` : ""}`;
  }
  async function syncSignIn(create: boolean) {
    const d = root.querySelector<HTMLDialogElement>("#settings")!;
    const email = d.querySelector<HTMLInputElement>("#sync-email")!.value.trim();
    const password = d.querySelector<HTMLInputElement>("#sync-password")!.value;
    const m = await import("./sync");
    try {
      await m.signIn(email, password, create);
      settings.synced = true;
      syncEmail = m.user()?.email ?? email;
      syncNote = "";
      saveSettings(settings);
      if (await m.reconcile(data)) saveLocal(data);
      lastSaved = synced();
    } catch (e) {
      syncNote = m.message(e);
    }
    openSettings();
  }
  if (settings.synced) {
    // Restore the session and pull any newer profile/phrases from another device.
    void import("./sync").then(async (m) => {
      const u = await m.ready;
      if (!u) return;
      syncEmail = u.email ?? "";
      if (await m.reconcile(data)) {
        saveLocal(data);
        lastSaved = synced();
        renderStage();
      }
    }).catch(() => {});
  }

  // ---------- settings ----------
  let settingsListeners: AbortController | undefined;
  function openSettings() {
    const d = $<HTMLDialogElement>("settings");
    settingsListeners?.abort(); // re-rendering the dialog must not stack listeners
    settingsListeners = new AbortController();
    const signal = settingsListeners.signal;
    const p = data.profile;
    d.innerHTML = `
      <form method="dialog" class="settings">
        <header><h2 id="settings-title">Settings</h2><button class="text-btn" value="done">Done</button></header>
        <h3>Privacy</h3>
        <div class="card">
          <label class="switch"><input type="checkbox" id="set-cloud" ${settings.cloudSuggestions ? "checked" : ""}> <span>Use cloud when on-device AI isn't available</span></label>
          <label class="switch"><input type="checkbox" id="set-voice" ${settings.cloudVoice ? "checked" : ""}> <span>Expressive cloud voice</span></label>
        </div>
        <p class="muted small">Runs in this browser: suggestions (when available) and the default voice. Sent to Google only if switched on: your typed text and conversation for suggestions; the one sentence you chose for the expressive voice.</p>
        <h3>About you</h3>
        <div class="card fields">
          <input id="set-name" placeholder="Your name" value="${esc(p.name)}">
          <input id="set-people" placeholder="People in your life, e.g. Meena (wife)" value="${esc(p.people)}">
          <input id="set-places" placeholder="Places" value="${esc(p.places)}">
          <input id="set-style" placeholder="How you talk, e.g. short, dry humour" value="${esc(p.style)}">
        </div>
        <h3>Saved phrases</h3>
        <div class="card">
          <ul class="phrases">${data.phrases
            .map((ph, i) => `<li><span>${esc(ph)}</span><button type="button" class="text-btn danger" data-del="${i}" aria-label="Delete ${esc(ph)}">Delete</button></li>`)
            .join("")}</ul>
          <div class="add"><input id="set-new" placeholder="Add a phrase"><button type="button" class="text-btn" id="set-add">Add</button></div>
          ${Object.keys(data.spokenCounts).length ? `<button type="button" class="text-btn danger" id="set-forget">Forget learned phrases</button>` : ""}
        </div>
        <p class="muted small">Sentences you say often are learned in this browser and added to your quick phrases.</p>
        <h3>Sync</h3>
        <div class="card" id="sync-card">${syncCard()}</div>
        <p class="muted small">Sign in to use the same profile and saved phrases on your iPhone and here. Conversations and learned phrases are never synced.</p>
        <div class="card">
          <button type="button" class="text-btn danger" id="set-clear-convo">Clear conversation</button>
        </div>
        <p class="muted small">The conversation is kept in memory only and is never saved or synced.</p>
        <p class="small"><a href="#eval">Run evaluation</a></p>
      </form>`;
    const q = <T extends HTMLElement>(id: string) => d.querySelector<T>(`#${id}`);
    const persist = () => {
      settings.cloudSuggestions = q<HTMLInputElement>("set-cloud")!.checked;
      settings.cloudVoice = q<HTMLInputElement>("set-voice")!.checked;
      Object.assign(data.profile, {
        name: q<HTMLInputElement>("set-name")!.value,
        people: q<HTMLInputElement>("set-people")!.value,
        places: q<HTMLInputElement>("set-places")!.value,
        style: q<HTMLInputElement>("set-style")!.value,
      });
      saveSettings(settings);
      generate = makeGenerate(settings.cloudSuggestions, cfg);
      if (synced() === lastSaved) return;
      lastSaved = synced();
      data.updatedAt = Date.now();
      saveLocal(data);
      if (settings.synced) void import("./sync").then((m) => m.push(data)).catch(() => {});
    };
    d.addEventListener("change", persist, { signal });
    d.addEventListener("click", (e) => {
      const t = e.target as HTMLElement;
      if (t.dataset.del) {
        data.phrases.splice(Number(t.dataset.del), 1);
      } else if (t.id === "set-add") {
        const v = q<HTMLInputElement>("set-new")!.value.trim();
        if (v && !data.phrases.includes(v)) data.phrases.push(v);
      } else if (t.id === "set-forget") {
        data.spokenCounts = {};
      } else if (t.id === "set-clear-convo") {
        Object.assign(s, { turns: [], partner: "" });
      } else if (t.id === "sync-in" || t.id === "sync-create") {
        void syncSignIn(t.id === "sync-create");
        return;
      } else if (t.id === "sync-out") {
        void import("./sync").then(async (m) => {
          await m.signOutUser();
          settings.synced = false;
          syncEmail = "";
          saveSettings(settings);
          openSettings();
        });
        return;
      } else return;
      persist();
      openSettings(); // re-render the list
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
