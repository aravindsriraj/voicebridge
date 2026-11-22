# Voicebridge — design

Working name. A faster, private voice for adults who can spell but can't speak.
Built for the #BuildHybridAI hackathon (Firebase AI Logic hybrid inference), but
designed to be shippable to real users afterwards.

## 1. Intent and why

People who can spell but can't speak — ALS/MND, cerebral palsy, laryngectomy,
dysarthria after stroke (language intact) — communicate through AAC
(augmentative and alternative communication) apps by typing every letter, often
with one finger, a switch, or eye tracking. That is a small fraction of speaking
speed, so conversations move on without them.

Voicebridge lets the user type a few letters (`ok bt tird`) and offers 3–4 full
sentences that fit the conversation ("It was okay, but I'm tired."). The user
taps one and it is spoken, ideally in their own Apple Personal Voice.

Why hybrid is essential, not decorative:

- **Latency** — a suggestion that arrives after ~1–2 s is too late in live talk.
- **Privacy** — these are conversations with doctors, partners, carers.
- **Cost** — AAC is used all day; per-keystroke cloud inference would make a free
  app unaffordable. On-device inference is free.
- **Offline** — must work in hospitals and places without signal.
- **Cloud adds** what the device can't: expressive TTS voices, a fallback for
  devices without an on-device model (only with consent), and opt-in sync.

Prior art: Google Research's SpeakFaster showed LLM abbreviation expansion speeds
up eye-gaze typing for people with ALS. Nobody ships it as a private, free
consumer app.

The user (hackathon entrant) explicitly wants something with real-world impact if
rolled out publicly — not something that only looks good in a demo.

## 2. Goals, non-goals, anti-goals

Goals
- Measurable keystroke savings, shown to the user ("Saved 18 of 27 keys").
- First suggestion visible within ~1.5 s of the user pausing, on-device.
- Works fully offline on a device with an on-device model.
- Fully usable with iOS Switch Control and Eye Tracking (standard accessible
  controls, large targets).
- Two platforms: iOS app (primary) + Chrome web app (companion).

Non-goals (v1)
- Picture-symbol grids, children's AAC, aphasia support.
- Phone calls / telephony.
- Android (no Nano-capable test device; may be added later as cloud-fallback).
- Medical advice of any kind.

Anti-goals (failure even if it "works")
- **Speaking anything the user didn't choose.** Never auto-speak. The literal
  typed text is always one of the options.
- Sending conversation content to the cloud without the user having switched
  cloud fallback on.
- Suggestions that put words in the user's mouth: bland "AI voice" sentences that
  don't sound like them. Profile + saved phrases exist to counter this.
- Polishing the demo at the expense of the real loop working reliably.

## 3. Constraints

- Deadline: **1 Dec 2026, 03:30 IST** (30 Nov, 14:00 PT). Today is 22 Nov.
- Test hardware: iPhone 16 Pro (Apple Intelligence), Chrome desktop on a Mac.
  OnePlus 12R is not Nano-capable (not on ML Kit GenAI device list).
- Submission: public GitHub repo with an OSS license (Apache-2.0), README showing
  Firebase AI Logic is imported and called at runtime, ≤3-min English YouTube
  demo, text description. Hosted demo strongly encouraged.
- App Check is required. Debug tokens are acceptable for judging but must never be
  committed to the repo.
- **iOS on-device (Apple Foundation Models via Firebase AI Logic):**
  firebase-ios-sdk ≥ 12.13.0 via Swift Package Manager only (`FirebaseAILogic`,
  `FirebaseAppCheck`). Text-in/text-out only, streaming supported, ~4096-token
  request limit. Structured output and function calling are "supported" on-device
  but **not yet documented** — do not depend on them. API shape:
  `HybridModel(primary:, secondary:)`, `ai.generativeModelSession(model:)`,
  `session.respond(to:)` / `streamResponse(to:)`. A session keeps chat history;
  create a new session per request for single-turn use.
  `response.rawResponse.modelVersion` tells which model ran
  (`apple-foundation-models-system-language-model` = on-device).
  `FirebaseAI.SystemLanguageModel.default.availability` gives the reason when
  on-device is unavailable (not eligible / Apple Intelligence off / model not
  ready).
- **Web on-device (Chrome Prompt API via Firebase AI Logic):** Chrome desktop
  139+, JS SDK ≥ 12.5 (default cloud fallback `gemini-3.5-flash-lite` from v13).
  Single-turn only (no chat), structured JSON output supported on-device,
  9216-token limit. `InferenceMode` = `PREFER_ON_DEVICE` | `ONLY_ON_DEVICE` |
  `PREFER_IN_CLOUD` | `ONLY_IN_CLOUD`; `response.inferenceSource` =
  `ON_DEVICE` | `IN_CLOUD`. First request may trigger a multi-minute model
  download — call the SDK's on-device model init on app load.
- Don't use Gemini 1.x/2.x model names. Model names come from Remote Config.
- On-device model usage is governed by Apple's Foundation Models acceptable-use
  requirements.

