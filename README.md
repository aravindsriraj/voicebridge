# Voicebridge

**A faster, private voice for people who can't speak.** Type a few letters — `ok bt tird` — and
Voicebridge offers the full sentence you mean — *"It was okay, but I'm tired."* Tap it and it's spoken.

Built for [#BuildHybridAI](https://firebasehybridaihackathon.devpost.com/) with **Firebase AI Logic
hybrid inference**: an iPhone app (Apple Foundation Models on-device) and a web app (Chrome's Gemini
Nano on-device), both falling back to Gemini in the cloud only when the user allows it.

## Screenshots

**iPhone** (Apple's on-device model; badge "On this iPhone")

<table>
  <tr>
    <td align="center"><img src="docs/screenshots/ios-onboarding.png" width="220" alt="First launch: typing 'ok bt tird' becomes 'It was okay, but I'm tired.'"><br><sub>First launch: the idea in one picture</sub></td>
    <td align="center"><img src="docs/screenshots/ios-suggestions.png" width="220" alt="Typing 'pls opn wndw' suggests 'Please open the window.' and two variations, plus 'Say as typed'"><br><sub>A few letters → full sentences, on-device</sub></td>
    <td align="center"><img src="docs/screenshots/ios-speaking.png" width="220" alt="The chosen sentence spoken in a marigold panel, with letters saved"><br><sub>Tap to speak; letters saved</sub></td>
  </tr>
  <tr>
    <td align="center"><img src="docs/screenshots/ios-home.png" width="220" alt="Home screen with quick phrases, tone bar and Listen button"><br><sub>Quick phrases, tones, Listen</sub></td>
    <td align="center"><img src="docs/screenshots/ios-settings.png" width="220" alt="Settings: about you and quick phrases"><br><sub>Profile and phrases, on this iPhone</sub></td>
    <td align="center"><img src="docs/screenshots/ios-sync.png" width="220" alt="Optional sync sheet: sign in to use the same profile on the web"><br><sub>Optional sync with the web app</sub></td>
  </tr>
</table>

**Web** — https://voicebridge-hybrid.web.app (Chrome's Gemini Nano on-device, or cloud with consent)

<table>
  <tr>
    <td align="center"><img src="docs/screenshots/web-suggestions.jpg" width="420" alt="The other person said 'How was the appointment?'; typing 'ok bt tird' suggests 'It was okay, but I'm tired.'"><br><sub>The conversation guides the suggestions</sub></td>
    <td align="center"><img src="docs/screenshots/web-speaking.jpg" width="420" alt="Read-along: the word being spoken is highlighted in marigold"><br><sub>Read-along: each word lights up as it's spoken</sub></td>
  </tr>
  <tr>
    <td align="center" colspan="2"><img src="docs/screenshots/web-onboarding.jpg" width="420" alt="Web first launch with a clear choice to use the cloud when the browser can't run AI privately"><br><sub>No on-device model? The user is asked, plainly, before anything goes to the cloud</sub></td>
  </tr>
</table>

## The problem

People with ALS/MND, cerebral palsy, a removed voice box, or speech loss after a stroke often still
spell perfectly — but typing every letter with one finger, a switch, or eye-gaze runs at a fraction of
speaking speed. Conversations move on without them. Google Research's *SpeakFaster* showed that AI
expansion of abbreviations speeds up eye-gaze typing; Voicebridge brings that to a free, private,
everyday app.

## Why hybrid — on-device first

| Need | Why it must run on the device |
|---|---|
| **Speed** | A suggestion must land in about a second, mid-conversation |
| **Privacy** | These are conversations with doctors, partners and carers |
| **Cost** | AAC is used all day; per-keystroke cloud calls would make a free app impossible |
| **Offline** | Hospitals and homes without signal |

The cloud adds what the device can't — and **only with consent**:

| Request | Where it runs |
|---|---|
| Sentence suggestions | On-device. Cloud (`gemini-3.5-flash-lite`, receiving the typed text, recent conversation, profile and quick phrases) only if the user switches on *"Use cloud when on-device AI isn't available"* — asked once, plainly, at first launch on devices without a local model |
| Hearing the other person | On-device speech recognition only (iOS `requiresOnDeviceRecognition`, web `processLocally`); never a server |
| Speaking | On-device voice (or the user's Apple **Personal Voice**). Optional *Expressive cloud voice* (`gemini-3.8-flash-tts`) receives only the one sentence chosen |
| Sync (optional) | Profile and quick phrases only, after signing in; conversations and learned phrases are never synced or stored online |
| Tone (Warm, Urgent, Playful) | Applied on the device as pitch/speed — see "What we learned" |

## Where Firebase AI Logic is used

- **iOS** — [`ios/Voicebridge/Suggester.swift`](ios/Voicebridge/Suggester.swift): `HybridModel(primary: SystemLanguageModel(guardrails: .permissiveContentTransformations), secondary: geminiModel)` with session `instructions`; on-device only when cloud is off. [`Speaker.swift`](ios/Voicebridge/Speaker.swift): Gemini TTS.
- **Web** — [`web/src/ai.ts`](web/src/ai.ts): `getGenerativeModel` with `InferenceMode.ONLY_ON_DEVICE` / `PREFER_ON_DEVICE`, system instructions for both on-device and cloud, `inferenceSource` for the badge. [`web/src/voice.ts`](web/src/voice.ts): Gemini TTS.
- **Provider** — Agent Platform Gemini API (Vertex AI), `global` location.
- **App Check** — required; debug provider in development (tokens are never committed), Fraud Defense (reCAPTCHA Enterprise) on the hosted web app.
- **Authentication + Cloud Firestore** — optional sync of profile and quick phrases between iPhone and web (`users/{uid}`, last edit wins). Owner-only, schema-validated [security rules](firestore.rules). Code: [`web/src/sync.ts`](web/src/sync.ts), [`ios/Voicebridge/Sync.swift`](ios/Voicebridge/Sync.swift).
- **Hosting** — the web app: https://voicebridge-hybrid.web.app
- **Remote Config** — the prompt (`instructions`, `prompt_template`), model names and tuning live in [`shared/defaults.json`](shared/defaults.json), generated into the Remote Config template by [`scripts/rc-template.mjs`](scripts/rc-template.mjs).

## Results (our evaluation)

[`shared/eval.json`](shared/eval.json): 50 tuning items (40 shortened-word, 10 first-letter) plus **20 held-out items never used for tuning**. Scored by hand on meaning: is the intended sentence among the top 3? Full log: [`eval/README.md`](eval/README.md). The eval set is written by us, not by AAC users.

| Shortened-word typing | Main set (40) | Held-out (15) | Latency |
|---|---|---|---|
| iPhone 16 Pro, Apple on-device model | 87.5% | 73% | ~1.2 s |
| Chrome, Gemini Nano on-device | 92% | — | ~1 s |
| Cloud, `gemini-3.5-flash-lite` | 100% (40/40) | 100% (15/15) | ~1.3 s |

First-letter typing (`iwsw` → "I want some water") works well in the cloud (7/10 main, 4/5 held-out — so 19/20 on the whole held-out set) and poorly on Apple's small model (1–2/10); it isn't promised.

## What we learned (the honest bits)

- **Apple's default guardrails refused 31 of 50 ordinary prompts** ("Thanks for today") as unsafe. Rewriting the user's own text is a *content transformation*; `permissiveContentTransformations` fixed every refusal.
- **Prompt structure mattered more than model size.** Moving fixed rules into session instructions, adding five worked examples (none from the eval set), and forbidding added facts took the iPhone from 75% to 87.5%. `gemini-3.8-flash` matched flash-lite on quality but took 4–11 s, so we kept the cheaper, faster model.
- **TTS models speak their stage directions.** Every way of asking for a tone ("Say warmly:", `[Director's Note: …]`, `[warm]`) was sometimes read aloud or changed the words — Lite read the director's note in 7 of 18 clips. For someone who can't speak, saying words they didn't choose is worse than a flat voice, so the cloud voice gets **only the exact sentence** (flash-tts: 18/18 exact) and tone is applied on the device.

## Safety and trust

- **Nothing is ever spoken without a tap.** What you typed is always offered as *"Say as typed"*.
- The conversation lives in memory only — never stored or synced. Learned phrases can be forgotten in Settings.
- Listening pauses while Voicebridge speaks, so it never hears itself as the other person.
- No medical advice: suggestions only rephrase what was typed.

## Try it

**Web:** https://voicebridge-hybrid.web.app — works in any modern browser (with cloud consent); in Chrome with built-in AI it runs fully on-device. Keyboard: type, press ↑ to reach the suggestions, Enter to speak.

**iPhone:** see *Run it* below (needs Xcode and an Apple Intelligence iPhone), or watch the demo video.

## Run it

**Web** (Chrome 139+; for on-device AI enable `chrome://flags/#prompt-api-for-gemini-nano-multimodal-input`):

```bash
cd web && npm install && npm run dev
```

Open the console, copy the *App Check debug token*, and register it in Firebase console → App Check → your web app → *Manage debug tokens*.

**iOS** (Xcode 26+, an Apple Intelligence iPhone, a free Apple account works):

```bash
cd ios && cp Local.xcconfig.example Local.xcconfig   # set your team ID and bundle ID
brew install xcodegen && xcodegen && open Voicebridge.xcodeproj
```

The repo includes this project's `GoogleService-Info.plist` (public client identifiers only, like the web config; App Check protects the backend), so the app builds and runs against the hosted Voicebridge project as-is — use any bundle ID in `Local.xcconfig`.

**App Check debug token (judges and testers):** run on the device once, copy the line `Firebase App Check debug token: …` from the Xcode console, and [open an issue](https://github.com/aravindsriraj/voicebridge/issues/new?title=App%20Check%20debug%20token) with the token — we'll register it, usually within a day. Until it's registered, Firebase rejects the app's requests; typing and speaking what you typed still work. Or use your own Firebase project: replace the plist with yours and register the token there.

**Your own Firebase project:** Blaze plan, AI Logic with the Agent Platform (Vertex AI) provider, App Check enforced (web: Fraud Defense / reCAPTCHA Enterprise), Authentication with Email/Password, Firestore. Update `web/src/firebase-config.ts`, then:

```bash
node scripts/rc-template.mjs && firebase deploy --only hosting,remoteconfig,firestore:rules
```

**Tests:**

```bash
cd web && npx vitest run
```

```bash
cd ios/Core && swift test
```

Both run the same shared test cases ([`shared/vectors.json`](shared/vectors.json)) against the TypeScript and Swift cores.

## Not yet

Android (no Nano-capable test device), picture-symbol AAC, first-letter typing on small on-device models, testing with AAC users and speech-language therapists.

## License

Apache-2.0 — see [LICENSE](LICENSE).
