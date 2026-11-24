# Voicebridge v3 Implementation Plan

> **For agentic workers:** REQUIRED SUB-SKILL: Use superpowers:subagent-driven-development (recommended) or superpowers:executing-plans to implement this plan task-by-task. Steps use checkbox (`- [ ]`) syntax for tracking.

**Goal:** Add picture tiles (a built-in set plus personal tiles drawn by Gemini) and "sounds like me" learned examples to the iOS and web apps, and document Personal Voice.

**Architecture:** Tiles are labels that feed a new `tiles_template` prompt through the existing hybrid suggest pipeline, so on-device first, structured output and streaming are unchanged. Image generation (`image_model`) is a cloud-only, one-off call made when a personal tile is created. Images are stored on the device (iOS Application Support, web IndexedDB). Learned typed→chosen pairs are stored in `LocalData` and the most similar 3 are rendered into `{{examples}}`.

**Tech Stack:** SwiftUI + FirebaseAILogic (HybridModel / Foundation Models), TypeScript + Vite + firebase/ai, Vitest, Swift Testing (`ios/Core`), Remote Config.

**Spec:** `docs/superpowers/specs/2026-11-24-voicebridge-v3-design.md`

## Global Constraints

- Shared logic lands in BOTH cores (`web/src/core.ts`, `ios/Core/Sources/VoicebridgeCore/Core.swift`) with cases in `shared/vectors.json`. After every task, `cd web && npx vitest run` and `cd ios/Core && swift test` are both green.
- New config keys go in `shared/defaults.json` only; regenerate with `node scripts/rc-template.mjs`.
- Image model: `gemini-nano-banana-2.1`, Agent Platform backend, location `global`, `responseModalities: [IMAGE]`, 1:1 aspect.
- No photo or label leaves the device unless cloud is on AND the user tapped **Make picture** for that tile.
- Tile images and learned pairs are never synced (`Sync.swift` / `sync.ts` push only profile + phrases; don't add fields there).
- Tiles: minimum 64 pt, label always visible under the picture, VoiceOver/aria label = tile label.
- Learned: at most 50 pairs; at most 3 in a prompt; each pair capped at 40 (typed) + 120 (chosen) characters.
- Never commit App Check debug tokens, `ios/Local.xcconfig` or `web/.env.local`.
- Feature freeze end of 28 Nov. Cut order: Task 6 (web personal tiles) first, then Task 7.

## Review Focus

1. **Rapid tile taps / removing tiles while a request is running.** Only suggestions for the current strip may show; an emptied strip shows none. (Test: Task 4 Step 3, Task 3 Step 3.)
2. **Switching Letters ↔ Pictures while a request is running.** Suggestions for the other mode must never appear. (Same tests.)
3. **Image model returns no image** (text-only answer, safety block, empty candidates). The sheet shows the fallback choices and is never stuck. (Test: Task 2 Step 1 `tileImageFrom`.)
4. **Odd photos:** HEIC or huge photos on iOS, PNG or huge files on the web. They're always sent as JPEG ≤1024 px, and used as the raw-photo fallback at 512 px. (Test: Task 6 Step 1 `squareJpeg`; iOS reuses `Look`'s downscale.)
5. **IndexedDB unavailable** (private window, blocked storage). Personal tiles still work for the session in memory, with no crash. (Test: Task 6 Step 1 `tileStore` fallback.)

---

### Task 0: Confirm image generation works on the project

- [ ] **Step 1:** Start the web dev server (`cd web && npx vite`). In the browser console on localhost (App Check debug token from `.env.local`), run one `getGenerativeModel(ai, {model: "gemini-nano-banana-2.1", generationConfig: {responseModalities: ["IMAGE"]}}).generateContent("a flat icon of a cup of tea")`.
Expected: the response has an `inlineData` part with `image/png` or `image/jpeg`.
- [ ] **Step 2:** If it fails with quota or permission errors, STOP and ask the user (quota form / billing). The whole art pipeline depends on it. No commit.

### Task 1: Shared core: tiles prompt, learned examples, config

