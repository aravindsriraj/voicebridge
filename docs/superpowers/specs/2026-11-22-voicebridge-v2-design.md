# Voicebridge v2: replies, Look, personal context — design

Status: approved approach (2026-11-22). Builds on `2026-11-22-voicebridge-design.md` (v1, shipped).

## Why

Voicebridge is entered in #BuildHybridAI (deadline 1 Dec 2026 03:30 IST). v1 works and meets every
rule, but judges score *how effectively it uses Firebase AI Logic hybrid inference*, product design,
impact and idea quality. v2 adds the features that make it stand out — each one useful to an adult who
can spell but can't speak, each one a visible "wow" in a 3-minute video, and each one using a hybrid
capability v1 doesn't yet use (structured output, streaming, image input, function calling).

Success: the demo video shows (1) the other person asks a question and three replies appear before the
user types anything; (2) a photo of a menu turns `dsa` into "I'd like the masala dosa, please.";
(3) `apt` becomes a sentence with the real appointment time from the calendar; (4) four keystrokes
prepare a text to a carer. All while the badge shows where each step ran.

## Goals

1. **Structured output + streaming** for every suggestion request, both platforms.
2. **Instant replies**: replies to what the other person said, before any typing.
3. **Look**: a photo becomes context for suggestions (web + iPhone).
4. **Personal context (iPhone)**: on-device tools `now`, `nextEvents`, `whereAmI`, `messageCarer`.

## Non-goals

