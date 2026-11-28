# Evaluation log

Eval set: `shared/eval.json` — 50 items written by us (40 shortened-word, 10 word-initials).
Automatic score = exact match after normalisation (strict); meaning is reviewed by hand.

## 2026-11-22 — web, cloud path (gemini-3.5-flash-lite), Claude's built-in browser (no on-device model)

- 19 of 50 items completed; items 17–50 (except 19, 20, 24) failed with **429: free tier limit of
  15 requests/min per project per model**. App behaved correctly: literal option only, no crash.
- Strict score 15% (short); **manual meaning review: 19/19 completed items had the intended
  meaning in the top 3.** Avg latency ~1.0 s.
- Prompt issue: the "dry humour" style makes the model embellish and add facts
  (e.g. `nt yt` → "Not yet, gravity and I are still negotiating."). Tune so candidate 1 is the
  plainest expansion.
- Follow-up: eval now waits 4 s after each cloud call. The hosted demo needs more than the free
  15 req/min (Blaze billing or the hackathon quota account) or judges sharing the cloud path will hit 429s.

## 2026-11-22 — provider switched to Agent Platform (Vertex AI)

Linking Blaze moved the Gemini Developer API to prepaid credits (429 "prepayment credits are
depleted"). Switched the web app to `AgentPlatformBackend` (global, postpaid; budget alert ₹1,000/mo).

## 2026-11-22 — cloud model comparison (web, built-in browser, cloud only)

Meaning-reviewed by hand (intended meaning among the top 3). Strict = automatic exact match.

| Model | Prompt | Short (40) meaning | Initials (10) meaning | Strict short / initials | Avg latency |
|---|---|---|---|---|---|
| gemini-3.5-flash-lite | v1 | 38/40 | 2/10 | 30% / 0% | 1.26 s |
| gemini-3.5-flash-lite | **v2 (tuned)** | **39/40** | **6/10** | 63% / 50% | **1.21 s** |
| gemini-3.8-flash | v2 | 12/12 (stopped early) | — | — | **4.3–11.3 s** |

- **Chosen: `gemini-3.5-flash-lite`.** Cheapest, ~1.2 s, and matches the larger model on quality for
  this task. `gemini-3.8-flash` (default thinking) is 4–9× slower — too slow for live conversation.
- Prompt v2 explains both typing styles (examples not in the eval set), makes the first suggestion
  the plainest expansion, forbids added jokes/facts, and treats pain/breathing/doctor as urgent.
  v1's humour ("Breathing is overrated anyway") and invented facts are gone.
- Remaining misses: `cl dr` → "Close door." (genuinely ambiguous: door vs doctor, no context),
  initials `abmmb`, `cm`, `nbay`, `ctd`.

## 2026-11-22 — web ON-DEVICE (user's Chrome, Gemini Nano, cloud off), prompt v2

| | Meaning (manual) | Strict | Avg latency | Source |
|---|---|---|---|---|
| Short (40) | **37/40 (92%)** | 57% | 1.2 s (first call 7.7 s: model warm-up) | 100% on-device |
| Initials (10) | 3/10 | 20% | 1.0 s | 100% on-device |

- **Go/no-go (web): GO** — 92% ≥ 60% threshold. Initials recorded, not gating.
- Misses: `mv pilw` → "My pillow is comfy." · `cl mna` → "Could you please come, Meena?" ·
  `cl dr` → "Could you close the door?" (same ambiguity as cloud).
- Weak alternates appear below a correct first option (`cnt brth` → "Can't breathe." then
  "Can't birth."); the user always chooses, and the literal option is always present.
- Raw JSON for this run was pasted in the session, not saved; the table above is the record.

## 2026-11-22 — iOS ON-DEVICE (iPhone 16 Pro, Apple Foundation Models, cloud off), prompt v2

Run 1 (default guardrails): **31/50 refused** with "May contain unsafe content", including
harmless items ("Thanks for today"). Fix: `SystemLanguageModel(guardrails: .permissiveContentTransformations)`
— rewriting the user's own text is a content transformation.

Run 2 (permissive guardrails) — raw JSON in `results-ios-ondevice-2026-11-22.json`:

| | Meaning (manual) | Strict | Avg latency | Source |
|---|---|---|---|---|
| Short (40) | **30/40 (75%)** | 33% | 0.93 s | 100% on-device |
| Initials (10) | 2/10 | 10% | 0.89 s | 100% on-device |

- **Go/no-go (iOS): GO** — 75% ≥ 60%. Clearly weaker than Chrome's Gemini Nano (92%).
- Misses: `nd bthrm` ("And both are hurt."), `wrs thn ystrdy` ("Work hurts…"), `nt yt` (2nd),
  `whn nxt apt`, `dosa` (empty), `cl mna`, `gr8 cnt wt`, `lv u` ("I live up."), `ys wht a gm`, `cl dr`.
- Often returns 1–2 options instead of 3. Possible improvement: pass the fixed rules as session
  `instructions` and only the dynamic part as the prompt (Apple's recommended split).

## 2026-11-22 — prompt v3–v6: instructions split, examples, held-out set

Changes: fixed rules + 5 worked examples moved into **session instructions** (iOS `instructions:`,
web on-device `initialPrompts` system role, cloud `systemInstruction`); the prompt carries only
profile, phrases, conversation, partner line and typed text. Examples are not from the eval set.
Added **20 held-out items** (`"set": "holdout"`) that are never used for tuning. Low temperature
(on-device 0.3, cloud 0.4).

iOS on-device, meaning-reviewed (shortened-word style):

| Prompt | Main (40) | Held-out (15) | Combined | Notes |
|---|---|---|---|---|
| v2 (single prompt) | 75% | — | — | often 1–2 options |
| v3 instructions + examples | 82% | 80% | 82% | alternates added content, assistant-style replies |
| v4 + "small words only", same meaning | 77% | 67% | — | too literal ("I please open the window.") — reverted |
| v5 v3 + "writing their words, not replying" | 85% | 67% | 80% | nurse example pulled `cl mna` → nurse |
| **v6** v5 + neutral example + temperature 0.3 | **87.5%** | **73%** | **84%** | chosen; raw JSON `results-ios-ondevice-v6-2026-11-22.json` |

Initials on Apple's on-device model stay at ~1–2/10 — a model limit; not promised for v1.

Cloud (`gemini-3.5-flash-lite`, web) with **v6**: main short **40/40**, initials **7/10**,
held-out **19/20** (15/15 short, 4/5 initials); ~1.3 s typical. (v2: 39/40, 6/10.)

## 2026-11-22 — expressive voice: do TTS models speak exactly the chosen sentence?

Each clip generated via Vertex AI, then transcribed by Gemini and compared to the sentence
(6 sentences × 3 tones = 18 clips per row; a few misses are transcription noise on "Anu").

| Prompt format | flash-lite-tts exact | flash-tts exact | Failure |
|---|---|---|---|
| `Say warmly and kindly: …` (v1) | 0/18* | 0/18* | instruction spoken every time |
| `[Director's Note: …] …` | 9/18 | 14/18 | lite reads the note aloud (7×); flash changes words (4×) |
| `[warm] …` tag | 11/18 | 12/18 | tag spoken ("Urgent and clear. I need…") |
| **plain sentence** | 16/18 | **18/18** | lite once added "Man," |

\* first run, 6 clips each, all failed.

**Decision:** the cloud voice speaks the exact sentence only (`gemini-3.8-flash-tts`); tones are applied
on the phone as pitch/speed (`toneProsody`) to whichever voice plays. Speaking words the user didn't
choose is worse than a less emotional delivery.

## Pending

- Web on-device (Chrome, Gemini Nano) re-run with v6.

- iOS on-device (Task 4).

## 2026-11-22 — v2: structured output (JSON) vs plain, eval gate

v2 asks every model for `{"sentences": [...], "urgent": true|false}` (Firebase AI Logic structured
output: `@Generable` on iPhone, JSON Schema `responseConstraint` for Gemini Nano and
`responseJsonSchema` for the cloud), streamed. Gate: no drop below v1. First-sentence meaning reviewed
by hand; hit@3 can only be equal or higher.

| Route | Path | Main (40) | Held-out | Median latency |
|---|---|---|---|---|
| iPhone on-device | JSON, first try | ~78% top-1 | ~80% | 2.7 s |
| iPhone on-device | JSON, tuned (schema not repeated in prompt; urgent rule JSON-only) | **~85% top-1** | ~80% | 2.4 s |
| iPhone on-device | plain (same prompt) | ~78% top-1 | ~73% | 1.5 s |
| Cloud `gemini-3.5-flash-lite` (web, no on-device model) | JSON, v2 prompt | **40/40 hit@3** | **19/20** (15/15 short, 4/5 initials) | 1.07 s |
| iPhone on-device | JSON, tuned, re-run (with replies) | ~78% hit@3 (31/40) | 12/15 short | 2.3 s |
| Chrome Gemini Nano | plain vs JSON | pending (user's Chrome) | | |

What we learned:
- **A rule meant for tools hurt when no tools existed.** "Sentences 2 and 3 may use real details" made
  Apple's model pad sentences 2–3 with profile facts ("I am at home in Chennai."). It now goes in only
  when tools are registered.
- **Repeating the schema in the prompt doubled Apple-model latency** without helping: guided generation
  already constrains the output (`includeSchemaInPrompt: false`).
- **The "urgent" wording leaked into plain sentences** ("Urgent, I am dizzy.") until it moved into the
  JSON-only output rule.
- With cloud allowed, the iPhone still ran 100% on-device — hybrid prefers the local model when it's
  available, as intended.

Raw: `results-ios-ondevice-v2-structured-*.json`, `results-ios-ondevice-v2-plain-*.json`,
`results-ios-cloudallowed-v2-structured-*.json`.

### Instant replies (15 items: the other person's line, nothing typed)

Scored by meaning (is a fitting reply in the top 3?):

| Route | Replies | Latency |
|---|---|---|
| iPhone on-device | 14/15 — one miss answered as the other person ("No, I will not turn the light off.") | 2.9 s |
| Cloud (web) | 15/15 | 1.6 s |

The reply prompt asks for each choice when one is offered ("tea or coffee?" → tea / coffee / neither)
and yes / no / something else for yes-no questions; the first version gave "Yes, please." to
"tea or coffee?".

**Honest note on variance:** the iPhone main set scored ~78–85% across three runs of the same prompt
(v1's 87.5% was one run). Held-out stays ≥ v1 (80% vs 73%). The plain path was not better, so iPhone
ships the structured path. Earlier web cloud runs in this log fetched v1's prompt from Remote Config;
dev builds now use the bundled prompt until v2's template is deployed.

### Chrome Gemini Nano (user's Chrome, cloud off, v2 prompt) — 2026-11-22

| Path | Main (40) hit@3 | Held-out short | Replies | Latency |
|---|---|---|---|---|
| Plain | 38/40 (95%) | 15/15 | 15/15 | 1.7 s |
| JSON | ~36/40 (90%) | ~15/15 | ~15/15 | 1.6 s |

With `minItems: 1` Nano often returned a single sentence, so the JSON path offered fewer choices.
The schema now asks for exactly `candidate_count` sentences (iPhone `@Guide(.count(3))` too).
Misses on both paths: `cl dr` (close the door / "Clothes drawer"), `nd bthrm` ("And bathroom.").

## 2026-11-22 — iPhone personal context: tools, a fact guard, and what actually worked

10 tool items (`"style": "tool"`) with fixed stand-in data (an appointment with Dr. Rao on Thursday
26 November at 3:00 pm, City Hospital, carers Meena and Anu), run on the iPhone with
`--auto-eval --tools`. Bar: ≥ 8/10, zero wrong drafts.

| Version | Score | Wrong drafts | Latency | What went wrong |
|---|---|---|---|---|
| All tools always offered (time, calendar, place, messageCarer) | 8/10 | 0 | 4.3 s | tool results stuffed into every sentence; drafts were raw abbreviations ("txt Anu on my way") |
| Tools offered only when the words point to them; texts to carers built by the app | 8/10 | 0 | 2.4 s | time tool skipped, "The time is noon." invented |
| + time in the prompt; "never guess" rule | 7/10 | 0 | 2.2 s | calendar tool skipped about half the time; "My appointment is at 1700 hours" **invented** |
| + fact guard (drop sentences stating a time/place when its tool didn't run) | 7/10 | 0 | 2.1 s | calendar tool now rarely called; invented times in words slipped past ("eight thirty") |
| **Calendar looked up by the app into the prompt; place stays a tool with the guard** | **9/10, 9/10** | **0** | 2.2 s | `whr am i`: location tool not called → guard leaves "Where am I?" (no invented place) |

What we learned: Apple's on-device model, given tools through the hybrid session, often answers
instead of calling them, and then invents facts. For someone whose words these are, a wrong
appointment time said in their voice is worse than no detail. So facts the app can fetch cheaply and
deterministically (the clock, the calendar) go into the prompt; location — slow and permission-gated —
stays a real tool, and a guard (`dropUnsupportedFacts`, unit-tested) removes any "I'm at …" sentence when
the tool didn't run. Texts to carers never needed the model to decide: the cue and name are matched
exactly, the model only expands the message.

Raw: `results-ios-tools-2026-11-22.json`.

## 2026-11-28 — Image model for tiles: `gemini-3.1-flash-lite-image`

Same tile style prompt, same words (soup, bus, nurse, jacket), web dev page:

| Model | Time per picture | 429s | Style vs built-in tiles |
|---|---|---|---|
| `gemini-3.1-flash-lite-image` | 3.9–5.5 s | after 2 pictures | close: flat, thick outlines, white background |
| `gemini-3.1-flash-image` | 8.2–9.0 s | after 2 pictures | good, a little busier |

Switched `image_model` to Lite via Remote Config (no app release). It doesn't remove the rate limit (both
models hit `429 Resource exhausted` after two quick pictures — a shared-capacity limit), so drawing stays
one at a time with two retries 15 s apart, and a word card shows until the picture arrives.

## 2026-11-28 — Help me understand (key words and a plain sentence)

12 `"style": "understand"` items: a partner line and the must-have key words (`"physio, Thursday, 3|three"`,
`a|b` = either). Scored by `understandHit` (tested): every must-have among the key words. iPhone 16 Pro,
iOS 27.2.1, `--auto-eval --understand` (and `--best`).

| Version | On this iPhone | Best quality | What went wrong |
|---|---|---|---|
| First prompt ("capital letters only for names…") | 8/12 | — | ALL CAPS everywhere; "YOU" as a key word; **invented names** ("EMMA", "AB") |
| Stricter prompt with example words | 5/12 | 8/12 | example time "3 pm" copied into lines with no time |
| **+ `groundedKeyWords`** (a key word must have been said; times must match a said number; casing from the speech), no examples in the prompt, single words | **9/12** (two runs) | **11/12** (two runs) | on-device: "appointment" for "physio"; lost "soup/sandwich"; one tablets line blocked by Apple's guardrail ("May contain sensitive content") |

**Chrome, Gemini Nano (web eval, all 107 items, 100% on-device):** understand **10/12**, 1.3 s (misses:
"appointment" for "physio"; "doctor" left out of the tablets line); short 70%, held-out **75%** (was 65%),
personal 0 → 9, replies 20% exact, first letters 10%. Raw: `results-web-nano-2026-11-28.json`.

Latency: ~1.2 s on-device, ~1.7 s cloud first. Pictures: built-in/own tiles matched by name; missing ones
drawn by Gemini on demand (names, days, times never drawn). Raw: `results-ios-understand-2026-11-28.json`.

## 2026-11-28 — iOS 27: calendar and place re-checked; the app adds the real fact

Re-ran `--auto-eval --tools` on iOS 27.2.1. The unchanged build scored **7/10**: the new system model
either put the event in the first sentence (`apt`) or left it out (`whn s my apt` → only "When is my
appointment?"), and never called the location tool. Changes, measured after each:

| Version | On this iPhone | Best quality | Wrong drafts |
|---|---|---|---|
| Unchanged (calendar in prompt, place as a tool) | 7/10 | 9/10 (`whr am i`: Gemini didn't call the tool either) | 0 |
| Place looked up by the app into the prompt (Best quality keeps the tool); if no sentence mentions the event's day or the place, the app adds the real one as the 2nd tile (`addFact`, unit-tested) | **8/10** | **10/10** | **0** |

The two left are strict-format misses, not wrong facts: on this iPhone `apt` and `whr am i` state the
real event/place in the *first* tile. Every calendar and place question now gets the correct detail.
Also fixed: events weren't sorted (EventKit doesn't sort, so "next" could be a later event), all-day
events showed midnight, an earlier location request's timeout could cut off a newer one, and Settings
now says when iOS has Calendar or Location turned off, with a button to iOS Settings.

Raw: `results-ios-tools-2026-11-28.json`.

## 2026-11-24 — v3: iOS 27 changed the on-device model; tuning, learned examples, Best quality

Strict score (exact expected sentence in the top 3). iPhone 16 Pro. `--local-config` = bundled prompts.

**The drop.** The unchanged v2 release build (rebuilt from `main`), iOS 27.0.1: short 28%, held-out 30%,
replies 0/15 — it scored ~80% / 80% / 14/15 on 22 Nov. Real misreadings, not style: `nd bthrm` →
"And both of them", `mv pilw` → "I am moving slowly". iOS 27.2.1 didn't fix it (35% / 35%). Cloud
(`gemini-3.5-flash-lite`) also shifted toward longer, uncontracted sentences: short 68%, replies ~20%.

**Tuning, measured on the phone after each change (short / held-out / replies, %):**

| Change | iPhone on-device | Notes |
|---|---|---|
| v3 prompts, before tuning | 35 / 35 / 7 | |
| write each word out first (`words` field before `sentences`) | 38 / 50 / 0 | 6 s latency, odd output — dropped |
| plain text instead of structured | 28 / 35 / 7 | dropped |
| + 6 worked examples (none from the eval set) | 45 / 45 / 7 | kept |
| + short-forms list, names-as-consonants rule | 50 / 45 / 13 | kept |
| + clearer reply prompt ("the other person just said to them") | 48 / 45 / 0 | replies right in meaning; kept |
| **a1** examples written in the structured-output shape | 57 / 45 / 7 | ~1.5 s (was ~2 s); kept |
| a2 shorter rules | 48 / 50 / 0 | no clear gain; reverted |
| **b** + 2 closest examples from a 44-example bank | 55 / **60** / 7, repeat 48 / **60** / 13 | kept |

By meaning, the final short set is ~37/40. Initials stay weak on-device (10–20%). Cloud with the final
prompts: short 85%, initials 60%, held-out 80%.

**Sounds like you** (10 personal items, each with the user's own past pairs): iPhone on-device 0/10 → 8/10;
cloud 0–1/10 → 9/10. **Best quality** (`--best`, Gemini first): iPhone short 80%, initials 60%, held-out 80%, ~1 s.

**Caveats.** Run-to-run noise on the 40-item short set is about ±4 items. The example bank never contains
an eval item's typing or expected sentence (checked by script). Chrome Gemini Nano not re-measured with v3
prompts in our own test browser (no Nano there); see the run below from a Chrome with Nano.

**Chrome Gemini Nano, v3 prompts (24 Nov, user's Chrome, cloud off, 100% on-device):** short 70%,
initials 20%, held-out 65%, replies 5/15 strict (mostly right in meaning: "Not really.", "Not yet,",
"A bit, yes."), personal **0/10 → 9/10**, ~2.9 s average (the first request ~8.8 s while the model loads).
Misses worth noting: `cl dr` → "Please close the door." (genuinely ambiguous: door vs doctor),
`stp` → "Please stop." (strict miss), and `anu cl` kept "Call Anu." even with the learned
"Ask Anu to call me." shown — the one personal item Nano didn't take.