**Files:**
- Create: `shared/tiles.json`
- Modify: `shared/defaults.json`, `shared/vectors.json`, `web/src/core.ts`, `web/src/core.test.ts`, `ios/Core/Sources/VoicebridgeCore/Core.swift`, `ios/Core/Tests/VoicebridgeCoreTests/CoreTests.swift`, `remoteconfig.template.json` (generated)

**Interfaces (Produces):**
- TS: `type Learned = { typed: string; chosen: string }`; `PromptInput.learned?: Learned[]`; `PromptInput.words?: string[]` (personal tile labels); `Config.tiles_template: string`; `Config.image_model: string`
- TS: `buildTilesPrompt(input: PromptInput, labels: string[], cfg: Config): string`
- TS: `pickExamples(learned: Learned[], typed: string, k: number): Learned[]`
- TS: `recordLearned(learned: Learned[], typed: string, chosen: string, max: number): Learned[]` (returns a new array)
- Swift mirrors: `public struct Learned: Codable, Equatable { typed, chosen }`; `PromptInput.learned: [Learned]`, `.words: [String]` (default `[]`); `AppConfig.tilesTemplate`, `.imageModel`; `buildTilesPrompt(_ input: PromptInput, labels: [String], config: AppConfig) -> String`; `pickExamples(_ learned: [Learned], typed: String, k: Int) -> [Learned]`; `recordLearned(_ learned: [Learned], typed: String, chosen: String, max: Int) -> [Learned]`
- `shared/tiles.json`: `{ "style": String, "groups": [String], "tiles": [{ "id", "label", "group" }] }`. Image asset name = `tile-<id>`.

**Rules the code must follow:**
- `pickExamples`: tokens = lowercase, split on non-letters/digits. A pair's score = 10 × (whole tokens shared with `typed`) + (tokens where one is a prefix of the other, both ≥2 chars, not already whole matches). Score 0 → excluded. Sort by score descending, ties by original index (index 0 = newest). Take `k`.
- `recordLearned`: trim both; skip if either is empty or if `norm(typed) == norm(chosen)` (lowercase, letters/digits/spaces only). Remove any existing pair with the same `norm(typed)`, insert the new pair at index 0, cap at `max`, and cap the stored lengths at 40/120.
- `fillPrompt` renders `{{examples}}` as `Their own past examples:\n"bd" → "Bruno, down!"` (one per line, from `pickExamples(input.learned ?? [], input.typed, 3)`), or `""` when there are none. It renders `words` inside the profile block as `Their words: Bruno; Meena's mug` (first 10, each capped at 30), or omits the line when empty.
- `buildTilesPrompt` fills `cfg.tiles_template` with the same fields plus `{{tiles}}` = labels joined by `", "` (first 12). `typed` and examples are not used.

- [ ] **Step 1: Write the vectors.** Add sections to `shared/vectors.json`:
  - `pickExamples`:
    - `{learned:[{typed:"bd",chosen:"Bruno, down!"},{typed:"tea pls",chosen:"Tea, please."}], typed:"bd", k:3, expected:[{typed:"bd",chosen:"Bruno, down!"}]}`
    - no overlap → `[]`
    - prefix: typed `"wlk"`, learned `[{typed:"wlkd",chosen:"I walked."}]` → that pair
    - whole beats prefix: learned `[{typed:"brnz",…},{typed:"brn",…}]`, typed `"brn"` → `brn` first
    - tie → newest (index 0) first
    - `k:1` truncates
  - `recordLearned`:
    - adds to the front
    - same typed (case/space-insensitive) replaces the old pair and moves to the front
    - `typed:"Yes", chosen:"yes."` skipped
    - empty skipped
    - cap: 3 pairs with `max:3` + new → 3, oldest dropped
    - long chosen capped at 120
  - `buildTilesPrompt`:
    - labels `["me","drink","tea","hot"]` → contains `They tapped these pictures, in order: me, drink, tea, hot` and `Name: Ravi`; notContains `They typed`
    - 13 labels → the 13th absent
  - `buildPrompt` (new cases):
    - with `learned` matching typed → contains `Their own past examples:` and `"bd" → "Bruno, down!"`
    - with non-matching learned → notContains `Their own past examples`
    - with `words:["Bruno"]` → contains `Their words: Bruno`