- Android; picture-symbol AAC; translation; HomeKit; weather; Contacts access; Health/medications.
- Multi-turn chat sessions (on-device hybrid doesn't support chat; context stays packed in the prompt).
- Live API (not supported in hybrid).
- Tools on the web (Chrome's on-device model has no function calling).

## Anti-goals (failure even if it "works")

- Anything spoken or sent without the user's tap. Tools prepare; the user acts.
- A photo, location or calendar entry leaving the device without the user having switched cloud on,
  or without the privacy text saying it can.
- Suggestion quality dropping below v1's measured scores (iPhone on-device 87.5% main / 73% held-out;
  Chrome Nano 92%; cloud 40/40).
- Permission prompts popping up mid-conversation.
- Photos stored or synced.

## Constraints

- Hybrid SDK capabilities (Firebase docs, checked 2026-11-22):
  - Web on-device (Chrome Prompt API): single-turn text, **JPEG/PNG image input**, **structured output**
    (`onDeviceParams.promptOptions.responseConstraint`), streaming. No tools. ~9,216-token limit.
  - iPhone on-device (Apple Foundation Models): text only, streaming, **structured output**
    (`respond(to:generating:)` / `streamResponse(to:generating:)` with `@Generable`), **tools**
    (`generativeModelSession(model:tools:instructions:)` taking `FoundationModels.Tool`, also used on
    cloud fallback). No image input. **4,096-token limit** — tool definitions count against it.
- Firebase AI Logic hybrid is Experimental/Public Preview; APIs may shift.
- Free Apple account (no paid developer program); iOS 26; Firebase iOS ≥ 12.13.
- Shared logic stays in the TS + Swift cores, tested against `shared/vectors.json` on both.
- 9 days left including the video. Build order below is also the cut order.

## Approaches considered

| Choice | Picked | Alternatives and why not |
|---|---|---|
| Output format | One shared JSON schema `{sentences, urgent}` via structured output; keep the v1 line parser as fallback if JSON is malformed | Plain text + parser only (no structured-output story, no urgent flag); schema without fallback (one bad response = no suggestions) |
| Reply trigger | Automatic when partner text arrives and nothing is typed | "Suggest replies" button — costs the user a tap, the thing we save |
| iPhone photo route | **B**: on-device text reading (Vision) always; photo to Gemini only if cloud is on (user chose B) | A: on-device only (no scene understanding, weaker hybrid story) |
| How the photo reaches suggestions | Read the photo **once** at capture into a short "scene text"; every later suggestion carries that text | Send the image with every suggestion (image tokens per keystroke; iPhone on-device can't take images anyway) |
| Tools | `now`, `nextEvents`, `whereAmI`, `messageCarer`, iPhone only (user approved) | Contacts, HomeKit, weather, medications — see non-goals |

## Design

### 1. Structured output + streaming (both platforms)

- Schema (shared): `{ "sentences": string[1..3], "urgent": boolean }`.
  - iOS: `@Generable struct Suggestions { @Guide(.count(1...3)) var sentences: [String]; var urgent: Bool }`.
  - Web: JSON schema in `inCloudParams.generationConfig` (`responseMimeType: application/json`,
    `responseSchema`) and `onDeviceParams.promptOptions.responseConstraint`.
- Instructions/prompt templates updated to describe the fields; examples rewritten as JSON.
- Streaming: tiles fill in as sentences complete. iOS uses partially generated snapshots. Web streams
  text chunks and a new core function extracts the complete sentences from partial JSON so far.
- `urgent: true` preselects the Urgent tone (user can change it; it still applies to one sentence).
- **Fallback switch:** Remote Config `structured_output` (default true). If the structured path scores
  below v1 on a platform, that platform ships with it false: the v1 plain-text path (kept, not deleted)
  is used and only the urgent flag is lost; everything else in v2 still ships.
- Every result still passes through the existing cleanup (dedupe, drop echoes of typed text, add
  "Say as typed"). If the JSON doesn't parse, the raw text goes through the v1 line parser.
- New core functions (TS + Swift, vectors): `parseSuggestions(raw) -> {sentences, urgent} | null`,
  `partialSentences(rawSoFar) -> string[]`.

### 2. Instant replies (both platforms)

- Trigger: partner text changes (heard, or entered in "What did they say?") **and** the typed field is
  empty. Debounced like suggestions; the stale-result guard applies (result dropped if the partner text
  changed or the user started typing).
- Prompt: new Remote Config param `reply_template` (same instructions, same schema): "They just said X.
  Write up to 3 short replies the user is likely to want, varied (e.g. yes/no/other)". Same context
  (turns, profile, quick phrases, scene text, tools on iPhone).
- UI: tiles appear under a label "Reply to: “Do you want tea or coffee?”". No "Say as typed" tile
  (nothing typed). Typing any letter switches to normal suggestions; clearing the field brings the
  replies back while the partner text is unchanged.
- Speaking a reply follows the normal path (keystroke savings: 0 typed).
- New core function: `buildReplyPrompt(input, cfg)` with vectors.

### 3. Look (both platforms)

- One camera button in the header. Tap → capture (iOS camera sheet; web file input with
  `capture="environment"`, which falls back to a file picker on desktop).
- The photo is read **once** into `scene: { text: string, via: "on-device" | "cloud", at: time }`:
  - **Web**: a hybrid request with the image (`PREFER_ON_DEVICE` if cloud is on, `ONLY_ON_DEVICE` if
    off): "List what's here that someone might want to talk about: written text (menu items, labels,
    signs) and key objects. Under 60 words." Nano needs `expectedInputs` to include `image`.
    No Nano and cloud off → Look button hidden.
  - **iPhone**: Vision text recognition on-device (`VNRecognizeTextRequest`, accurate). If cloud is on
    **and** recognised text is under ~20 characters, the photo goes to Gemini (cloud model) with the same
    describe prompt. Otherwise the on-device text is used.
- Scene text goes into every suggestion/reply prompt as `In view: …` (capped, like other fields) until
  the user removes it (×) or 10 minutes pass.
- A chip above the tiles shows a thumbnail and "Read on this iPhone" / "Read in this browser" /
  "Looked with cloud", plus ×. The photo stays in memory only; never written to disk or synced.
- Privacy copy names photos under what cloud suggestions may send.
- New core function: `buildPrompt` gains an optional `scene` field (vectors updated).

### 4. Personal context — iPhone tools

Four `FoundationModels.Tool`s passed to the hybrid session. Each is registered only when switched on in
Settings → "Let suggestions use" (Calendar, Location, People to text); `now` is always on. Settings
toggles trigger the system permission prompts there, never mid-conversation.

| Tool | Arguments | Returns | Source |
|---|---|---|---|
| `now` | — | "Tuesday 24 November 2026, 3:40 pm" | system clock |
| `nextEvents` | `days` (1–7, default 2) | up to 5 events: title, start, location | EventKit (full-access read) |
| `whereAmI` | — | "Apollo Hospital, Greams Road, Chennai" (name/street/area/city) | Core Location one-shot + reverse geocoding (Apple's service) |
| `messageCarer` | `name`, `message` | "Draft ready for Meena." / "No carer called X." | app's "People to text" list |

- **Tool facts (user decision):** the first suggestion is always the plainest expansion of what was
  typed and never contains facts from tools. Suggestions 2 and 3 may use real facts from tools when the
  typed letters point there (`apt` → 1: "My appointment…", 2: "My appointment with Dr. Rao is at 3
  tomorrow."). Questions stay questions (`whn nxt apt` → "When is the next appointment?" first).
- **messageCarer trigger:** only on an explicit cue — `txt`, `text`, `tell` or `msg` followed by a name
  in "People to text" (e.g. `tell mna tired`). No draft is offered for sentences that merely sound
  carer-directed.
- **whereAmI and Apple (user decision a):** reverse geocoding sends coordinates to Apple's service even
  when cloud is off. Allowed; the Location toggle's Settings text says "Your location is turned into a
  place name by Apple."

- **People to text**: Settings section; "Add person" opens the system contact picker
  (`CNContactPickerViewController` — no Contacts permission), stores name + phone number locally only
  (never synced).
- **messageCarer** never sends. It records a draft `{name, phone, text}` in app state; the app shows a
  distinct tile "Text Meena: I'm tired, can you come home?". Tapping it opens the system Messages
  compose sheet prefilled; the user taps Send. A draft expires when the typed text changes.
- Tool descriptions are short (token budget). Gate: with all four tools on, the on-device eval must stay
  at ≥ v1 scores; if not, trim descriptions, then drop `whereAmI` first.
- Cloud fallback: when cloud suggestions are on and a request falls back to Gemini, Gemini may call the
  tools too, so what they return (calendar entries, place, carer names) can be sent with that request.
  The Settings privacy text says this next to the toggles. (Design call — see "Calls made".) Location also goes to Apple for the place name (user decision).
- Web parity: the web prompt gets the current date/time line (no tools there).

### Settings, privacy, onboarding

- Settings gains "Let suggestions use" (Calendar, Location) and "People to text".
- Privacy text (onboarding, Settings, README) updated: cloud suggestions may send what you type, the
  recent conversation, profile, quick phrases, photo text or the photo, and what switched-on tools read.

### Evaluation

- Re-run the existing 70-item eval on the structured path (both platforms' on-device + cloud); must meet
  v1 scores, else that platform uses the `structured_output=false` fallback. Baselines: iPhone v6
  87.5% / 73%; cloud 40/40, 19/20; Chrome Nano re-measured with prompt v6 on the plain path first
  (the 92% was prompt v2). Results logged in `eval/README.md`.
- Add ~10 tool items (iPhone): typed letters + fixed fake calendar/location/carers → pass when the right
  tool is used, real values appear only in suggestions 2–3, and no draft appears without a cue.
  Bar: 8/10, zero wrong drafts. Below the bar → trim tool descriptions, then cut `whereAmI`.
- Add 15 reply items (`"kind": "reply"`: partner line → acceptable replies) and score hit@3 by meaning.
- Spot-check Look with 5 photos (menu, medicine box, sign, room, whiteboard) per route; logged, not scored.

### Build and cut order

1. Structured output + streaming (foundation; ~1 day)
2. Instant replies (~1–2 days)
3. Look (~3 days)
4. iPhone tools (~2 days)
5. Eval, README/screenshots, demo script update; video (~1–2 days)

If time runs short, cut from the bottom of 4 (`whereAmI` first), never 1–2.

## Left to the builder

- Exact prompt wording and examples (subject to the eval gate).
- Debounce values, the 20-character OCR threshold, the 10-minute scene expiry, field caps.
- Visual details of the reply label, scene chip and message tile, within the existing design system.
- How partial-JSON extraction is implemented, as long as the vectors pin its behaviour.

## Calls made (not explicitly decided by the user)

- Plain-text fallback per platform behind `structured_output`; Chrome baseline re-measured with v6.
- `messageCarer` only on an explicit cue; tool eval bar 8/10 with zero wrong drafts.
- Tool results may go to the cloud on fallback when cloud is on, disclosed in Settings (instead of
  blocking tools whenever cloud is on).
- Photo read once into scene text rather than sent with each request.
- "People to text" stored on the device only, not synced.
- Web Look hidden when there's no on-device model and cloud is off.

## Changes made during the build (with evidence in eval/README.md)

- **Calendar and time are looked up by the app**, not offered as model tools: Apple's on-device model
  skipped the tool calls about half the time and invented times ("1700 hours"). The user first chose
  "tools + safety guard"; the guard could not catch times written in words, so the calendar moved to an
  app lookup into the prompt. **Location stays a model tool** with the guard (`dropUnsupportedFacts`).
- **Texts to carers are built by the app**: the cue and name are matched exactly (`carerCue`) and the
  model only expands the message; as a tool it passed raw abbreviations as the message.
- Tools are offered only when the typed words point to them (`ToolChoice`).
- The structured schema asks for exactly `candidate_count` sentences (Nano returned one with "1 to 3").
- Look on iPhone offers **Take a photo / Choose a photo**.
- Development builds used the bundled prompt until v2's Remote Config template shipped.
