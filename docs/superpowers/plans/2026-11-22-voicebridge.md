# Voicebridge Implementation Plan

> **For agentic workers:** REQUIRED SUB-SKILL: Use superpowers:subagent-driven-development (recommended) or superpowers:executing-plans to implement this plan task-by-task. Steps use checkbox (`- [ ]`) syntax for tracking.

**Goal:** An iOS app (primary) and a hosted Chrome web app that expand a few typed letters into full spoken sentences for people who can't speak, using Firebase AI Logic hybrid inference (on-device first, cloud only with consent).

**Architecture:** The pure logic (prompt building, context trimming, parsing the model's output, keystroke maths, voice routing, eval scoring) is written twice, in TypeScript and Swift. Both versions are tested against one shared `shared/vectors.json`, so the platforms can't drift apart. Thin platform layers wrap Firebase AI Logic, speech in/out and storage. Remote Config defaults live in one `shared/defaults.json`, which both apps bundle and which is also turned into the Remote Config template.

**Tech Stack:** Swift 6 / SwiftUI, iOS 26+, XcodeGen, firebase-ios-sdk ≥ 12.13.0 (SPM: FirebaseAILogic, FirebaseAppCheck, FirebaseRemoteConfig, FirebaseAuth, FirebaseFirestore), Speech + AVFoundation. Web: Vite + vanilla TypeScript, `firebase` JS SDK ≥ 13 (`firebase/ai`, app-check, remote-config, auth, firestore), Vitest. Firebase CLI via `firebase`.

**Spec:** `docs/superpowers/specs/2026-11-22-voicebridge-design.md`

**Schedule** (deadline 1 Dec 03:30 IST = 30 Nov 14:00 PT; aim to submit 30 Nov morning IST):

| Day | Date | Tasks |
|---|---|---|
| 1 | 22 Nov | 1, 2 |
| 2 | 23 Nov | 3, 4 → **go/no-go on suggestion quality** |
| 3–4 | 24–25 Nov | 5, 6 |
| 5 | 26 Nov | 7, 8 |
| 6–7 | 27–28 Nov | 9, 10 |
| 8 | 29 Nov | 11 (cuttable), 12 starts |
| 9 | 30 Nov | 12: README, video, submit |

## Global Constraints

- Repo root is `/Users/aravindan/Downloads/hybrid_ai_firebase` (not yet a git repo; Task 1 runs `git init`). License: Apache-2.0.
- iOS deployment target **26.0**; firebase-ios-sdk **≥ 12.13.0** via SPM only (hybrid is SPM-only).
- JS SDK `firebase` **≥ 13.0.0**; Chrome desktop **139+** with `chrome://flags/#prompt-api-for-gemini-nano-multimodal-input` Enabled for on-device.
- Never use Gemini 1.x/2.x model names. Defaults: cloud suggestions `gemini-3.5-flash-lite`, TTS `gemini-3.8-flash-lite-tts`, both read from Remote Config. Provider: **Agent Platform Gemini API** (formerly Vertex AI) — web `new AgentPlatformBackend()`, iOS the SDK's Agent Platform/Vertex backend (check the exact Swift name in FirebaseAILogic).
- On-device iOS output is plain text; **do not use structured output or function calling** (undocumented). Same plain-line contract on web, for parity.
- Cloud is **off by default** for both suggestions (`cloudSuggestions`) and voice (`cloudVoice`). Only the onboarding screen or Settings can turn them on.
- **Never auto-speak.** The literal typed text is always the last option whenever typed text is non-empty.
- Conversation turns are **in memory only** and never synced or written to disk. Only profile and saved phrases are synced, and only when signed in.
- No App Check debug tokens, `GoogleService-Info.plist`, `ios/Local.xcconfig` or `.env.local` in git.
- Text lengths are counted in **Unicode code points** (JS `[...s].length`, Swift `s.unicodeScalars.count`).
- Keys in `shared/defaults.json` are snake_case and are also the Remote Config parameter names.
- Commit messages end with `Co-Authored-By: Claude Opus 5.5 <noreply@anthropic.com>`.

## Review Focus

1. **Model output in an unexpected shape** (numbered, bulleted, quoted, duplicates, extra prose, empty): parsed into clean candidates, and the literal typed text is always offered. Tested in Task 1 and Task 2 through the `candidateOptions` vectors.
2. **Stale responses arriving out of order while the user keeps typing**: only the newest request's suggestions are shown. Tested in Task 9 (`latest.test.ts`) and checked manually in Task 5, step 6.
3. **The app hears its own spoken output as the other person**: the mic is paused while speaking and resumes afterwards. Checked manually in Task 6, step 4.
4. **On-device unavailable with cloud off, offline, or a failing call**: no crash, a plain-language status reason, and the literal option plus quick phrases still work. Tested in Task 9 (`suggest.test.ts`) and checked manually in Task 5, step 6.
5. **A long conversation pushing the prompt past the on-device token limit**: context is trimmed so the prompt stays under 8,000 code points. Tested in Task 1 and Task 2 through the `buildPrompt` long-context vector.

---

### Task 1: Repo, shared contract, and TypeScript core

**Files:**
- Create: `.gitignore`, `shared/defaults.json`, `shared/vectors.json`
- Create: `web/package.json`, `web/tsconfig.json`, `web/vite.config.ts`, `web/src/core.ts`, `web/src/core.test.ts`

**Interfaces:**
- Produces (TypeScript, `web/src/core.ts`):
  - `type Speaker = "me" | "them"`, `type Turn = { speaker: Speaker; text: string }`
  - `type Profile = { name: string; people: string; places: string; style: string }`
  - `type Tone = "neutral" | "warm" | "urgent" | "joking"`
  - `type Config = { prompt_template: string; candidate_count: number; context_turns: number; max_context_chars: number; cloud_model: string; tts_model: string; tts_voice: string; debounce_ms: number }`
  - `type PromptInput = { typed: string; partner: string; turns: Turn[]; profile: Profile; phrases: string[] }`
  - `type Option = { text: string; literal: boolean }`
  - `fillTemplate(template: string, vars: Record<string, string>): string`: replaces `{{key}}` for known keys only and leaves unknown placeholders as they are.
  - `trimTurns(turns: Turn[], maxTurns: number, maxChars: number): Turn[]`
  - `buildPrompt(input: PromptInput, cfg: Config): string`
  - `candidateOptions(raw: string, typed: string, n: number): Option[]`
  - `normalize(s: string): string`, `hitAtK(texts: string[], expected: string, k: number): boolean`
  - `keystrokeSavings(keysTyped: number, spoken: string): { saved: number; total: number }`
  - `voicePath(a: { tone: Tone; hasPersonalVoice: boolean; cloudVoiceOn: boolean; online: boolean }): "local" | "localTone" | "cloud"`
  - `toneProsody(t: Tone): { rate: number; pitch: number }`, `ttsPrompt(text: string, t: Tone): string`
  - `topPhrases(saved: string[], counts: Record<string, number>, limit: number): string[]`
  - `summarizeEval(rs: { hit: boolean; ms: number; source: string; typedKeys: number; expected: string }[]): { n: number; hitRate: number; avgMs: number; savedPct: number; onDevicePct: number }`

- [ ] **Step 1: Init repo and scaffold**

```bash
cd /Users/aravindan/Downloads/hybrid_ai_firebase && git init
npm create vite@latest web -- --template vanilla-ts && cd web && npm i firebase && npm i -D vitest
```
Delete Vite's demo files (`counter.ts`, sample assets and CSS). Add `"test": "vitest run"` to the scripts. `.gitignore` covers: `node_modules`, `web/dist`, `.env.local`, `ios/Local.xcconfig`, `**/GoogleService-Info.plist`, `ios/*.xcodeproj`, `.DS_Store`, `.firebase/`.

- [ ] **Step 2: Write `shared/defaults.json`** (this copy is fixed)

```json
{
  "prompt_template": "You help a person who cannot speak. They type short, abbreviated text; you expand it into what they most likely mean to say out loud.\n\nAbout them:\n{{profile}}\n\nPhrases they often use: {{phrases}}\n\nRecent conversation:\n{{turns}}\n\nThe other person just said: \"{{partner}}\"\n\nThey typed: \"{{typed}}\"\n\nWrite {{n}} different sentences they might mean, in first person, short and natural, in their style. Keep their meaning; do not add new facts. One sentence per line. No numbering, no quotes, no other text.",
  "candidate_count": 3,
  "context_turns": 6,
  "max_context_chars": 6000,
  "cloud_model": "gemini-3.5-flash-lite",
  "tts_model": "gemini-3.8-flash-lite-tts",
  "tts_voice": "Puck",
  "debounce_ms": 400
}
```

`buildPrompt` fills the template as follows:
- `profile`: non-empty fields only, one per line, as `Name: …`, `People: …`, `Places: …`, `Style: …`. If every field is empty, it's `(none)`.
- `phrases`: the first 10 phrases joined with `; `, or `(none)` if there are none.
- `turns`: the trimmed turns as `Me: …` / `Them: …` lines joined with `\n`, or `(none)` if there are none.
- `partner`: the trimmed partner text, or `(nothing yet)` if it's empty.
- `typed`: the trimmed typed text.
- `n`: `cfg.candidate_count`.

- [ ] **Step 3: Write `shared/vectors.json`.** Every case in this step, organised into sections keyed by function name, is mandatory.

- `fillTemplate`:
  - `"Hi {{name}}, {{n}}"` with `{name:"Ana",n:"3"}` → `"Hi Ana, 3"`
  - `"{{a}}{{a}} {{missing}}"` with `{a:"x"}` → `"xx {{missing}}"`
- `trimTurns`:
  - 8 turns with texts `t1`…`t8`, max 6 turns, max 1000 chars → `t3`…`t8`
  - three 10-character turns, max 25 chars → the last 2
  - one turn `"0123456789abcdefghij"`, max 10 chars → `[{text:"abcdefghij"}]`
  - `[]` → `[]`
- `candidateOptions` (`literal` is false unless marked):
  - raw `"1. It was okay, but I'm tired.\n2) Okay, but tiring.\n- \"Fine. Bit tired now.\"\n\n"`, typed `"ok bt tird"`, n 3 → the three clean sentences, then `{text:"ok bt tird", literal:true}`
  - raw `"Yes please\nyes please.\nYes, please!\nNo thanks"`, typed `"ys pls"`, n 3 → `["Yes please","No thanks"]`, then literal `"ys pls"`
  - raw `"A\nB\nC\nD"`, typed `"x"`, n 3 → `A`, `B`, `C`, then literal `"x"`
  - raw `""`, typed `"hlp"` → only the literal `"hlp"`
  - raw `""`, typed `"  "` → `[]`
  - raw `"thanks\nThank you so much"`, typed `"thanks"` → `["Thank you so much"]`, then literal `"thanks"`
  - raw `"Sure"`, typed `"  ok  "` → `["Sure"]`, then literal `"ok"`
- `hitAtK`:
  - `["It was okay, but I'm tired.","x"]`, expected `"it was okay but im tired"`, k 3 → `true`
  - `["a","b","c","It was okay"]`, expected `"It was okay"`, k 3 → `false`
- `keystrokeSavings`:
  - `(10,"It was okay, but I'm tired.")` → `{saved:17,total:27}`
  - `(5,"Hi")` → `{saved:0,total:2}`
  - `(1,"I ❤️ you")` → `{saved:7,total:8}`
- `voicePath`:
  - neutral (any flags) → `local`
  - warm with Personal Voice → `localTone`
  - warm, no Personal Voice, cloud voice on, online → `cloud`
  - warm, no Personal Voice, cloud voice off → `localTone`
  - warm, no Personal Voice, cloud voice on, offline → `localTone`
- `toneProsody`: neutral `{1,1}`, warm `{0.9,0.95}`, urgent `{1.15,1.1}`, joking `{1.05,1.15}`
- `ttsPrompt` with text `"I'm here"`:
  - neutral → `"I'm here"`
  - warm → `"Say warmly and kindly: I'm here"`
  - urgent → `"Say urgently and clearly: I'm here"`
  - joking → `"Say playfully, with a smile: I'm here"`
- `topPhrases`: saved `["I need water","Thank you"]`, counts `{"Thank you":5,"Call my wife":3,"Yes":1,"Turn the TV off":2}`, limit 4 → `["I need water","Thank you","Call my wife","Turn the TV off"]`. The rule:
  - saved phrases come first;
  - then spoken sentences with a count of at least 2 that aren't already saved, by count descending, with ties sorted by text ascending.
- `summarizeEval`:
  - `[{hit:true,ms:400,source:"on-device",typedKeys:10,expected:"It was okay, but I'm tired."},{hit:false,ms:800,source:"cloud",typedKeys:4,expected:"Yes please"}]` → `{n:2,hitRate:0.5,avgMs:600,savedPct:0.63,onDevicePct:0.5}`
  - `savedPct` is the total keys saved on hits divided by the total code points of the expected sentences on hits: 17/27, rounded to 2 decimals.
- `buildPrompt`, two cases, each using the defaults from `shared/defaults.json`:
  - **(a)** typed `"ok bt tird"`, partner `"How was the appointment?"`, turns `[them "Hi Dad", me "Hi love"]`, profile `{name:"Ravi", people:"Meena (wife), Anu (daughter)", places:"", style:"short, dry humour"}`, phrases `["Thank you"]`.
    - Must contain `They typed: "ok bt tird"`, `The other person just said: "How was the appointment?"`, `Them: Hi Dad\nMe: Hi love`, `Name: Ravi`, `Write 3 different sentences`, `Phrases they often use: Thank you`.
    - Must not contain `Places:`.
  - **(b) long context:** 50 turns of 200 `"x"` characters each, partner `""`, every profile field empty, no phrases.
    - The prompt is under 8,000 code points.
    - It contains `"(nothing yet)"` and `About them:\n(none)`.

- [ ] **Step 4: Write `web/src/core.test.ts`.** It imports `../../shared/vectors.json` and `../../shared/defaults.json` and loops over every section with one `it` per case. Run `cd web && npx vitest run`. Expected: FAIL, because the exports don't exist yet.

- [ ] **Step 5: Implement `web/src/core.ts`.**
  - `candidateOptions`:
    - Split on `\n` and strip a leading `^\s*(?:[-*•]|\d+[.)])\s*`, then any surrounding `"“”'` quotes, then trim.
    - Drop empty lines. Dedupe on `normalize`, and drop any line whose `normalize` equals `normalize(typed)`. Take the first `n`.
    - Then append the literal option if `typed.trim()` is non-empty.
  - `normalize`: lowercase, then remove everything that isn't `\p{L}`, `\p{N}` or whitespace, then collapse whitespace and trim.
  - `trimTurns`: take the last `maxTurns`, drop the oldest until the total code points are within `maxChars`, and if a single remaining turn is still over the limit, keep its last `maxChars` code points.

- [ ] **Step 6: Run tests.** `cd web && npx vitest run`. Expected: all PASS.

- [ ] **Step 7: Commit.** `git add -A && git commit -m "feat: shared contract and TS core logic"`

### Task 2: Swift core package (same vectors)

**Files:**
- Create: `ios/Core/Package.swift` (library `VoicebridgeCore`, platforms iOS 26 / macOS 26, so `swift test` runs on the Mac)
- Create: `ios/Core/Sources/VoicebridgeCore/Core.swift`
- Create: `ios/Core/Tests/VoicebridgeCoreTests/CoreTests.swift`

**Interfaces:**
- Consumes: `shared/vectors.json` and `shared/defaults.json`, read from tests via `URL(fileURLWithPath: #filePath)`, walking up to the repo root.
- Produces (Swift, all `public`), the same behaviour as Task 1:
  - `enum Speaker: String, Codable { case me, them }`, `struct Turn: Codable, Equatable { var speaker: Speaker; var text: String }`
  - `struct Profile: Codable { var name, people, places, style: String }`, with a `static let empty`
  - `enum Tone: String, Codable, CaseIterable { case neutral, warm, urgent, joking }`
  - `struct AppConfig: Codable`: camelCase fields decoded with `.convertFromSnakeCase` (`promptTemplate`, `candidateCount`, `contextTurns`, `maxContextChars`, `cloudModel`, `ttsModel`, `ttsVoice`, `debounceMs`)
  - `struct PromptInput { var typed, partner: String; var turns: [Turn]; var profile: Profile; var phrases: [String] }`
  - `struct Option: Equatable, Hashable { var text: String; var literal: Bool }`
  - `enum VoicePath: String { case local, localTone, cloud }`
  - Free functions: `fillTemplate(_:_:)`, `trimTurns(_:maxTurns:maxChars:)`, `buildPrompt(_:_:)`, `candidateOptions(raw:typed:n:)`, `normalize(_:)`, `hitAtK(_:expected:k:)`, `keystrokeSavings(keysTyped:spoken:) -> (saved: Int, total: Int)`, `voicePath(tone:hasPersonalVoice:cloudVoiceOn:online:)`, `toneProsody(_:) -> (rate: Double, pitch: Double)`, `ttsPrompt(_:_:)`, `topPhrases(saved:counts:limit:)`, `summarizeEval(_ rs: [EvalResult]) -> EvalSummary`
  - `struct EvalResult: Codable { var hit: Bool; var ms: Int; var source: String; var typedKeys: Int; var expected: String }`, `struct EvalSummary: Codable, Equatable { var n: Int; var hitRate, avgMs, savedPct, onDevicePct: Double }`

- [ ] **Step 1: Write `CoreTests.swift`** (Swift Testing, `@Test` with arguments). It decodes each `vectors.json` section into small `Decodable` case structs and asserts every case.
- [ ] **Step 2: Run** `cd ios/Core && swift test`. Expected: FAIL, because the symbols are undefined.
- [ ] **Step 3: Implement `Core.swift`.** Match the TS rules in Task 1, step 5 exactly. Count length with `unicodeScalars.count`.
- [ ] **Step 4: Run** `swift test`. Expected: all PASS.
- [ ] **Step 5: Commit.** `git add ios/Core && git commit -m "feat: Swift core logic with shared vectors"`

### Task 3: Firebase project, web AI wiring, eval set, Chrome spike

**Files:**
- Create: `firebase.json`, `.firebaserc`, `shared/eval.json`
- Create: `web/src/firebase.ts`, `web/src/ai.ts`, `web/src/suggest.ts`, `web/src/suggest.test.ts`, `web/src/eval.ts`
- Modify: `web/index.html` (temporary eval-only page, replaced in Task 9)

**Interfaces:**
- Consumes: `buildPrompt`, `candidateOptions`, `hitAtK`, `keystrokeSavings`, `summarizeEval`, `Config`, and `PromptInput` from `core.ts`.
- Produces:
  - `firebase.ts`:
    - `app`, `ai` (`getAI(app,{backend:new GoogleAIBackend()})`)
    - `loadConfig(): Promise<Config>`: Remote Config with defaults from `shared/defaults.json`, `fetchAndActivate`, falling back silently to the defaults when offline
    - App Check:
      - dev sets `self.FIREBASE_APPCHECK_DEBUG_TOKEN = true` when `import.meta.env.DEV`
      - prod uses `ReCaptchaV3Provider(RECAPTCHA_SITE_KEY)`
  - `ai.ts`:
    - `type Source = "on-device" | "cloud"`
    - `type Generate = (prompt: string) => Promise<{ text: string; source: Source }>`
    - `makeGenerate(cloudAllowed: boolean, cfg: Config): Generate`
      - `cloudAllowed` true: `InferenceMode.PREFER_ON_DEVICE`. False: `InferenceMode.ONLY_ON_DEVICE`.
      - `inCloudParams:{model: cfg.cloud_model}`.
      - `onDeviceParams.createOptions` with `expectedInputs:[{type:"text",languages:["en"]}]` and `expectedOutputs` the same.
      - `source` comes from `response.inferenceSource` (`ON_DEVICE` → `"on-device"`).
    - `initOnDevice(cfg, onProgress: (pct: number) => void): Promise<void>`: calls `initializeDeviceModel` and must be called from a click handler.
    - `onDeviceAvailability(): Promise<"available" | "downloadable" | "downloading" | "unavailable">`: uses `LanguageModel.availability()`, or returns `"unavailable"` if `LanguageModel` is undefined.
  - `suggest.ts`:
    - `type SuggestResult = { options: Option[]; source: Source | "error"; ms: number; error?: string }`
    - `suggest(generate: Generate, input: PromptInput, cfg: Config): Promise<SuggestResult>`: never throws. On error it returns `candidateOptions("", input.typed, n)` with `source:"error"` and the error message.

- [ ] **Step 1: Firebase project.** These steps are done by the user, or with the user present.
  - The user runs `firebase login` (interactive).
  - Create the project: `firebase projects:create voicebridge-<suffix>`, then `firebase use`.
  - Register the apps:
    - `apps:create web voicebridge-web`
    - `apps:create ios voicebridge-ios --bundle-id <user's reverse-domain id>`
  - Run `firebase init ailogic`.
  - In the console:
    - Provider is the **Agent Platform Gemini API** (Blaze billing; Gemini Developer API needs prepaid credits).
    - Create a Firestore database (Native mode, nearest region).
    - Turn on Auth → Email/Password.
    - Confirm App Check is **Enforced** for AI Logic.
  - The user creates a reCAPTCHA v3 site key at google.com/recaptcha/admin for `localhost` and `<project>.web.app`, then registers the web app in App Check with it.
  - Put the web config and site key in `web/src/firebase-config.ts`. Both are public values, so commit the file.
- [ ] **Step 2: Write `suggest.test.ts`.**
  - A fake `Generate` returning `{text:"Fine thanks\nAll good", source:"on-device"}` → options `["Fine thanks","All good", literal]` and `source "on-device"`.
  - A fake that throws `new Error("offline")` → options `[literal "ok"]`, `source "error"`, `error "offline"`.
  - Run `npx vitest run suggest`. Expected: FAIL.
- [ ] **Step 3: Implement `suggest.ts`, `ai.ts` and `firebase.ts`.** Time each call with `performance.now()`. Re-run the tests. Expected: PASS.
- [ ] **Step 4: Write `shared/eval.json`.** Use the shape `{ "profile": {...}, "items": [{ "partner", "typed", "expected", "style": "short"|"initials", "area" }] }`, with exactly 50 items:
  - `short`: care 10, medical 10, family 10, small talk 5, urgent 5
  - `initials`: 10
  - Examples:
    - `{"partner":"How was the appointment?","typed":"ok bt tird","expected":"It was okay, but I'm tired.","style":"short","area":"medical"}`
    - `{"partner":"","typed":"pls opn wndw","expected":"Please open the window.","style":"short","area":"care"}`
    - `{"partner":"Want anything?","typed":"iwsw","expected":"I want some water.","style":"initials","area":"care"}`
  - The profile is `Ravi`, with wife Meena and daughter Anu.
- [ ] **Step 5: Implement `eval.ts`.**
  - A "Run eval" button that also calls `initOnDevice`.
  - It runs every item sequentially through `suggest` with the `cloudAllowed` toggle shown on the page, using `PromptInput{typed, partner, turns:[], profile, phrases:[]}`.
  - It shows a table of each item's options, `hitAtK(options texts, expected, 3)`, `ms` and `source`.
  - It shows `summarizeEval` results separately per style, and offers a "Copy JSON" button.
- [ ] **Step 6: Spike in Chrome.**
  - Enable the flag. Run `cd web && npm run dev` and open `localhost:5173`.
  - Register the debug token printed in the console in App Check.
  - Run the eval with cloud **off**, then **on**.
  - Expected: results for all 50 items, `source` = `on-device` for the off run, and no uncaught errors.
  - Save both JSON results to `eval/results-web-2026-11-23.json`.
- [ ] **Step 7: Commit.** `git add -A && git commit -m "feat: web AI wiring, eval set and harness"`

### Task 4: iOS app shell, Suggester, eval screen → go/no-go

**Files:**
- Create: `ios/project.yml`, `ios/Local.xcconfig.example`
- Create: `ios/Voicebridge/VoicebridgeApp.swift`, `Config.swift`, `Suggester.swift`, `Views/EvalView.swift`

**Interfaces:**
- Consumes: `VoicebridgeCore` (Task 2), `shared/defaults.json` and `shared/eval.json` (bundled as resources).
- Produces:
  - `@MainActor final class ConfigStore: ObservableObject { @Published var config: AppConfig; func refresh() async }`: Remote Config with defaults from the bundled `defaults.json`.
  - `enum Source { case onDevice, cloud, error }`
  - `struct SuggestResult { var options: [Option]; var source: Source; var ms: Int; var error: String? }`
  - `final class Suggester`:
    - `init(config: AppConfig, cloudAllowed: Bool)`
    - `func suggest(_ input: PromptInput) async -> SuggestResult`: never throws.
    - `static var onDeviceStatus: String`: the plain-language reason, from `FirebaseAI.SystemLanguageModel.default.availability`.

- [ ] **Step 1: Write `project.yml`.**
  - XcodeGen, app target `Voicebridge`, iOS 26.0, `configFiles` → `Local.xcconfig`, which holds `DEVELOPMENT_TEAM` and `PRODUCT_BUNDLE_IDENTIFIER`. Commit the `.example` copy only.
  - Packages: `Firebase` from `https://github.com/firebase/firebase-ios-sdk` ≥ 12.13.0, plus the local `VoicebridgeCore` at `Core`.
  - Resources: `../shared/defaults.json`, `../shared/eval.json`, `GoogleService-Info.plist`.
  - Info.plist: `NSMicrophoneUsageDescription` = "Voicebridge listens to the person you're talking with so it can suggest replies. Audio is processed on this iPhone." and `NSSpeechRecognitionUsageDescription` = "Speech is turned into text on this iPhone only."
- [ ] **Step 2: App init.** Call `AppCheck.setAppCheckProviderFactory(AppCheckDebugProviderFactory())` **before** `FirebaseApp.configure()`. Add the user's `GoogleService-Info.plist` to `ios/Voicebridge/` (gitignored).
- [ ] **Step 3: Implement `Suggester`.**
  - `let ai = FirebaseAI.firebaseAI(backend: <Agent Platform backend, location global>)`.
  - Create a **new session per call**:
    - cloud allowed: `ai.generativeModelSession(model: HybridModel(primary: FirebaseAI.SystemLanguageModel.default, secondary: ai.geminiModel(name: config.cloudModel)))`
    - otherwise: `ai.generativeModelSession(model: FirebaseAI.SystemLanguageModel.default)`
  - Prompt with `buildPrompt`, call `respond(to:)`, and parse with `candidateOptions(raw:typed:n:)`.
  - `source` is `.onDevice` when `response.rawResponse.modelVersion == "apple-foundation-models-system-language-model"`, otherwise `.cloud`.
  - Any thrown error → literal-only options, `.error`, and the message.
- [ ] **Step 4: `EvalView`.** The same behaviour as web Task 3, step 5: a cloud toggle, a sequential run, a per-item list, per-style summaries, and Copy JSON to the pasteboard. It's reached from a temporary root view for now; Task 5 moves it into Settings.
- [ ] **Step 5: Build and run on the iPhone.**
  - Run `cd ios && xcodegen && open Voicebridge.xcodeproj`. Select the user's free team and run on the iPhone 16 Pro.
  - Register the App Check debug token from the Xcode console.
  - Run the eval with cloud off, then on, and save the JSON to `eval/results-ios-2026-11-23.json`.
  - Expected: 50 results, with on-device as the source in the off run.
- [ ] **Step 6: Go/no-go** (the user and implementer together).
  - Manually review the on-device `short` items: count those where the intended meaning is in the top 3, even if the wording differs.
  - **≥ 60% on both platforms → go.** If one platform is under 60%, discuss before switching only that platform.
  - Otherwise, switch to **phrase completion**: change only `prompt_template`, so the model completes the user's partly typed sentence instead of expanding abbreviations. Re-run the eval, and record the decision and numbers in `eval/README.md`.
  - `initials` scores are recorded but don't gate the decision.
- [ ] **Step 7: Commit.** `git add -A && git commit -m "feat: iOS shell, hybrid suggester, eval screen; go/no-go recorded"`

### Task 5: iOS core loop, onboarding and settings

**Files:**
- Create: `ios/Voicebridge/AppModel.swift`, `Speaker.swift`, `LocalStore.swift`, `Views/ContentView.swift`, `Views/OnboardingView.swift`, `Views/SettingsView.swift`
- Modify: `VoicebridgeApp.swift` (root = onboarding if not yet onboarded, else `ContentView`)

**Interfaces:**
- Consumes: `Suggester`, `ConfigStore`, and core functions.
- Produces:
  - `@MainActor final class AppModel: ObservableObject`:
    - `@Published var typed: String`, `partner: String`, `turns: [Turn]`, `options: [Option]`, `source: Source?`, `status: String`, `keysTyped: Int`, `savedTotal: (saved: Int, total: Int)`
    - `func typedChanged()`: debounces by `config.debounceMs`, cancels the previous `Task`, and applies a result only if its request id is still the latest.
    - `func speak(_ option: Option, tone: Tone)`, `func clearConversation()`
  - `final class Speaker`: `func speak(_ text: String, tone: Tone) async` uses the `local` and `localTone` paths only. Task 7 adds `cloud`.
  - `struct LocalData: Codable { var profile: Profile; var phrases: [String]; var spokenCounts: [String: Int] }`, `final class LocalStore { var data: LocalData; func save() }`: a JSON file in Application Support.
  - `@AppStorage` keys `onboarded`, `cloudSuggestions`, `cloudVoice` (all default `false`).

- [ ] **Step 1: `Speaker` (local paths).**
  - Use `AVSpeechSynthesizer`.
  - Call `requestPersonalVoiceAuthorization` once. If it's authorized, use the first voice whose `voiceTraits.contains(.isPersonalVoice)`; otherwise use the default system voice.
  - Apply `toneProsody` multipliers to `AVSpeechUtteranceDefaultSpeechRate` and `pitchMultiplier`.
- [ ] **Step 2: `AppModel`.**
  - On speak:
    - append `Turn(.me, text)` to `turns`;
    - add `keystrokeSavings(keysTyped:spoken:)` to `savedTotal`;
    - increment `spokenCounts[text]`;
    - reset `typed` and `keysTyped`.
  - `keysTyped` counts every insertion and deletion keystroke, so it's derived from text-field changes as `abs(delta)` in code points.
- [ ] **Step 3: `ContentView`** (spec §5 sketch).
  - "They said" line, option buttons (min height 60 pt, Dynamic Type, `accessibilityLabel` = full sentence), a "(as typed)" label on the literal option, a tone picker, a quick-phrases row from `topPhrases(...)`, a text field with the system keyboard, a ⚡ on-device / ☁ cloud / ⚠ status badge, and a "Saved X of Y keys" counter.
  - Tapping an option speaks it. Nothing speaks without a tap.
- [ ] **Step 4: `OnboardingView`.**
  - If `Suggester.onDeviceStatus` is available: one welcome screen with Start.
  - Otherwise, the text "This iPhone can't run the AI privately (<reason>)." with "Use Google's cloud for suggestions?" Yes / Not now. Yes sets `cloudSuggestions`.
  - A separate "Expressive cloud voice" switch.
  - Set `onboarded = true`.
- [ ] **Step 5: `SettingsView`.**
  - Both cloud toggles, with the plain privacy text: "Runs on this iPhone: suggestions (when available), listening, your voice. Sent to Google only if switched on: your typed text and conversation for suggestions; the one sentence you chose for expressive voice."
  - Profile and phrase editors, Clear conversation, and Run evaluation (opens `EvalView`).
- [ ] **Step 6: Manual check on the iPhone.** Each item must pass:
  - Typing `ok bt tird` shows ≤ 3 suggestions plus "(as typed)" within about 1.5 s with the ⚡ badge.
  - Typing quickly never shows suggestions for older text.
  - Airplane mode with cloud off still gives suggestions on-device.
  - With cloud on and on-device force-failing (temporarily pass an invalid prompt), the ⚠ status appears and the literal option and quick phrases still speak.
  - Turn on Switch Control (Settings → Accessibility) and select and speak an option without touching the screen.
- [ ] **Step 7: Commit.** `git add -A && git commit -m "feat: iOS core loop, onboarding, settings"`

### Task 6: iOS listening to the conversation partner

**Files:**
- Create: `ios/Voicebridge/Listener.swift`
- Modify: `AppModel.swift`, `Views/ContentView.swift` (mic toggle), `Speaker.swift` (completion callback)

**Interfaces:**
- Produces: `@MainActor final class Listener: ObservableObject`:
  - `@Published var isOn: Bool`, `@Published var unavailableReason: String?`
  - `func start(onUtterance: @escaping (String) -> Void)`, `func pause()`, `func resume()`, `func stop()`
- Consumes: `Speaker.speak` now notifies when an utterance finishes, through `AVSpeechSynthesizerDelegate` `didFinish`/`didCancel` and audio-player completion.

- [ ] **Step 1: Implement `Listener`.**
  - Use `SFSpeechRecognizer(locale: .current)`. If `supportsOnDeviceRecognition` is false, set `unavailableReason` ("On-device listening isn't available for this language") and **never fall back to server recognition**.
  - Use `SFSpeechAudioBufferRecognitionRequest` with `requiresOnDeviceRecognition = true` and an `AVAudioEngine` input tap.
  - An utterance ends after 1.2 s without partial-result changes, or on `isFinal`. Emit it, then restart the task.
  - Audio session: `.playAndRecord`, `.defaultToSpeaker`.
- [ ] **Step 2: Wire `onUtterance`.** Set `partner` and append `Turn(.them, text)`. The mic toggle defaults to off and shows `unavailableReason` when there is one.
- [ ] **Step 3: Pause while speaking.** `AppModel.speak` calls `listener.pause()` before speaking and `resume()` when it finishes, including on error or cancel.
- [ ] **Step 4: Manual check.**
  - Someone says "How was the appointment?" → it appears in "They said" within about 2 s of their pause.
  - Tap a suggestion: the spoken sentence does **not** appear as "They said".
  - In airplane mode, listening still works.
- [ ] **Step 5: Commit.** `git add -A && git commit -m "feat: on-device partner listening, paused while speaking"`

### Task 7: Expressive cloud voice (iOS)

**Files:**
- Modify: `ios/Voicebridge/Speaker.swift`

**Interfaces:**
- Consumes: `voicePath`, `ttsPrompt`, `config.ttsModel`, `config.ttsVoice`, and `cloudVoice`.

- [ ] **Step 1: Choose the voice path.** `speak(text, tone)` computes `voicePath(tone:hasPersonalVoice:cloudVoiceOn:online:)`. `online` comes from `NWPathMonitor` status `.satisfied`.
- [ ] **Step 2: `cloud` path.**
  - Create `ai.generativeModel(modelName: config.ttsModel, generationConfig: GenerationConfig(responseModalities: [.audio], speechConfig: SpeechConfig(voiceConfig: .prebuilt(PrebuiltVoiceConfig(voiceName: config.ttsVoice)))))`.
  - Make a unary `generateContent(ttsPrompt(text, tone))`.
  - Take the first `InlineDataPart`. If its MIME type contains `wav`, play it with `AVAudioPlayer(data:)`. If it's `audio/l16`/`pcm`, add a 24 kHz mono 16-bit WAV header first, following the `addWavHeader` in the Firebase skill's `references/tts_generation.md`.
  - Check the exact `SpeechConfig` initializer against that reference file.
- [ ] **Step 3: Fall back.** Any error or a 6 s timeout → speak through the `localTone` path. Speech is never silent.
- [ ] **Step 4: Manual check.**
  - With cloud voice on and no Personal Voice, "warm" sounds noticeably warm and the badge shows ☁.
  - In airplane mode, the same tap speaks locally.
  - With cloud voice off, nothing is sent: check the Xcode network log / Firebase console usage.
- [ ] **Step 5: Commit.** `git add -A && git commit -m "feat: expressive cloud voice with on-device fallback"`

### Task 8: Profile, saved phrases, learned phrases (iOS)

**Files:**
- Modify: `Views/SettingsView.swift`, `Views/ContentView.swift`, `AppModel.swift`

- [ ] **Step 1: Editors.** The profile editor covers name, people, places and "how I talk". The phrases editor supports add, delete and reorder. Both save to `LocalStore`.
- [ ] **Step 2: Prompt and quick phrases.** `PromptInput` uses `profile` and `topPhrases(saved:counts:limit: 10)`. The quick-phrases row shows the first 6, and tapping one speaks it immediately; it's still the user's tap.
- [ ] **Step 3: Manual check.**
  - With profile people `Meena (wife)`, typing `cl mna` offers something with "Meena".
  - Speak "Turn the TV off" twice → it appears in quick phrases.
  - Restart the app: the profile and phrases persist, and the conversation is empty.
- [ ] **Step 4: Commit.** `git add -A && git commit -m "feat: profile and phrase memory"`

### Task 9: Web app, the judges' hands-on version

**Files:**
- Create: `web/src/latest.ts`, `web/src/latest.test.ts`, `web/src/store.ts`, `web/src/voice.ts`, `web/src/app.ts`, `web/src/style.css`
- Modify: `web/index.html` (the full app, with eval at `#eval`), `web/src/eval.ts` (mounted only on `#eval`)

**Interfaces:**
- Consumes: Task 1 core and Task 3 `firebase.ts`, `ai.ts`, `suggest.ts`.
- Produces:
  - `createLatest(): { run<T>(p: Promise<T>): Promise<T | undefined> }`: resolves `undefined` if a newer `run` started first.
  - `store.ts`: `loadLocal(): LocalData`, `saveLocal(d: LocalData)` (localStorage, inside try/catch, with defaults on failure); `settings: { onboarded, cloudSuggestions, cloudVoice }`.
  - `voice.ts`: `speak(text: string, tone: Tone, cfg: Config, cloudVoiceOn: boolean): Promise<void>`. Uses `speechSynthesis` with `toneProsody` and `navigator.onLine`, and treats `hasPersonalVoice` as false.

- [ ] **Step 1: `latest.test.ts`.** Start `run(slow)`, then `run(fast)`; resolve `fast`, then `slow`. Expected: `fast` yields its value and `slow` yields `undefined`. Run it and watch it FAIL. Implement `latest.ts` with an incrementing counter, then re-run. Expected: PASS.
- [ ] **Step 2: `app.ts`, the same loop and copy as iOS (spec §5).**
  - The onboarding consent screen works like Task 5, step 4. Its Start/Yes button calls `initOnDevice` and shows download percent.
  - The reason text comes from `onDeviceAvailability()`. Add a "how to enable on-device in Chrome" link (the flag) when it's `unavailable`.
  - The main screen has an optional "They said" text field, options with `(as typed)`, tones, quick phrases, the badge, the keys-saved counter, a settings panel with both toggles and the privacy text, and profile/phrase editors.
  - Requests are debounced by `cfg.debounce_ms` and wrapped in `createLatest().run`.
  - Keyboard access: Tab and Enter reach and speak every option, with visible focus rings. Buttons are at least 48 px.
- [ ] **Step 3: Cloud voice.** `voice.ts` cloud path: `getGenerativeModel(ai,{model: cfg.tts_model, generationConfig:{responseModalities:["AUDIO"], speechConfig:{voiceConfig:{prebuiltVoiceConfig:{voiceName: cfg.tts_voice}}}}})`, a unary `generateContent(ttsPrompt(...))`, `inlineData` base64 → Blob, and play with `new Audio(URL)`. For PCM, use `pcmToWavBlob` from the skill's `references/tts_generation.md`. On error or a 6 s timeout, fall back to `speechSynthesis`.
- [ ] **Step 4: Run all tests.** `cd web && npx vitest run`. Expected: all PASS.
- [ ] **Step 5: Manual check in Chrome.**
  - With the flag on and cloud off, suggestions appear with ⚡.
  - In a fresh profile **without** the flag, onboarding offers cloud, and with Yes, suggestions appear with ☁.
  - DevTools offline with cloud on and no on-device: ⚠ status, and the literal option and quick phrases still speak.
  - Typing fast never shows stale suggestions.
  - The whole flow works by keyboard alone.
- [ ] **Step 6: Commit.** `git add -A && git commit -m "feat: complete web app"`

### Task 10: Remote Config template, App Check production, hosting

**Files:**
- Create: `scripts/rc-template.mjs`, `remoteconfig.template.json` (generated)
- Modify: `firebase.json` (`hosting.public: "web/dist"`, `remoteconfig.template`, `firestore.rules`)

- [ ] **Step 1: `scripts/rc-template.mjs`.** It reads `shared/defaults.json` and writes `{ "parameters": { key: { "defaultValue": { "value": String(v) }, "valueType": number ? "NUMBER" : "STRING" } } }`. Run `node scripts/rc-template.mjs`. Expected: the file has 8 parameters.
- [ ] **Step 2: Deploy.** `cd web && npm run build && cd .. && firebase deploy --only hosting,remoteconfig`. Expected: a Hosting URL is printed.
- [ ] **Step 3: Check the deployed site.**
  - Open `https://<project>.web.app` in a normal Chrome profile.
  - Expected: the App Check reCAPTCHA v3 token is accepted (no 401/403 in the network tab), and the onboarding → cloud consent → suggestions flow works.
  - Change `candidate_count` to 2 in the console, reload, and see 2 suggestions; then revert it.
- [ ] **Step 4: Commit.** `git add -A && git commit -m "chore: remote config template and hosting"`

### Task 11: Opt-in sync across iOS and web (cuttable on day 8)

**Files:**
- Create: `firestore.rules`, `web/src/sync.ts`, `ios/Voicebridge/Sync.swift`
- Modify: the settings screens on both platforms ("Sync my profile and phrases" plus an email/password sign-in form)

**Interfaces:**
- Document `users/{uid}` = `{ profile: Profile, phrases: string[], updatedAt: serverTimestamp }`. `spokenCounts` and turns are **never** synced.
- `pushLocal()` after every profile/phrase save while signed in. `pullOnSignIn()` takes the remote copy if its `updatedAt` is newer than the local one (last write wins).

- [ ] **Step 1: Rules.** Delegate authoring `firestore.rules` to the **firebase:firestore-rules-author** subagent (required by the Firebase plugin).
  - Allowed: a signed-in user can read and write only `users/{request.auth.uid}`.
  - Only the keys `profile`, `phrases` and `updatedAt` are allowed.
  - `phrases` is a list of at most 200 items, and the doc is under 64 KB.
  - Deny everything else.
- [ ] **Step 2: Deploy rules.** `firebase deploy --only firestore:rules`. Expected: success.
- [ ] **Step 3: Implement sync on both platforms.** Use email/password via Firebase Auth. *ponytail: email/password avoids adding GoogleSignIn on iOS; switch to Google sign-in if real users find passwords a burden.*
- [ ] **Step 4: Manual check.**
  - Sign in on the web, add the phrase "Cheers, love". Sign in on the iPhone with the same account → the phrase appears.
  - In the Firestore console, the doc has no conversation data.
  - Signed out, both apps work fully.
- [ ] **Step 5: Commit.** `git add -A && git commit -m "feat: opt-in profile sync"`

### Task 12: Submission package

**Files:**
- Create: `LICENSE` (Apache-2.0 full text from apache.org), `README.md`, `eval/README.md`, `docs/demo-script.md`

- [ ] **Step 1: README.** Cover:
  - The problem and who it's for, and why hybrid (latency, privacy, cost, offline).
  - The routing table from spec §5.
  - **Where Firebase AI Logic is called**, with links to `ios/Voicebridge/Suggester.swift`, `ios/Voicebridge/Speaker.swift`, `web/src/ai.ts` and `web/src/voice.ts`.
  - The other Firebase products used.
  - Eval results (hit@3, ms, keys saved, on-device vs cloud, per platform), stating that the eval set is self-authored.
  - Build steps for web and iOS, including bringing your own Firebase project, `GoogleService-Info.plist`, `Local.xcconfig`, registering the App Check debug token, and turning on the Chrome flag.
  - Limitations and future work: Android, initials-style typing, symbol AAC.
- [ ] **Step 2: Demo script** (`docs/demo-script.md`, 2:45 max).
  - 0:00 the problem in one sentence, using real footage of slow letter-by-letter typing
  - 0:20 the iPhone conversation: partner speaks → "They said" → `ok bt tird` → tap → spoken with ⚡ shown
  - 1:10 airplane mode, still works
  - 1:30 the expressive voice tone and the privacy screen
  - 1:50 the web app with the same profile, plus cloud consent on a machine without on-device
  - 2:20 the eval numbers
  - 2:35 the close
  - Re-run the app from Xcode the same day (free signing expires after about 7 days).
- [ ] **Step 3: Final verification.**
  - `cd web && npx vitest run` and `cd ios/Core && swift test` both pass.
  - `git ls-files | grep -Ei 'GoogleService|Local.xcconfig|\.env.local'` prints nothing.
  - The hosted URL works in a fresh Chrome profile.
- [ ] **Step 4: Publish (needs the user's explicit OK before pushing anything public).** Create a public GitHub repo, push, check that the license shows in the About section, upload the video to YouTube as public, and fill in the Devpost form (Web + iOS platforms).
- [ ] **Step 5: Commit.** `git add -A && git commit -m "docs: README, eval results, demo script, license"`