- [ ] **Step 2: Write the defaults.** In `shared/defaults.json`:
  - Add `"image_model": "gemini-nano-banana-2.1"`.
  - Add `"tiles_template"`: the same structure as `reply_template`, with the last lines replaced by: `They cannot type. They tapped these pictures, in order: {{tiles}}\nWrite {{n}} sentences they most likely mean, using every picture in order. The first sentence is the plainest. Never add anything the pictures don't say.`
  - Add `{{examples}}` to `prompt_template` on its own line after the phrases line.

  Create `shared/tiles.json`:
  - 30 tiles in groups People (me, you, family, carer, doctor), Needs (drink, eat, toilet, pain, tired, cold, hot, help, medicine), Feelings (happy, sad, scared, bored), Things (tea, water, tv, phone, glasses), Places (home, outside, bed), Answers (yes, no, wait, again).
  - `style`: `"Flat, friendly pictogram on a plain white background. Thick dark outlines, 3–4 soft colours, no text, no letters, centred, one clear subject, high contrast. Subject: "`.

- [ ] **Step 3: Wire tests** in both test files, one loop per new section in the existing style.
  - Run `cd web && npx vitest run`. Expected: FAIL (functions missing).
  - Run `cd ios/Core && swift test`. Expected: FAIL (build errors).
- [ ] **Step 4: Implement** the functions in both cores per the rules above.
  - Add `tilesTemplate` and `imageModel` to `AppConfig`, and `learned` and `words` to both `PromptInput`s. Optional or defaulted, so existing callers compile.
- [ ] **Step 5:** Run both suites. Expected: all green (web 81 + new, Swift 18 + new). Run `node scripts/rc-template.mjs`. Expected: the template has 13 parameters.
- [ ] **Step 6: Commit** `feat(core): tiles prompt, learned examples, image model config`.

### Task 2: Starter tile art, made with Firebase AI Logic

**Files:**
- Create: `web/src/tile-art.ts`, `web/src/tile-art.test.ts`, `web/make-tiles.html` (dev only), `scripts/tiles-to-ios.mjs`
- Modify: `web/vite.config.ts` (dev-only middleware), `web/src/ai.ts` (export the `ai` instance if not already)
- Output (committed): `web/public/tiles/tile-<id>.png` ×30, `ios/Voicebridge/Assets.xcassets/tile-<id>.imageset/` ×30

**Interfaces (Produces):**
- `tileImageFrom(response: { candidates?: { content?: { parts?: { inlineData?: { mimeType: string; data: string } }[] } }[] }): { mimeType: string; data: string } | null`. Returns the first image part, or null.
- `makeTileImage(label: string, style: string, photo?: { mimeType: string; data: string }): Promise<{ mimeType: string; data: string }>`. Uses `cfg.image_model` with `responseModalities: [IMAGE]` and `imageConfig: {aspectRatio: "1:1"}`. The prompt is `style + label` (with a photo: `"Turn this photo into the following. " + style + label`). Throws `Error("no-image")` when `tileImageFrom` returns null.

- [ ] **Step 1: Test** `tile-art.test.ts`:
  - `tileImageFrom` returns the image part when parts are `[text, inlineData png]`.
  - It returns null for text-only parts, empty `candidates`, or a missing `content`.
  - Run → FAIL.
- [ ] **Step 2: Implement** `tile-art.ts`. Run → PASS.
- [ ] **Step 3: Dev middleware.** In `vite.config.ts`, add a plugin with `apply: "serve"` that handles `POST /__save-tile?id=<id>`. The body is base64 PNG; write it to `web/public/tiles/tile-<id>.png`. Reject ids not matching `^[a-z0-9-]+$`.
  - `make-tiles.html` loads `tiles.json`, calls `makeTileImage` for each tile one at a time, shows each result, and POSTs it. A `?only=<id>` parameter regenerates a single tile.