## 4. Approaches considered

1. **Native iOS (SwiftUI) primary + light Chrome web companion — chosen.** Two
   real platforms (Grand Prize gives strong consideration to multi-platform);
   iOS is where AAC users already are. Web is built only after the iOS core loop
   works.
2. iOS only, fully polished. Lowest risk, still eligible for Best iOS App, but
   gives up the multi-platform consideration.
3. Flutter for both. Rejected: Firebase's hybrid docs cover native iOS, Android
   and Web only; risk of no on-device inference at all.

The user picked user group A (literate users) over symbol-based AAC, and left the
build approach to me.

## 5. The product

### Core loop (both platforms)

1. **Partner speaks** (iOS; on the web only where on-device recognition exists). On-device speech recognition transcribes
   it; the app shows `They said: "How was the appointment?"`. Mic is a visible
   toggle, off by default.
2. **User types** letters / abbreviations / partial words.
3. **On pause** (debounced after a word boundary), the app sends a single-turn
   prompt with: the partner's last utterance, the last few exchanges, the user's
   profile facts and top saved phrases, and the typed text. The model returns 3
   candidate sentences. Stale in-flight requests are cancelled.
4. **Candidates appear as large buttons**, plus the literal typed text as the
   last option. Tapping one speaks it and appends it to the conversation log.
5. A small badge shows where the suggestion ran (⚡ on-device / ☁ cloud), and a
   counter shows keystrokes saved.

```
┌─────────────────────────────┐
│ They said: "How was the     │
│ appointment?"         🎤 on │
├─────────────────────────────┤
│ ▶ It was okay, but I'm tired│
│ ▶ Okay, but tiring.         │
│ ▶ Fine. Bit tired now.      │
│ ▶ "ok bt tird"  (as typed)  │
├─────────────────────────────┤
│ ok bt tird▌      ⚡ on-device│
│ [ keyboard ]                │
│ Saved 18 of 27 keys         │
└─────────────────────────────┘
```

Also: a **Quick phrases** row (saved + most-used sentences, one tap to speak),
and **tone buttons** (neutral / warm / urgent / joking) that apply to the next
spoken sentence.

### Inference routing

| Request | Where | Why |
|---|---|---|
| Sentence suggestions | On-device. Cloud fallback **only if the user turned on "Use cloud when on-device isn't available"** (off by default) | latency, privacy, cost, offline |
| Neutral speech | On-device: Apple Personal Voice if the user authorised it, else system voice (`AVSpeechSynthesizer`); Chrome `speechSynthesis` on web | offline, own voice |
| Expressive tone speech | If the user has a Personal Voice: **on-device** tone via `AVSpeechUtterance` rate/pitch/volume (keeps their own voice). Otherwise, and only if **"Expressive cloud voice"** is on (separate toggle, off by default): Gemini TTS (`gemini-3.8-flash-tts`, called client-side through Firebase AI Logic, no backend) speaking **only the exact chosen sentence**; the tone is applied on the phone as pitch/speed, because TTS models read tone instructions aloud or change words (eval/README.md). Offline → on-device voice | device can't do expressive synthesis |
| Partner speech → text (iOS) | On-device speech recognition (on-device required) | privacy |

**First-run consent (my call):** on first launch the app checks on-device
availability. If it's available, cloud stays off and nothing is asked. If it
isn't, one onboarding screen explains why ("This device can't run the AI
privately") and asks "Use Google's cloud for suggestions?" with Yes / Not now.
That is an explicit user choice, so it respects the anti-goal, and a judge on a
machine without an on-device model gets a working app with one tap.
The same screen offers "Expressive cloud voice" separately.

Implementation of the opt-in on iOS: when cloud fallback is off, the session uses
the system model only (single model, no `HybridModel`); when on, a `HybridModel`
with system primary and cloud secondary. On web: `ONLY_ON_DEVICE` vs
`PREFER_ON_DEVICE`. When on-device is unavailable and cloud is off, the app says
why (using the availability reason) and still offers literal typing + speech +
quick phrases.

### What the user types (my call)

Primary style: **shortened words with spaces** — partial words, dropped vowels,
common shorthand (`ok bt tird`, `wat tim dr`, `pls opn wndw`). Word boundaries
make this tractable for a small on-device model. Secondary, measured in the eval
but not promised in v1: **word-initial letters without spaces** (`iwobit`, the
SpeakFaster style), which saves more keys but is much harder. If the eval shows
on-device handles initials acceptably, it's a v1 bonus; if not, it's future work.
Plain full-word typing must always work too (the model then completes/polishes).

### Prompt contract

- Output: exactly N (default 3) candidate sentences, **one per line, no
  numbering**, in the user's voice (first person), short, plain. The app parses
  lines, trims, dedupes, drops empties, and caps at N. On web, structured JSON
  output (`{candidates: string[]}`) may be used since it's supported on-device.
- Token budget: keep the whole prompt well under 4096 tokens on iOS — include
  only the last few exchanges and the top saved phrases/profile facts.
