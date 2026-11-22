# Voicebridge v2 Implementation Plan

> **For agentic workers:** REQUIRED SUB-SKILL: Use superpowers:subagent-driven-development (recommended) or superpowers:executing-plans to implement this plan task-by-task. Steps use checkbox (`- [ ]`) syntax for tracking.

**Goal:** Add structured output + streaming, instant replies, Look (photo context) and iPhone on-device tools to Voicebridge on web and iOS, without dropping v1 suggestion quality.

**Architecture:** Everything extends the existing single `suggest()` path on each platform. New pure logic (JSON parsing, partial-stream extraction, reply/scene/time prompt fields, carer cue detection) goes into the shared TS + Swift cores and is pinned by `shared/vectors.json`. Platform code only wires SDK calls (Firebase AI Logic hybrid: `responseConstraint`/`responseSchema` + `generateContentStream` on web; `@Generable` + `streamResponse(generating:)` + `FoundationModels.Tool` on iOS), camera/Vision, EventKit/Core Location, and UI.

**Tech Stack:** Vite + vanilla TS + Vitest (web); SwiftUI, iOS 26, Swift 6, XcodeGen, Firebase iOS ≥ 12.13 (FirebaseAILogic, Apple Foundation Models), Vision, EventKit, CoreLocation, ContactsUI, MessageUI (iOS); Firebase Remote Config, Hosting.

**Spec:** `docs/superpowers/specs/2026-11-22-voicebridge-v2-design.md` (v1: `docs/superpowers/specs/2026-11-22-voicebridge-design.md`)

## Global Constraints

- Nothing is spoken or sent without the user's tap. `messageCarer` only drafts; the system Messages sheet sends.
- Cloud only when the user switched cloud suggestions on. Web Look with no on-device model and cloud off → Look hidden.
- Photos live in memory only; never written to disk, logged, or synced. "People to text" are local only, never synced.
- First suggestion = plainest expansion of what was typed, never containing tool facts. Questions stay questions.
- `messageCarer` only registered when the typed text starts with a cue (`txt`, `text`, `tell`, `msg`) followed by a name matching "People to text".
- Permission prompts (Calendar, Location) only from Settings toggles, never mid-conversation.
- Eval gate: iPhone on-device ≥ 87.5% main / 73% held-out; cloud ≥ 40/40 main, 19/20 held-out; Chrome Nano ≥ its prompt-v6 plain-path score. Below → `structured_output=false` for that platform.
- Tool eval bar: ≥ 8/10, zero wrong drafts. Below → trim tool descriptions, then cut `whereAmI`.
- Schema: `{ "sentences": string[1..3], "urgent": boolean }`.
- Shared logic changes land in BOTH cores with vectors; `cd web && npx vitest run` and `cd ios/Core && swift test` both green after every task.
- Never commit App Check debug tokens, `ios/Local.xcconfig`, `.env.local`.
- Deadline 1 Dec 2026 03:30 IST; cut order: Task 8's `whereAmI`, then Task 8 entirely; never Tasks 1–5.

## Review Focus