- [ ] **Step 4:** Run it in the browser pane on localhost. Look at all 30. Regenerate unclear ones with `?only=`.
  - Expected: 30 PNGs, each recognisable at 64 pt.
  - Resize each to 256 px with `sips -Z 256` so each is under 40 KB.
- [ ] **Step 5:** `node scripts/tiles-to-ios.mjs` creates one imageset per PNG (a single universal image, `Contents.json`). Expected: 30 imagesets, and `xcodebuild … build` succeeds.
- [ ] **Step 6: Commit** `feat: starter picture tiles generated with Gemini via Firebase AI Logic`. Both suites green.

### Task 3: iOS Pictures board

**Files:**
- Create: `ios/Voicebridge/Views/PicturesBoard.swift`, `ios/Voicebridge/Tiles.swift`
- Modify: `ios/Voicebridge/AppModel.swift`, `ios/Voicebridge/Views/ContentView.swift`, `ios/project.yml` (bundle `../shared/tiles.json` like `defaults.json`)

**Interfaces:**
- Consumes: `buildTilesPrompt`, `AppConfig.tilesTemplate` (Task 1); `tile-<id>` assets (Task 2).
- Produces:
  - `struct Tile: Codable, Identifiable, Hashable { id, label, group: String; builtIn: Bool }`
  - `enum TileCatalog { static let style: String; static let groups: [String]; static let builtIns: [Tile] }`
  - `AppModel.mode: InputMode` (`.letters` / `.pictures`), `AppModel.tapped: [Tile]`, `tap(_:)`, `removeTapped(at:)`, `clearTapped()`

- [ ] **Step 1:** `AppModel.refresh()`:
  - In `.pictures` mode with non-empty `tapped`, build the prompt with `buildTilesPrompt(input, labels: tapped.map(\.label), config:)` and pass it to the existing `suggest` path. Reply mode, the reply cache and carer messages are skipped.
  - The literal tile is "Say as tapped" (labels joined with spaces) only when `tapped.count == 1` and the tile is in group Answers.
  - The existing request token or cancellation guard must also discard results when `mode` or `tapped` changed since the request started.
  - Switching mode clears suggestions.
- [ ] **Step 2:** `PicturesBoard`:
  - A tapped strip (tap to remove, plus a clear button).
  - The shared suggestions view.
  - A `LazyVGrid` by group, adaptive with a 72 pt minimum. Each tile shows its image and label, with an accessibility label.
  - A Letters/Pictures segmented `Picker` in the header. The dock (keyboard) is hidden in pictures mode.
- [ ] **Step 3: Verify on the iPhone** (build + `devicectl` install/launch as in v2):
  - Tap me · drink · tea · hot. Expected: three sentences stream in, with badge "On this iPhone".
  - Tap four tiles fast, then clear. Expected: no suggestions show.
  - Switch to Letters mid-stream. Expected: no tile suggestions appear in Letters.
  - Take a screenshot for the README.
- [ ] **Step 4: Commit** `feat(ios): picture tiles board`. Swift core suite green.

### Task 4: Web Pictures board

**Files:**
- Create: `web/src/tiles.ts`, `web/src/tiles.test.ts`
- Modify: `web/src/app.ts`, `web/src/style.css`

**Interfaces:**
- Consumes: Task 1 core and Task 2 PNGs at `/tiles/tile-<id>.png`.
- Produces:
  - `type Tile = { id: string; label: string; group: string; builtIn: boolean; src: string }`
  - `builtInTiles(): Tile[]` (from `shared/tiles.json`)
  - `tilesKey(mode: "letters" | "pictures", tapped: Tile[]): string` (identity of a request)

- [ ] **Step 1: Test** `tiles.test.ts`:
  - `builtInTiles()` has 30 tiles, all with `src` starting `/tiles/tile-`.
  - `tilesKey` differs when the mode, the order or the count changes, and is equal for equal input.
  - Run → FAIL. Implement → PASS.