- The prompt template, N, number of context turns, and cloud model names live in
  **Remote Config** with in-app defaults.

### User data

- **Profile** (user-edited): name, people in their life, places, a few
  "how I talk" notes (e.g. "short, dry humour, says 'cheers'").
- **Saved phrases** (user-edited) and **frequently spoken sentences** (learned
  locally).
- **Conversation log**: on device only, never synced, user can clear it.
- **Sync** (opt-in, requires sign-in): profile and saved phrases only, in
  Firestore under the user's uid, so the same profile works on iPhone and Chrome.
  App is fully usable signed out.

### Firebase products

- **AI Logic** — Agent Platform Gemini API provider (formerly Vertex AI; postpaid on Blaze, `global` location); hybrid suggestions; cloud TTS. Cloud suggestion model: `gemini-3.5-flash-lite` (chosen by eval, see `eval/README.md`).
- **App Check** — debug provider in development; App Attest (iOS) /
  reCAPTCHA v3 (web, my call: avoids needing billing) for the hosted build.
- **Remote Config** — prompt template, model names, N, context size.
- **Auth** — only for sync.
- **Firestore** — `users/{uid}` profile + phrases; security rules restrict each
  user to their own documents.
- **Hosting** — the web app.

### Web companion (Chrome)

Same loop for people who use a computer (many eye-gaze systems are desktop-based),
with partner listening only where the browser can recognise speech on-device
(Web Speech `processLocally`, checked with `SpeechRecognition.available()`);
elsewhere there is no Listen button, so audio never goes to a server. A typed
"What did they say?" field is always available as context. Same prompt, same Remote Config,
same Firestore profile when signed in.

**The hosted web app is the thing judges can actually try** (my call — most
judges won't install an iOS build), so it must be sturdy, not a sketch: complete
core loop, first-run consent screen, clear on-device/cloud status, works on any
Chrome via the consent-based cloud path. Hosted on Firebase Hosting.

### Evaluation harness (both platforms)

A hidden debug screen that runs a fixed set of ~50 realistic conversation
snippets (partner line + abbreviation + intended sentence) through the model and
reports: hit-rate@3 (intended meaning among candidates — judged by a simple
normalized-text match plus manual review), average latency, keystroke savings,
and on-device vs cloud. Used on day 1 to prove the core works on both devices,
and to compare prompt versions. Its results go in the README and demo — this is
the "it really works" evidence.

Eval data source (my call): written by us, covering everyday AAC situations
(care, medical appointments, family, small talk, urgent needs) in both typing
styles. The README states plainly that the set is self-authored. Feedback from a
speech-language therapist or AAC user, if the entrant gets it, is quoted in the
submission as the outside validation.

## 6. Safety and trust

- Never auto-speak; literal text always available; candidates are editable
  before speaking (tap-and-hold → edit) — builder may cut editing if time-boxed,
  literal option is not optional.
- No medical advice; suggestions are only rephrasings of what the user typed.
- Clear, plain privacy screen: what runs on-device, what goes to the cloud, and
  the toggles that control it.
- No debug tokens or secrets in the repo.

## 7. Risks

1. **On-device suggestion quality/latency** may be too weak for abbreviation
   expansion. Mitigation: day-1 spike with the eval harness; tune prompt; reduce
   to 2 candidates; expand only on word completion. If it still fails, the
   fallback product is word-/phrase-completion rather than full abbreviation
   expansion.
2. Undocumented iOS structured output → plain-line parsing (decided above).
3. Personal Voice may be unavailable on the test phone (requires the user to have
   created one). Demo must work with the system voice too.
4. Judges can't easily install an iOS app → hosted web app is the try-it
   surface; iOS distribution per §9.
5. Chrome on-device model download can take minutes → init on load, show status.

## 8. Left to the builder

- Speech recognition API choice on iOS (older `SFSpeechRecognizer` with
  on-device required vs newer iOS 26 APIs).
- Keyboard: system keyboard with large text field for v1 is my call; a custom
  big-key keyboard only if time allows.
- Debounce timing, streaming vs non-streaming, exact prompt wording.
- Local storage mechanism (SwiftData / file; IndexedDB / localStorage on web).
- Web stack (my call: Vite + vanilla TypeScript, Firebase JS SDK; no framework).
- Auth provider(s) for sync.
- Visual design details.

## 9. iOS distribution to judges

No paid Apple Developer Program membership, so no TestFlight. Decided:

- The iOS app runs on the entrant's own iPhone 16 Pro, signed with a free Apple
  account (free provisioning profiles expire after ~7 days — re-run from Xcode
  before recording the demo).
- Judges see iOS through the **demo video** and the **source code**; the README
  gives clear build-and-run steps for anyone with Xcode and an Apple
  Intelligence device.
- App Check on iOS uses the **debug provider** (accepted for submissions); the
  debug token is kept out of the repo (local, gitignored config). App Attest is
  out of scope for v1.
- The **hosted web app** is the judges' hands-on experience (see §5 Web).