1. **Stale async results** — a structured/streamed result, reply, or scene description arriving after the typed/partner text changed or after speaking must be dropped (no tiles reappearing). Pinned in Tasks 2, 3, 5 by the existing `input.typed !== s.typed` style guard extended to partner + mode.
2. **Malformed / partial JSON** — truncated stream, JSON wrapped in ``` fences, extra prose, `sentences` empty or >3, non-string entries → must still yield valid tiles via fallback. Pinned by `parseSuggestions`/`partialSentences` vectors (Task 1).
3. **Token budget on iPhone (4,096)** — instructions + prompt + scene text + tool definitions must fit; overflow makes on-device fail and (with cloud on) silently send everything to Gemini. Pinned by a `maxLength` buildPrompt vector with all fields maxed (Task 1) and the tool eval (Task 8).
4. **Carer cue false positives** — "text" inside ordinary sentences (`the txt is small`), names that are prefixes of other words, case → no draft. Pinned by `carerCue` vectors (Task 1).
5. **Permission denied / revoked** — Calendar or Location denied or revoked later → tool not registered (or returns "not available"), suggestions still work. Pinned by manual check in Task 8 steps.

---

### Task 1: Shared core — structured parsing, prompt fields, reply prompt, carer cue

**Files:**
- Modify: `web/src/core.ts`, `ios/Core/Sources/VoicebridgeCore/Core.swift`
- Modify: `shared/vectors.json`, `shared/defaults.json`
- Modify: `web/src/core.test.ts`, `ios/Core/Tests/VoicebridgeCoreTests/CoreTests.swift`
- Modify: `scripts/rc-template.mjs` (boolean → `valueType: "BOOLEAN"`), regenerate `remoteconfig.template.json`

**Interfaces:**
- Produces (TS; Swift mirrors with camelCase, `AppConfig` gains `replyTemplate: String`, `structuredOutput: Bool`):
  - `Config` += `reply_template: string; structured_output: boolean`
  - `PromptInput` += `scene?: string; now?: string` (Swift: `scene: String = ""`, `now: String = ""`)
  - `parseSuggestions(raw: string): { sentences: string[]; urgent: boolean } | null`
  - `partialSentences(rawSoFar: string): string[]` — only sentences whose closing quote has arrived
  - `buildReplyPrompt(input: PromptInput, cfg: Config): string`
  - `buildInstructions(cfg: Config, structured: boolean): string` (signature change; plain path appends the v1 "one per line…" rule, structured path appends the JSON rule)
  - `carerCue(typed: string, names: string[]): string | null` — returns the matched name
  - `suggestionOptions(sentences: string[], typed: string, n: number): Option[]` — the cleanup half of `candidateOptions` (dedupe, drop echo, literal last), reused by both paths

- [ ] **Step 1: Add vectors** to `shared/vectors.json`:
  - `parseSuggestions`: `{"sentences":["It was okay.","Okay, but tired."],"urgent":false}` → same; fenced ```` ```json\n{…}\n``` ```` → parsed; `{"sentences":[],"urgent":true}` → `null`; `{"sentences":["a","b","c","d"]}` → first 3, urgent false; `{"sentences":[1,"Fine."]}` → `["Fine."]`; `not json` → `null`; prose before/after a JSON object → parsed.
  - `partialSentences`: `{"sentences":["It was ok` → `[]`; `{"sentences":["It was okay.","Okay, b` → `["It was okay."]`; escaped quote `{"sentences":["He said \"hi\".","` → `["He said \"hi\"."]`; complete object → all.
  - `buildPrompt` (extend existing cases): scene `"Menu: masala dosa, idli"` → contains `In view: Menu: masala dosa, idli`; empty scene → notContains `In view:`; now `"Tuesday 24 November 2026, 3:40 pm"` → contains it; all fields 5000 chars incl. scene → `maxLength` 9000 (scene capped head 400).
  - `buildReplyPrompt`: partner `"Do you want tea or coffee?"`, typed `""` → contains `They just said: "Do you want tea or coffee?"`, notContains `They typed`.
  - `buildInstructions`: structured=true → contains `"sentences"` and notContains `one per line`; false → contains `one per line`.
  - `carerCue` names `["Meena","Anu"]` — the word after a cue (`txt`, `text`, `tell`, `msg`; case-insensitive; must be the first word) matches a name case-insensitively as the full name, a prefix of ≥3 letters, or a skeleton (same first letter, remaining typed letters appear in order, ≥3 letters): `tell mna tired` → `Meena`; `txt Meena on my way` → `Meena`; `TEXT anu` → `Anu`; `msg mee hi` → `Meena`; `the txt is small` → `null`; `tell` → `null`; `msg bob hi` → `null`; `tell am tired` → `null` (2 letters).
  - `suggestionOptions`: `["Please open the window.","please open the window","Open the window."]`, typed `pls opn wndw`, n 3 → 2 tiles + literal.

- [ ] **Step 2: Wire tests** in both test files (one loop per new section, same style as existing). Run `cd web && npx vitest run` → FAIL (functions missing); `cd ios/Core && swift test` → FAIL (build errors).

- [ ] **Step 3: Implement in `core.ts`**, then mirror in `Core.swift`. `candidateOptions` becomes line-splitting + `suggestionOptions`. `buildPrompt` fills `{{scene}}` with `In view: <head 400>` or `""`, `{{now}}` with `Now: <now>` or `""`.

- [ ] **Step 4: Update `shared/defaults.json`:**
  - `instructions`: drop the final "Write exactly {{n}} sentences, one per line…" rule (moved into `buildInstructions`); add rules: "The first sentence never adds anything they didn't type. Sentences 2 and 3 may use real details from tools (calendar, place, time) when their words point there." and "Set urgent to true only for pain, breathing, falls or emergencies."
  - `prompt_template`: add `{{now}}` after profile and `{{scene}}` before the conversation.
  - `reply_template`: same layout as `prompt_template` but ending `They just said: "{{partner}}"\nWrite {{n}} short replies they are likely to want to say — varied, e.g. yes, no, something else.`
  - `structured_output`: `true`.
  Run `node scripts/rc-template.mjs` (after the BOOLEAN fix) → `11 parameters`.

- [ ] **Step 5: Run both suites** → all green. Commit: `feat(core): structured parsing, reply prompt, scene/time fields, carer cue`.

---

### Task 2: Web — structured output + streaming

**Files:** Modify `web/src/ai.ts`, `web/src/suggest.ts`, `web/src/app.ts`, `web/src/eval.ts`

**Interfaces:**
- Consumes: Task 1 functions.
- Produces: `makeGenerate(cloudAllowed, cfg)` returns `Generate = (prompt: string, image?: {data: string; mimeType: string}, onPartial?: (sentences: string[]) => void) => Promise<{ text: string; source: Source }>`; `suggest(generate, input, cfg, onPartial?)` returns `SuggestResult & { urgent: boolean }`.

- [ ] **Step 1:** `ai.ts`: when `cfg.structured_output`, add `generationConfig.responseMimeType: "application/json"` + `responseSchema` (Schema.object: `sentences` array of string, `urgent` boolean) to `inCloudParams`, and `onDeviceParams.promptOptions.responseConstraint` with the equivalent JSON schema. Use `generateContentStream`; accumulate `chunk.text()`, call `onPartial(partialSentences(acc))` when it grows. `source` from the final `response.inferenceSource`.
- [ ] **Step 2:** `suggest.ts`: parse with `parseSuggestions`; on `null` fall back to `candidateOptions(raw…)`; return `urgent`. Instructions via `buildInstructions(cfg, cfg.structured_output)`.
- [ ] **Step 3:** `app.ts`: render partial tiles while `thinking` (dimmed until final); on final, if `urgent` and tone is neutral, `setTone("urgent")`. Keep the stale guard.
- [ ] **Step 4:** `eval.ts` uses the same `suggest()` path (so the gate measures what ships) and records `structured: cfg.structured_output` in the results JSON.
- [ ] **Step 5:** `npx tsc --noEmit -p .` clean; `npx vitest run` green; `npm run dev`, open in the built-in browser with cloud on: `ok bt tird` shows tiles streaming, badge "Cloud"; `cant brth` preselects Urgent. Commit: `feat(web): structured output and streaming suggestions`.

---

### Task 3: iOS — structured output + streaming

**Files:** Modify `ios/Voicebridge/Suggester.swift`, `ios/Voicebridge/AppModel.swift`, `ios/Voicebridge/Views/ContentView.swift`, `ios/Voicebridge/Views/EvalView.swift`

**Interfaces:**
- Produces: `@Generable struct Suggestions { @Guide(description: "1 to 3 sentences, plainest first", .count(1...3)) var sentences: [String]; @Guide(description: "true only for pain, breathing, falls or emergencies") var urgent: Bool }`; `Suggester.suggest(_ input: PromptInput, tools: [any FoundationModels.Tool] = [], image: UIImage? = nil, onPartial: @MainActor ([String]) -> Void = { _ in }) async -> SuggestResult` with `SuggestResult.urgent: Bool`.

- [ ] **Step 1:** In `Suggester`, when `config.structuredOutput`: `session.streamResponse(to: prompt, generating: Suggestions.self, options:)`; for each snapshot, `onPartial(snapshot.content.sentences?.compactMap { $0 } ?? [])` (partially generated fields are optional); final → `suggestionOptions`. Else the v1 `respond(to:)` + `candidateOptions`. Source detection unchanged (check the final response's `rawResponse.modelVersion`; if the streamed type doesn't expose it, record the ruling and detect via `SystemLanguageModel.default.availability` + cloudAllowed).
- [ ] **Step 2:** `AppModel`: publish partial options while thinking; apply `urgent` → `tone = .urgent` if neutral; keep `requestID` stale guard.
- [ ] **Step 3:** `xcodebuild -project Voicebridge.xcodeproj -scheme Voicebridge -destination 'generic/platform=iOS' -quiet build` → succeeds. Install on the iPhone (`xcrun devicectl device install app …`); `ok bt tird` streams tiles with "On this iPhone". Commit: `feat(ios): structured output and streaming suggestions`.

---

### Task 4: Eval gate on the structured path

**Files:** Modify `eval/README.md`; add `eval/results-*.json`; maybe `shared/defaults.json` (`structured_output`) or platform override.

- [ ] **Step 1:** iPhone: run `--auto-eval` (on-device) and `--auto-eval --cloud`, save JSON to `eval/`. Compare with gate.
- [ ] **Step 2:** Ask the user to run the web eval in their Chrome with Nano, first with `structured_output=false` (prompt-v6 baseline) then `true`; paste JSON.
- [ ] **Step 3:** Record a table in `eval/README.md`. For any platform under the gate: one prompt-tuning pass allowed; still under → ship that platform with `structured_output=false` (Remote Config condition by platform, or a per-platform default key — builder's ruling, ledgered). Commit: `eval: structured path vs v1 gate`.

---

### Task 5: Instant replies (web + iOS)

**Files:** Modify `web/src/app.ts`, `web/src/suggest.ts`, `ios/Voicebridge/AppModel.swift`, `ios/Voicebridge/Suggester.swift`, `ios/Voicebridge/Views/ContentView.swift`, `shared/eval.json`, `web/src/eval.ts`, `ios/Voicebridge/Views/EvalView.swift`

**Interfaces:**
- Consumes: `buildReplyPrompt`, `suggestionOptions` (typed `""` → no literal tile).
- Produces: `mode: "suggest" | "reply"` in app state on both platforms; `suggest(..., kind: "suggest" | "reply")`.

- [ ] **Step 1:** Add 15 items to `shared/eval.json` with `"kind": "reply"`, `"typed": ""`, `"partner"`, `"expected"` (one acceptable reply, judged by meaning) — e.g. "Do you want tea or coffee?" → "Tea, please."; "Did you sleep well?" → "Not really."; "Shall I call the nurse?" → "Yes, please." Eval runners score `kind: "reply"` separately (hit@3).
- [ ] **Step 2:** Web: on partner change (heard or field Enter) with `s.typed` empty → debounced reply request; render label `Reply to: “…”` above tiles; drop result if partner or typed changed. Typing switches to suggest mode; clearing the field with unchanged partner restores the last replies (cached).
- [ ] **Step 3:** iOS: same in `AppModel` (`heard(_:)` and partner field submit); `ContentView` shows the label.
- [ ] **Step 4:** Build both, verify: web (cloud on) type a partner line → replies appear without typing; iPhone heard line → replies. Run reply eval on iPhone on-device + cloud; log in `eval/README.md` (no gate; report). Commit: `feat: instant replies to what the other person said`.

---

### Task 6: Look — web

**Files:** Create `web/src/look.ts`; modify `web/src/ai.ts`, `web/src/app.ts`, `web/src/style.css`

**Interfaces:**
- Produces: `readScene(file: File, cloudAllowed: boolean, cfg: Config): Promise<{ text: string; via: "on-device" | "cloud" } | null>`; app state `scene: { text, via, at, thumb } | null`.

- [ ] **Step 1:** `ai.ts`: on-device `createOptions.expectedInputs` add `{ type: "image" }`; a `describeImage(dataB64, mimeType)` call using the hybrid model with prompt "List what's here that someone might want to talk about: written text (menu items, labels, signs) and key objects. Under 60 words." (plain text, not structured). Mode `ONLY_ON_DEVICE` when cloud off.
- [ ] **Step 2:** `look.ts`: downscale to ≤1024 px JPEG via canvas (keeps tokens and memory small), call `describeImage`, return text + `inferenceSource`. Header camera button (`<input type="file" accept="image/*" capture="environment" hidden>`); hidden when `device === "unavailable" && !settings.cloudSuggestions`.
- [ ] **Step 3:** Scene chip above tiles: thumbnail (object URL, revoked on remove), "Read in this browser" / "Looked with cloud", ×; expires after 10 min. `input.scene = scene?.text` in every suggest/reply request; re-run suggestions when the scene changes.
- [ ] **Step 4:** Privacy copy (onboarding + Settings) names photos. Verify with cloud on in the built-in browser using a menu photo from `docs/` fixtures (add `eval/look/menu.jpg`, a self-made photo or rendered menu image, no third-party content): `dsa` → masala dosa sentence. Commit: `feat(web): Look — photo context for suggestions`.

---

### Task 7: Look — iOS

**Files:** Create `ios/Voicebridge/Look.swift`, `ios/Voicebridge/Views/CameraView.swift`; modify `AppModel.swift`, `ContentView.swift`, `ios/project.yml` (`NSCameraUsageDescription`)

**Interfaces:**
- Produces: `enum Look { static func read(_ image: UIImage, cloudAllowed: Bool, config: AppConfig) async -> Scene? }`, `struct Scene { var text: String; var via: Source; var at: Date; var thumb: UIImage }`.

- [ ] **Step 1:** `Look.read`: `VNRecognizeTextRequest` (`.accurate`, language correction on) → joined lines, head 400. If `cloudAllowed && text.count < 20`: `ai.generativeModel(modelName: config.cloudModel).generateContent(prompt, image)` (JPEG ≤1024 px) → `via: .cloud`. Else `via: .onDevice`. Empty both → `nil` with status "Couldn't read anything in that photo."
- [ ] **Step 2:** `CameraView`: `UIImagePickerController` (`.camera`, falls back to `.photoLibrary` in Simulator) wrapped in `UIViewControllerRepresentable`. Header camera button in `ContentView`.
- [ ] **Step 3:** Scene chip (thumbnail, "Read on this iPhone" / "Looked with cloud", ×), 10-min expiry, `input.scene`. Image kept only in `AppModel` memory; cleared on × / expiry / `clearConversation`.
- [ ] **Step 4:** Build, install, verify on the iPhone with a printed/on-screen menu: on-device route badge; with cloud on, a photo with no text (a cup) → "Looked with cloud". Commit: `feat(ios): Look — on-device text reading with cloud scene fallback`.

---

### Task 8: iPhone tools + Settings

**Files:** Create `ios/Voicebridge/Tools.swift`, `ios/Voicebridge/Views/MessageComposer.swift`; modify `Suggester.swift`, `AppModel.swift`, `LocalStore.swift` (`carers: [Carer]`, local only — excluded from `Sync`), `Views/SettingsView.swift`, `Views/ContentView.swift`, `ios/project.yml` (`NSCalendarsFullAccessUsageDescription`, `NSLocationWhenInUseUsageDescription`), `shared/eval.json` (tool items), `Views/EvalView.swift`

**Interfaces:**
- Consumes: `carerCue` (Task 1), `Suggester.suggest(tools:)` (Task 3).
- Produces: `struct NowTool`, `struct NextEventsTool`, `struct WhereAmITool`, `struct MessageCarerTool` conforming to `FoundationModels.Tool` (each `@Generable` Arguments, short `description`); `struct Carer: Codable { name, phone }`; `AppModel.draft: (carer: Carer, text: String)?`; `func tools(for typed: String) -> [any Tool]`.

- [ ] **Step 1:** Tools:
  - `NowTool` — no args → formatted date/time (en, device time zone).
  - `NextEventsTool` — `days: Int` (`@Guide(.range(1...7))`) → up to 5 events "title, weekday time, location"; returns "Calendar not available." if not authorized.
  - `WhereAmITool` — one-shot `CLLocationManager.requestLocation` (async wrapper, 5 s timeout) + `CLGeocoder.reverseGeocodeLocation` → "name, street, area, city"; "Location not available." on failure/denied.
  - `MessageCarerTool` — `name`, `message` → sets `AppModel.draft` on the main actor; returns "Draft ready for <name>." / "No carer called <name>."
  - `tools(for:)`: always `NowTool`; `NextEventsTool` if Calendar toggle on + authorized; `WhereAmITool` if Location toggle on + authorized; `MessageCarerTool` only if `carerCue(typed, carers.map(\.name)) != nil`.
- [ ] **Step 2:** Settings → "Let suggestions use": Calendar and Location toggles (requesting permission on switch-on; footer: "When cloud suggestions are on, what these read may be sent with a request. Your location is turned into a place name by Apple."). "People to text": `CNContactPickerViewController` add (no Contacts permission), swipe to delete.
- [ ] **Step 3:** Message tile in `ContentView` when `draft != nil` ("Text Meena: …", distinct style); tap → `MFMessageComposeViewController` prefilled (`canSendText()` false → tile disabled with "Messages isn't set up on this iPhone"). Draft cleared when typed text changes or after compose finishes.
- [ ] **Step 4:** Tool eval: 10 items in `shared/eval.json` with `"kind": "tool"`, a fixed fake context injected by `EvalView` (stub tools returning fixed calendar/place/carers, so runs are repeatable) — e.g. `apt` → suggestion 2 or 3 contains "3 pm"; `whr am i` → contains "Apollo Hospital"; `tell mna tired` → draft for Meena; `the txt is small` → no draft; `whn nxt apt` → first suggestion is the question. Run on-device; record; apply the bar (≥8/10, zero wrong drafts), trim/cut per constraints.
- [ ] **Step 5:** Manual: deny Location → no `whereAmI`, suggestions still work; revoke Calendar in Settings app → tool returns "not available", no crash. Build, install. Commit: `feat(ios): on-device tools — time, calendar, place, text a carer`.

---

### Task 9: Docs, privacy, deploy

**Files:** Modify `README.md`, `docs/demo-script.md`, `docs/screenshots/*`, `ios/Voicebridge/Views/OnboardingView.swift`, `web/src/app.ts` (copy), `eval/README.md`

- [ ] **Step 1:** README: new "What's new in v2" with the four features, where each Firebase AI Logic capability is used (structured output, streaming, image input, function calling — file links), updated results tables, privacy table rows for photos and tools.
- [ ] **Step 2:** Demo script rewritten around the four wow moments within 3 minutes (reply → Look → calendar → text carer → hybrid badge switch).
- [ ] **Step 3:** New screenshots (iPhone: replies, Look chip, message tile; web: replies, Look). 
- [ ] **Step 4a:** Remove the dev-only Remote Config bypass (`import.meta.env.DEV` early return in `web/src/firebase.ts`, `ConfigStore.v2DevBundledOnly` in `ios/Voicebridge/Config.swift`) — added in Task 5 because the deployed template still holds v1's prompt.
- [ ] **Step 4:** `node scripts/rc-template.mjs && firebase deploy --only hosting,remoteconfig`; smoke-test live site. Both suites green. Commit: `docs: v2 README, demo script, screenshots`.