- [ ] **Step 2:** In `app.ts`:
  - Add a Letters/Pictures toggle button (`aria-pressed`).
  - The board has a strip, the shared `#options`, and a grid of `<button>`s with `<img alt="">` + label text.
  - `scheduleSuggest` in pictures mode uses `buildTilesPrompt`. On each result, drop it unless `tilesKey` at start equals the current `tilesKey` (the same place as the existing stale guard).
  - `#typed` dock hidden in pictures mode.
- [ ] **Step 3: Verify in Chrome** on localhost:
  - The same three checks as Task 3 Step 3. Expected: badge "In this browser" with Nano, otherwise "Cloud" (cloud on).
- [ ] **Step 4: Commit** `feat(web): picture tiles board`. Both suites green.

### Task 5: iOS personal tiles

**Files:**
- Create: `ios/Voicebridge/TileArt.swift`, `ios/Voicebridge/Views/AddTileView.swift`
- Modify: `ios/Voicebridge/Tiles.swift`, `ios/Voicebridge/LocalStore.swift`, `ios/Voicebridge/Views/PicturesBoard.swift`, `ios/Voicebridge/AppModel.swift`

**Interfaces:**
- Produces:
  - `LocalData.myTiles: [Tile]?`
  - `TileFiles.url(for id: String) -> URL` (Application Support `tiles/<id>.png`)
  - `TileArt.make(label: String, photo: UIImage?, config: AppConfig) async throws -> UIImage` (cloud; `FirebaseAI.firebaseAI(backend: .agentPlatform(location: "global")).generativeModel(modelName: config.imageModel, generationConfig: GenerationConfig(responseModalities: [.image]))`, the photo downscaled the way `Look` does it, throws when `inlineDataParts` is empty)
  - `AppModel.addTile(label:group:image:)`, `deleteTile(_:)`, `renameTile(_:to:)`
- Consumes: `TileCatalog.style`; `PromptInput.words` (fill from `myTiles` labels in `refresh()` for both modes).

- [ ] **Step 1:** `AddTileView`: label field, group picker, photo button (`CameraView` with camera/library).
  - With cloud on: a consent line (exact text from the spec) and a **Make picture** button, then a preview with **Use** / **Try again** / **Use my photo instead**.
  - With cloud off: **Save** uses the photo (centre-cropped square, 512 px) or a plain tile (rounded colour + label).
  - Errors show inline with the same fallbacks, and the spinner always stops (`defer`).
- [ ] **Step 2:** My tiles group in the board, with a "+" tile. Long-press gives Rename / Delete (delete also removes the file).
- [ ] **Step 3: Verify on the iPhone:**
  - Photo of an object + "Bruno" with cloud on. Expected: a styled tile appears.
  - Airplane mode, tap Bruno · walk. Expected: a sentence with "Bruno", badge "On this iPhone".
  - Cloud off. Expected: the photo tile is saved, and no network request is made.
- [ ] **Step 4: Commit** `feat(ios): personal picture tiles made with Gemini image generation`.

### Task 6: Web personal tiles

**Files:**
- Create: `web/src/tile-store.ts`, `web/src/tile-store.test.ts`
- Modify: `web/src/app.ts`, `web/src/store.ts` (`LocalData.myTiles?: Tile[]` without `src`), `web/src/look.ts` (export the downscaler if needed)

**Interfaces:**
- Produces:
  - `tileStore(): { put(id: string, blob: Blob): Promise<void>; get(id: string): Promise<Blob | undefined>; remove(id: string): Promise<void>; persistent: boolean }`. IndexedDB `voicebridge-tiles`. Falls back to an in-memory `Map` with `persistent: false` when `indexedDB` is missing or `open` throws.
  - `squareJpeg(file: Blob, size: number): Promise<Blob>` (centre crop, JPEG).

- [ ] **Step 1: Test** `tile-store.test.ts` (Vitest node env has no `indexedDB`):
  - `tileStore().persistent === false`.
  - put/get/remove round-trip in memory.
  - Run → FAIL. Implement → PASS.
  - `squareJpeg` is browser-only, so check it manually in Step 3.
- [ ] **Step 2:** An add-tile `<dialog>` mirroring Task 5 Step 1: label, group, file input, consent line, Make picture / Use / Try again / Use my photo instead. It calls `makeTileImage` (Task 2).
  - When `!persistent`, show "These tiles will be lost when you close this window."
  - Fill `words` from `myTiles` labels.
- [ ] **Step 3: Verify in Chrome:**
  - Make a tile from a PNG photo, reload. Expected: the tile is still there.
  - In an incognito window. Expected: the warning shows and nothing crashes.
- [ ] **Step 4: Commit** `feat(web): personal picture tiles`. Both suites green.

### Task 7: Sounds like me: record, use, measure

**Files:**
- Modify: `ios/Voicebridge/LocalStore.swift` (`learned: [Learned]?`), `ios/Voicebridge/AppModel.swift`, `web/src/store.ts`, `web/src/app.ts`, `shared/eval.json`, `web/src/eval.ts`, `ios/Voicebridge/Views/EvalView.swift`, `eval/README.md`

**Interfaces:** Consumes `recordLearned`, `PromptInput.learned` (Task 1).

- [ ] **Step 1:** Record and use learned pairs.
  - **Record:** when a suggestion is spoken in letters mode, and it isn't the literal tile, a saved phrase or a reply-mode tile (`typed` empty), call `learned = recordLearned(learned, typed, chosen, 50)` and save.
  - **Use:** pass `learned` into `PromptInput` in letters mode.
  - **Forget:** the existing "forget what it learned" action also clears `learned` (iOS and web).
- [ ] **Step 2:** Add 10 items with `"style": "personal"` and a `learned` array each to `shared/eval.json`. Examples:
  - `bd` + learned bd→"Bruno, down!"
  - `mt` + learned mt→"Meena, can you bring my tablets?"
  - The `typed` is ambiguous without the pair.
  - `eval.ts` and `EvalView` run personal items twice (with and without `learned`) and report both scores.
- [ ] **Step 3: Measure** on iPhone on-device (`--auto-eval`), Chrome Nano, and cloud.
  - Expected: "with" beats "without" on every engine.
  - Re-run the v2 main set. Expected: within 5 points of v2 (iPhone ~78–85%, Nano 38/40, cloud 40/40).
  - Record the results in `eval/README.md`. If "with" doesn't beat "without", ledger it and cut the feature (revert Step 1's "use").
- [ ] **Step 4: Commit** `feat: sounds like me — learned abbreviations as on-device examples, with eval`.

### Task 8: Docs and release

**Files:** `README.md`, `docs/demo-script.md`, `ios/Voicebridge/Views/SettingsView.swift`, the privacy copy in `web/src/app.ts` and the iOS onboarding/settings footers, `remoteconfig.template.json`

- [ ] **Step 1: README:**
  - Feature sections with try-it examples for Picture tiles, Personal tiles, Sounds like me and Your own voice (Personal Voice, on the iPhone).
  - Add rows to the on-device/cloud tables (image generation = cloud only, at tile creation, with consent).
  - Add rows to the Firebase AI Logic capability table (image generation via Nano Banana).
  - Screenshots; eval results.
- [ ] **Step 2:** Settings shows "Speaking in your Personal Voice" when `speaker.hasPersonalVoice`. Update the privacy copy on both platforms per the spec.
- [ ] **Step 3:** Demo script v3 (under 3:00): add the tiles moment, the Bruno tile + Airplane mode, and the Personal Voice moment; shorten others.
- [ ] **Step 4:** Run the whole-branch final review (executing-plans) and fix Critical/Important findings.
- [ ] **Step 5: Release.**
  - Run `node scripts/rc-template.mjs && cd web && npx vite build && cd .. && firebase deploy --only hosting,remoteconfig`.
  - Smoke-test the live site: Pictures board, one personal tile.
  - Build and install on the iPhone.
  - Push `main`.
  - Commit `release: v3`.
