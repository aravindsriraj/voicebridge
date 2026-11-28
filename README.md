# Voicebridge

**A faster, private voice for people who can't speak.** Type a few letters — `ok bt tird` — and
Voicebridge offers the full sentence you mean — *"It was okay, but I'm tired."* Tap it and it's spoken.
Can't spell? Tap pictures instead — **me · drink · tea** becomes *"I want tea."* Hard to follow fast
speech? **Help me understand** shows what the other person said as key words with pictures and one plain
sentence.

Built for [#BuildHybridAI](https://firebasehybridaihackathon.devpost.com/) with **Firebase AI Logic
hybrid inference**: an iPhone app (Apple Foundation Models on-device) and a web app (Chrome's Gemini
Nano on-device), both falling back to Gemini in the cloud only when the user allows it.

**Try it now:** https://voicebridge-hybrid.web.app · **iPhone:** build from this repo (see [Run it](#run-it))

**In one minute:** type a few letters (or tap a few pictures) → pick one of three full sentences → it's
spoken. Voicebridge also turns what the other person says into key words with pictures and one plain
sentence (Gemini draws a picture for any word that lacks one), answers them before you type, reads a photo of a
menu, learns how *you* shorten words, draws picture tiles of your own people and things, and (on iPhone)
knows your appointments and can text a carer. It runs on the device first; the cloud only if you allow it.

**Contents:** [Screenshots](#screenshots) · [Features and how to try them](#features--and-how-to-try-each-one) ·
[On-device or cloud?](#on-device-or-cloud-when-each-model-is-used) · [Firebase AI Logic](#where-firebase-ai-logic-is-used) ·
[Results](#results-our-evaluation) · [What we learned](#what-we-learned-the-honest-bits) · [Run it](#run-it)

## Screenshots

**iPhone** (Apple's on-device model; badge "On this iPhone")

<table>
  <tr>
    <td align="center"><img src="docs/screenshots/ios-suggestions.png" width="220" alt="Typing 'pls opn wndw' suggests 'Please open the window.' and two variations, plus 'Say as typed'"><br><sub>A few letters → full sentences, on-device</sub></td>
    <td align="center"><img src="docs/screenshots/ios-look.png" width="220" alt="A menu photo read on the iPhone; typing 'msla dsa pls' suggests 'I need the Masala dosa, please.'"><br><sub>Look: a menu photo, read on the iPhone</sub></td>
    <td align="center"><img src="docs/screenshots/ios-speaking.png" width="220" alt="The chosen sentence spoken in a marigold panel, with letters saved"><br><sub>Tap to speak; letters saved</sub></td>
  </tr>
  <tr>
    <td align="center"><img src="docs/screenshots/ios-onboarding.png" width="220" alt="First launch: typing 'ok bt tird' becomes 'It was okay, but I'm tired.'"><br><sub>First launch: the idea in one picture</sub></td>
    <td align="center"><img src="docs/screenshots/ios-home.png" width="220" alt="Home screen with quick phrases, tone bar, camera and Listen buttons"><br><sub>Quick phrases, tones, Look, Listen</sub></td>
    <td align="center"><img src="docs/screenshots/ios-settings.png" width="220" alt="Settings: about you and quick phrases"><br><sub>Profile and phrases, on this iPhone</sub></td>
  </tr>
  <tr>
    <td align="center"><img src="docs/screenshots/ios-pictures.png" width="220" alt="Pictures mode: tapping 'me' and 'drink' suggests 'I need a drink.', 'I want a drink.' and 'Can I have a drink?'"><br><sub>Pictures: tap me · drink → sentences, on-device</sub></td>
  </tr>
</table>

**Web** — https://voicebridge-hybrid.web.app (Chrome's Gemini Nano on-device, or cloud with consent)

<table>
  <tr>
    <td align="center"><img src="docs/screenshots/web-replies.jpg" width="420" alt="The other person asked 'Do you want tea or coffee?'; three replies appear before anything is typed"><br><sub>Instant replies: answers before typing a letter</sub></td>
    <td align="center"><img src="docs/screenshots/web-look.jpg" width="420" alt="A menu photo; typing 'msla dsa pls' suggests 'Masala dosa please.'"><br><sub>Look: the photo shapes the suggestions</sub></td>
  </tr>
  <tr>
    <td align="center"><img src="docs/screenshots/web-suggestions.jpg" width="420" alt="The other person said 'How was the appointment?'; typing 'ok bt tird' suggests 'It was okay, but I'm tired.'"><br><sub>The conversation guides the suggestions</sub></td>
    <td align="center"><img src="docs/screenshots/web-speaking.jpg" width="420" alt="Read-along: the word being spoken is highlighted in marigold"><br><sub>Read-along: each word lights up as it's spoken</sub></td>
  </tr>
  <tr>
    <td align="center"><img src="docs/screenshots/web-pictures.jpg" width="420" alt="Pictures mode: tapping me, drink, tea, hot suggests 'I want a hot drink of tea.'"><br><sub>Pictures: me · drink · tea · hot → a sentence</sub></td>
  </tr>
</table>

## The problem

People with ALS/MND, cerebral palsy, a removed voice box, or speech loss after a stroke often still
spell perfectly — but typing every letter with one finger, a switch, or eye-gaze runs at a fraction of
speaking speed. Conversations move on without them. Google Research's *SpeakFaster* showed that AI
expansion of abbreviations speeds up eye-gaze typing; Voicebridge brings that to a free, private,
everyday app.

Many others can't spell at all — aphasia after a stroke, some autistic people, low literacy. Letter-based
apps leave them out. Picture boards help, but stock symbols rarely show *their* dog, *their* mug or
*their* daughter, and a row of symbols isn't a sentence. Voicebridge's **Pictures** mode turns tapped
pictures into full sentences, and draws personal pictures in the same style.

And talking is two-way. Most people with aphasia also find fast speech hard to *understand*. Speech
therapists use "Supported Conversation": the partner writes down key words and points to pictures while
talking. AAC apps help people speak; **Help me understand** does the partner's half — automatically.

## Features — and how to try each one

Every example below works on the web app; ✅ marks where each feature exists. Where it says *cloud*,
choose **Settings → Where your sentences are made → Balanced** (or accept the cloud at first launch)
if your browser has no on-device model.

| Feature | iPhone | Web | Try this |
|---|:-:|:-:|---|
| [Sentences from a few letters](#1-sentences-from-a-few-letters) | ✅ | ✅ | type `pls opn wndw` |
| [Say as typed](#2-say-as-typed) | ✅ | ✅ | type `xyz`, tap the grey tile |
| [Conversation context](#3-the-conversation-guides-suggestions) | ✅ | ✅ | *What did they say?* `How was the appointment?`, then type `ok bt tird` |
| [Instant replies](#4-instant-replies--answers-before-typing) | ✅ | ✅ | *What did they say?* `Do you want tea or coffee?` — type nothing |
| [Urgent detection](#5-urgent-detection) | ✅ | ✅ | type `cant brth chst pn` |
| [Tones](#6-tones) | ✅ | ✅ | tap **Warm**, then a sentence |
| [Look (photo context)](#7-look--a-photo-shapes-the-suggestions) | ✅ | ✅ | camera button → a menu photo → type `msla dsa pls` |
| [Hearing the other person](#8-listen--hearing-the-other-person) | ✅ | ✅* | tap **Listen** and let someone talk |
| [Your calendar](#9-your-calendar-iphone) | ✅ | — | Settings → Calendar on, then type `apt` |
| [Where you are](#10-where-you-are-iphone) | ✅ | — | Settings → Where I am on, then type `whr am i` |
| [Text a carer](#11-text-a-carer-iphone) | ✅ | — | add a person in Settings, then type `tell mna tired` |
| [Your profile and names](#12-your-profile-and-quick-phrases) | ✅ | ✅ | Settings → About you: `Meena (wife)`, then type `cl mna` |
| [Quick phrases, learned phrases](#12-your-profile-and-quick-phrases) | ✅ | ✅ | tap a phrase on the home screen |
| [Expressive cloud voice](#13-voices) | ✅ | ✅ | Settings → Expressive cloud voice |
| [Apple Personal Voice](#13-voices) | ✅ | — | iOS Settings → Accessibility → Personal Voice |
| [Read-along](#13-voices) | ✅ | ✅ | watch the spoken sentence light up word by word |
| [Sync between iPhone and web](#14-sync-between-iphone-and-web) | ✅ | ✅ | the person icon → create an account on both |
| [Keyboard only](#15-keyboard-friendly) | — | ✅ | type, press **↑**, **Enter** to speak |
| [Picture tiles](#16-picture-tiles--talk-without-spelling) | ✅ | ✅ | **Pictures** → tap **me**, **drink**, **tea** |
| [Your own picture tiles](#17-your-own-picture-tiles) | ✅ | ✅ | Pictures → **My tiles → +** → `Bruno` + a photo → **Make picture** *(cloud)* |
| [Sounds like you](#18-sounds-like-you--it-learns-how-you-shorten-words) | ✅ | ✅ | type `bd`, pick "Bruno, down!" once; next time `bd` offers it first |
| [Best quality](#19-best-quality--cloud-first-when-you-choose-it) | ✅ | ✅ | Settings → Where your sentences are made → **Best quality** |
| [Help me understand](#20-help-me-understand--key-words-and-pictures-for-what-they-said) | ✅ | ✅ | *What did they say?* → "Your appointment with the physio moved to Thursday at three" |

\* web listening only where the browser can recognise speech on the device; otherwise there is no Listen button.

### 1. Sentences from a few letters
Drop the vowels, or type the first letter of each word. Three sentences appear, plainest first; tap one
and it's spoken. They stream in as the model writes them.

| You type | You get (top suggestion) |
|---|---|
| `pls opn wndw` | Please open the window. |
| `ok bt tird` | It was okay, but I'm tired. |
| `wht r sd efcts` | What are the side effects? |
| `cn u xplain agn` | Can you explain that again? |
| `gr8 cnt wt` | Great, I can't wait. |
| `iwsw` (first letters) | I want some water. *(cloud; small on-device models struggle with this style)* |

The badge at the top says where it ran: **On this iPhone** / **In this browser** (on-device) or **Cloud** — see [On-device or cloud?](#on-device-or-cloud-when-each-model-is-used).

### 2. Say as typed
What you typed is always offered last, exactly as typed — nothing is spoken that you didn't choose.

### 3. The conversation guides suggestions
Type what the other person said into **What did they say?** (web) or let **Listen** hear it. Their words
pick the meaning: after *"Did the nurse come?"*, `nt tdy` becomes *"Not today."*; after *"How was the
appointment?"*, `ok bt tird` becomes *"It was okay, but I'm tired."*

### 4. Instant replies — answers before typing
When the other person says something and you haven't typed, three replies appear at once under
*Reply to: "…"*. One tap answers.

| They say | Replies |
|---|---|
| Do you want tea or coffee? | Tea, please. · Coffee, please. · Neither, thank you. |
| Shall I call the nurse? | Yes, please call the nurse. · No, I do not need the nurse. · Not right now. |
| Is the music too loud? | Yes, it is too loud. · No, it is fine. · Could you turn it down? |

Start typing and they switch to normal suggestions; clear the field and they come back.

### 5. Urgent detection
Pain, breathing, falls and emergencies are flagged by the model and the **Urgent** tone is switched on
for you. Try `cant brth chst pn` → *"I can't breathe and I have chest pain."* with Urgent selected.

### 6. Tones
**Plain, Warm, Urgent, Playful** change how the next sentence sounds (speed and pitch on the device).
The tone never changes the words.

### 7. Look — a photo shapes the suggestions
Tap the **camera** button and take (or choose) a photo of a menu, a medicine box, a sign. It's read once
into a short description shown in a chip, and for the next 10 minutes your suggestions use it:

| Photo | You type | You get |
|---|---|---|
| A café menu with *Masala dosa* | `msla dsa pls` | Masala dosa, please. |

- **iPhone:** Apple's Vision reads the text **on the iPhone** ("Read on this iPhone"). Only if the photo
  has almost no text and cloud is on does it go to Gemini to describe the scene ("Looked with cloud").
- **Web:** Gemini Nano reads the photo **in the browser**; the cloud only if you allowed it.
- Photos are never saved or synced. Tap × to remove one.

### 8. Listen — hearing the other person
Tap **Listen**: speech is turned into text **on the device only** and fills *They said*; replies appear
instantly. Listening pauses while Voicebridge speaks, so it never hears itself.

### 9. Your calendar (iPhone)
Settings → **Let suggestions use → Calendar**. Then:
- `whn s my apt` → *"When is my appointment?"* · *"Appointment with Dr. Rao, Thursday 26 November, 3:00 pm, City Hospital."*

The first suggestion never adds anything you didn't type; real details appear in the 2nd and 3rd.

### 10. Where you are (iPhone)
Settings → **Where I am**. Then `whr am i` → *"I'm at City Hospital, Main Road, Chennai."* On this iPhone
the app looks the place up and puts it in the prompt; with **Best quality** it's a **tool Gemini calls**
(function calling). Any sentence stating a place that didn't come from there is dropped, and if the
answer leaves the real place (or your next event) out, Voicebridge adds it as its own tile.

### 11. Text a carer (iPhone)
Settings → **People to text → Add a person** (the system contact picker; Voicebridge only gets that
person's name and number). Then type `tell`, `txt` or `msg`, a few letters of the name, and the message:
- `tell mna tired` → a tile **Text Meena: "I am tired."**
- `msg mna cm hm` → **Text Meena: "I am coming home."**

Tap it and Messages opens with the text filled in — **you** tap Send.

### 12. Your profile and quick phrases
Settings → **About you**: names, places and how you talk. `cl mna` becomes *"Call Meena."* when Meena is
in your profile. **Quick phrases** are one tap away on the home screen; sentences you say often are
learned and added (forget them anytime in Settings).

### 13. Voices
- On-device voice by default, with **read-along** highlighting each word as it's spoken.
- **Apple Personal Voice** (iPhone): if you recorded one (iOS Settings → Accessibility → Personal Voice), Voicebridge asks once and then speaks in **your own voice**, on the iPhone. For someone losing their speech to ALS, it is still them talking.
- **Expressive cloud voice** (optional): with a Warm, Urgent or Playful tone, Gemini TTS speaks the exact sentence you chose — nothing else is sent. Plain sentences always use the device voice.

### 14. Sync between iPhone and web
The person icon → create an account (email and password) on both. Your profile and quick phrases stay
the same everywhere. Conversations, photos, learned phrases and people to text are never synced.

### 15. Keyboard friendly
Web: type, press **↑** to jump to the suggestions, arrows to move, **Enter** or **Space** to speak.
iPhone: large tiles with VoiceOver labels on every control.

### 16. Picture tiles — talk without spelling
Tap **Pictures** at the top. Tap pictures in order — they line up in a strip — and three sentences
appear, plainest first, made by the same on-device model as typing:

| You tap | You get (top suggestion) |
|---|---|
| me · drink · tea · hot | I want a hot drink of tea. |
| me · drink | I need a drink. |
| me · drink · tea | I want tea. |
| pain · doctor | I am in pain, please call a doctor. *(Urgent switches on by itself)* |
| yes | Yes. *(one answer tile can be said as is)* |

30 built-in pictures in six groups (People, Needs, Feelings, Things, Places, Answers). We drew them
with Gemini image generation through Firebase AI Logic ([`make-tiles.html`](web/make-tiles.html)), so
they ship with the app and work offline. The sentences stay pinned at the top while the grid scrolls,
and the grid never moves under your finger while sentences arrive.

### 17. Your own picture tiles
**My tiles → +**: give it a name (`Bruno`), and optionally take or choose a photo.
- **Cloud on:** tap **Make picture** — Gemini draws your dog, your mug or your daughter in the same style as the built-in tiles. Try again, or **Use my photo instead**.
- **Cloud off:** your photo (cropped square) becomes the tile, or a plain tile with the name. Nothing is sent.

The picture is then kept **on the device** and works offline: turn on Airplane mode and **Bruno · outside**
still becomes *"Bruno is outside."* The names of your tiles are also given to the model when you type.
Long-press to rename or delete (iPhone); the × deletes (web).

### 18. Sounds like you — it learns how you shorten words
Everyone abbreviates differently. When you pick a sentence, Voicebridge remembers what you typed and
what you meant — on the device, never synced. Next time, the closest of your own examples go with the
request, so `bd` offers *"Bruno, down!"* and `mt` offers *"Meena, can you bring my tablets?"*. Measured:
**0/10 → 8/10 on the iPhone's on-device model, 0/10 → 9/10 in the cloud** (see [Results](#results-our-evaluation)).
Settings → **Forget what it learned** clears it.

### 19. Best quality — cloud first, when you choose it
Off by default. Turn it on and Gemini in the cloud answers first, with the on-device model as the backup
(offline, or if the cloud fails). On iOS 27.2 it lifts the iPhone from ~55% to 80% on our typing set.
What you type goes to Google every time while it's on — the settings say so plainly.

### 20. Help me understand — key words and pictures for what they said
On by default (Settings → **Help me understand**). When the other person speaks (Listen, or type it into
*What did they say?*), a card shows the **2–4 key words** — each with its picture — and the line as **one
plain sentence**: *"Your appointment with the physio moved to Thursday at three, Meena will drive you"* →
**physio · Thursday · 3 pm · Meena** · *"Your physio moved to Thursday at 3. Meena will drive you."*

- **Pictures:** built-in and your own tiles are matched by name, then **46 pre-drawn common words** people
  say to an AAC user (meals, places, transport, clothes, physio, nurse, …) and other names for tiles
  ("tablets" → medicine) — all shipped with the app, so they work offline and never wait on the cloud. A
  word with no picture shows as a large word card at once; with Balanced or Best quality, **Gemini draws it in the same style** in the background
  and it's kept on the device — instant and offline next time. Names, days and times are never drawn (a
  made-up face for "Meena" would mislead).
- **Never invented:** a key word must appear in what was said (times may be rewritten, "three" → "3 pm").
  Apple's model sometimes added a name nobody said ("Emma"); the app drops it (`groundedKeyWords`, tested).
- Private: on the device only. Balanced / Best quality: same routing as suggestions.

## On-device or cloud? When each model is used

**The rule:** the device first; the cloud only when you choose it. One choice in Settings controls it,
**Where your sentences are made** (**Private** by default; the cloud is offered plainly at first launch):

- **Private** — only on the device. Nothing you type leaves it.
- **Balanced** — on the device first; Gemini in the cloud only when the device can't (no on-device model). Also lets you draw your own picture tiles.
- **Best quality** — Gemini in the cloud first, the device as backup.

Separately, under **Voice**: **Expressive cloud voice** — for speaking with a tone; only the chosen sentence is sent.

The badge at the top always shows where the last suggestion ran: **On this iPhone** / **In this browser**
(on-device) or **Cloud**.

### iPhone

| Feature | On-device (Apple) | Cloud (Google Gemini) — only when… |
|---|---|---|
| Suggestions, instant replies, picture-tile sentences | Apple Foundation Models, through Firebase AI Logic | …you chose **Balanced** **and** Apple's on-device model isn't available (iPhone without Apple Intelligence, Apple Intelligence turned off, or the model still downloading) — or you chose **Best quality**, then the cloud goes first. Model: `gemini-3.5-flash-lite` |
| Learned abbreviations ("sounds like you") | Stored and chosen on the iPhone | — (sent along only with a cloud request) |
| Built-in picture tiles | Shipped with the app; no model at runtime | — |
| Your own picture tiles | Your photo, cropped on the iPhone (cloud off) | …you tap **Make picture** with **Balanced** or **Best quality**: the name and the photo go to Gemini once. Model: `gemini-3.1-flash-lite-image`; the picture is then kept on the iPhone |
| Look (photo) | Apple Vision reads the text in the photo | …you chose **Balanced** **and** the photo has almost no text (e.g. a room): the photo goes to Gemini for a short description |
| Calendar | Read from your calendar by the app, on the iPhone | — (it's sent along only if that suggestion falls back to the cloud) |
| Where you are | Location on the iPhone; Apple turns it into a place name | — (sent along only on a cloud fallback) |
| Text a carer | The message is expanded like any suggestion (same rule as above); Messages sends it when *you* tap Send | — |
| Hearing the other person (Listen) | Apple speech recognition, on-device only | never |
| Help me understand (key words, plain sentence) | Apple Foundation Models; pictures from built-in tiles, your tiles and 46 pre-drawn words | Key words and sentence: same rule as suggestions. A missing picture: …**Balanced** or **Best quality**, the word goes to `gemini-3.1-flash-lite-image` once; kept on the iPhone |
| Speaking | iPhone voice, or your **Personal Voice** | …you picked **Warm / Urgent / Playful**, the cloud voice switch is on, you're online, and you have no Personal Voice. Model: `gemini-3.8-flash-tts`, sent only the one sentence |
| Sync | — | …you sign in (Firestore; profile and quick phrases only) |

### Web

| Feature | On-device (Chrome's Gemini Nano) | Cloud (Google Gemini) — only when… |
|---|---|---|
| Suggestions, instant replies, picture-tile sentences | Gemini Nano in Chrome (desktop, version 139+), through Firebase AI Logic | …you chose **Balanced** **and** Nano isn't available in this browser (other browsers, phones, Nano not downloaded) — or you chose **Best quality**, then the cloud goes first. With the switch off and no Nano, you can still speak what you type |
| Learned abbreviations ("sounds like you") | Stored and chosen in this browser | — (sent along only with a cloud request) |
| Your own picture tiles | Your photo, cropped in the browser (cloud off); kept in IndexedDB | …you tap **Make picture** with **Balanced** or **Best quality**: the name and the photo go to Gemini once (`gemini-3.1-flash-lite-image`) |
| Look (photo) | Gemini Nano reads the photo (needs Chrome's multimodal input) | …you chose **Balanced** **and** Nano can't take images here. With neither, the camera button is hidden |
| Hearing the other person (Listen) | The browser's speech recognition with on-device processing | never — browsers that can't do it on-device get no Listen button |
| Help me understand (key words, plain sentence) | Gemini Nano; pictures from built-in tiles, your tiles and 46 pre-drawn words | Same rule as suggestions; a missing picture: …**Balanced** or **Best quality**, the word goes to Gemini once; kept in IndexedDB |
| Speaking | The browser's built-in voice | …you picked **Warm / Urgent / Playful**, the cloud voice switch is on and you're online. Sent only the one sentence |
| Sync | — | …you sign in |

When a request does go to the cloud, it carries what that feature needs: what you typed, the recent
conversation, your profile and quick phrases, and the photo text (or photo) — nothing else.

### Why on-device first

| Need | Why it must run on the device |
|---|---|
| **Speed** | A suggestion must land in about a second, mid-conversation |
| **Privacy** | These are conversations with doctors, partners and carers |
| **Cost** | AAC is used all day; per-keystroke cloud calls would make a free app impossible |
| **Offline** | Hospitals and homes without signal |

## Where Firebase AI Logic is used

| Capability | iPhone | Web |
|---|---|---|
| **Hybrid inference — on-device first** | [`Suggester.swift`](ios/Voicebridge/Suggester.swift): `HybridModel(primary: SystemLanguageModel(guardrails: .permissiveContentTransformations), secondary: geminiModel)`; on-device only when cloud is off | [`ai.ts`](web/src/ai.ts): `getGenerativeModel` with `InferenceMode.PREFER_ON_DEVICE` / `ONLY_ON_DEVICE`; `inferenceSource` drives the badge |
| **Hybrid inference — cloud first** (Best quality) | `HybridModel(primary: geminiModel, secondary: SystemLanguageModel)` | `InferenceMode.PREFER_IN_CLOUD` |
| **Image generation** | [`TileArt.swift`](ios/Voicebridge/TileArt.swift): `responseModalities: [.image]`, photo → tile with `InlineDataPart`; key-word pictures drawn on demand | [`tile-art.ts`](web/src/tile-art.ts): the same, and the dev page that drew the 30 built-in tiles |
| **Structured output** | `@Generable struct Suggestions { sentences; urgent }` via `streamResponse(generating:)`; `@Generable struct Understanding { simple; words }` for Help me understand | one JSON Schema for Nano (`responseConstraint`) and the cloud (`responseJsonSchema`); a second one `{simple, words}` |
| **Streaming** | partially generated snapshots fill the tiles | `generateContentStream`; finished sentences extracted from partial JSON ([`core.ts`](web/src/core.ts) `partialSentences`) |
| **Image input** | cloud scene description when Vision finds little text ([`Look.swift`](ios/Voicebridge/Look.swift)) | photo to Gemini Nano on-device, cloud fallback ([`look.ts`](web/src/look.ts)) |
| **Function calling** | `whereAmI` as a `FoundationModels.Tool` through the hybrid session, used with Best quality ([`Tools.swift`](ios/Voicebridge/Tools.swift)) | — (Nano has no tools) |
| **System instructions** | session `instructions` | `systemInstruction` (cloud) + `initialPrompts` system role (Nano) |
| **TTS** | [`Speaker.swift`](ios/Voicebridge/Speaker.swift): Gemini TTS | [`voice.ts`](web/src/voice.ts): Gemini TTS |

- **Provider** — Agent Platform Gemini API (Vertex AI), `global` location.
- **App Check** — required; debug provider in development (tokens are never committed), Fraud Defense (reCAPTCHA Enterprise) on the hosted web app.
- **Remote Config** — the prompts (`instructions`, `prompt_template`, `reply_template`, `tiles_template`), model names (`cloud_model`, `tts_model`, `image_model`), `structured_output` and tuning live in [`shared/defaults.json`](shared/defaults.json), generated into the Remote Config template by [`scripts/rc-template.mjs`](scripts/rc-template.mjs). When iOS 27 changed Apple's model, most of the fix was prompt changes that Remote Config delivers without an app release.
- **Authentication + Cloud Firestore** — optional sync (`users/{uid}`, last edit wins, unsynced edits never overwritten). Owner-only, schema-validated [security rules](firestore.rules).
- **Hosting** — the web app: https://voicebridge-hybrid.web.app

## Results (our evaluation)

[`shared/eval.json`](shared/eval.json): 50 tuning items (40 shortened-word, 10 first-letter), **20 held-out
items never used for tuning**, 15 reply items, 10 personal ("sounds like you") items and 10 iPhone tool
items, plus 12 Help me understand items (scored by whether the must-have words are among the key
words). The automatic score is strict — the exact expected sentence (after normalising punctuation) must be
in the top 3; we also review meaning by hand. Full log: [`eval/README.md`](eval/README.md). The eval set is
written by us, not by AAC users.

**Now (24 Nov, iPhone 16 Pro on iOS 27.2.1):**

| Model | Short (40), strict | Held-out (20), strict | Personal (10): without → with learned | Latency |
|---|---|---|---|---|
| iPhone, Apple on-device model | 48–57% (~37/40 by meaning) | **60%** | **0 → 8** | ~1.6 s |
| iPhone, **Best quality** (Gemini first) | 80% | 80% | — | ~1 s |
| Chrome, **Gemini Nano** on-device (100% in the browser) | 70% | **75%** (28 Nov) | **0 → 9** | ~2.7 s |
| Cloud, `gemini-3.5-flash-lite` (web) | 85% | 80% | 1 → 9 | ~1.1 s |

**Help me understand (28 Nov):** Chrome Gemini Nano **10/12**, ~1.3 s; iPhone on-device **9/12**, ~1.2 s;
Best quality **11/12**, ~1.7 s; no invented names or times in any of them. On-device misses: one key word choice ("appointment" for "physio"), a
lost choice ("soup or sandwich"), and one line about tablets that Apple's guardrail blocks — with Balanced,
Gemini answers that one.

Replies: right in meaning most of the time on-device, but rarely the exact expected words; first-letter
typing (`iwsw`) stays weak on-device (10–20% on both iPhone and Nano) and good in the cloud (60%). Picture-tile sentences and
learned examples use the same pipeline.

**Before iOS 27 (22 Nov, v2):** iPhone on-device ~78–85% / held-out 80% / replies 14/15; Chrome
Gemini Nano ~90% by meaning; cloud 40/40. iPhone personal context (calendar, place, texts to carers), re-run on iOS 27: **8/10 on the iPhone, 10/10 with Best quality, zero wrong drafts**; every calendar and place question gets the correct detail.

## What we learned (the honest bits)

- **Apple's default guardrails refused 31 of 50 ordinary prompts** ("Thanks for today") as unsafe. Rewriting the user's own text is a *content transformation*; `permissiveContentTransformations` fixed every refusal.
- **Prompt structure mattered more than model size.** Moving fixed rules into instructions, adding worked examples and forbidding added facts took the iPhone from 75% to 87.5%.
- **Small on-device models skip tools and invent facts.** Given calendar and clock tools, Apple's model often answered without calling them — *"My appointment is at 1700 hours."* For someone whose words these are, a wrong time in their voice is worse than none. So the clock, calendar and place are looked up by the app (with Best quality, Gemini gets the place as a real tool); a sentence stating a time or place that didn't come from them is dropped, and if the model leaves the real detail out, the app adds it as its own tile.
- **Structured output needs exact counts.** With "1 to 3 sentences", Gemini Nano often returned one; asking for exactly three restored the choices. Repeating the schema in the prompt doubled Apple-model latency for no gain.
- **The on-device model changed under us.** On 24 Nov the *unchanged* v2 build scored 28% where it had scored ~80% two days earlier — iOS 27 shipped a new system model (`nd bthrm` → "And both of them"). Apple's adapter toolkit doesn't support OS 27, so the fixes were all prompt-side, measured on the phone after each change: more worked examples, a short-forms list (`nd` = need), "verbs ask the other person to do it", examples written in the structured-output shape (faster, too), and the two closest examples from a built-in bank sent with each request. Held-out went 35% → 60%; the cloud-first **Best quality** switch covers the rest. Lesson: a hybrid app must re-measure its on-device model after every OS update — and keep prompts in Remote Config so the fix ships without an app release.
- **Retrieval beats rules for small models.** Showing the model *its user's own* past abbreviations took personal items from 0/10 to 8/10; the same trick with a built-in example bank lifted held-out by 15 points. Shortening the rules did nothing measurable.
- **Image models have tight rate limits.** Drawing the 30 built-in tiles ran into `429 Resource exhausted` after a few images, so they're pre-drawn and shipped; making a personal tile says plainly when Gemini is busy and offers your photo instead.
- **Small models make things up even when summarising.** Asked for key words, Apple's model wrote ALL CAPS, padded with "you", copied the prompt's example times into lines with no time, and once added a name nobody said. The first prompt scored 67% while doing that; a stricter prompt alone made it worse (42%). The reliable fix was code: a key word is kept only if it was actually said, with its casing taken from how it was said — 75%, and nothing invented.
- **TTS models speak their stage directions.** Every way of asking for a tone was sometimes read aloud, so the cloud voice gets **only the exact sentence** and tone is applied on the device.

## Safety and trust

- **Nothing is ever spoken or sent without a tap.** What you typed is always offered as *"Say as typed"*. Texts to carers open Messages; you press Send.
- The first suggestion never adds facts you didn't type; real details (calendar, place, photo) appear only from real sources.
- Conversations and photos live in memory only — never stored or synced. Learned phrases can be forgotten in Settings.
- Listening pauses while Voicebridge speaks, so it never hears itself as the other person.
- No medical advice: suggestions only rephrase what was typed.

## Run it

**Web** (Chrome 139+; for on-device AI enable `chrome://flags/#prompt-api-for-gemini-nano-multimodal-input`):

```bash
cd web && npm install && npm run dev
```

Open the console, copy the *App Check debug token*, and register it in Firebase console → App Check → your web app → *Manage debug tokens*. The evaluation page is at `/#eval`.

**iOS** (Xcode 26+, an Apple Intelligence iPhone, a free Apple account works):

```bash
cd ios && cp Local.xcconfig.example Local.xcconfig   # set your team ID and bundle ID
brew install xcodegen && xcodegen && open Voicebridge.xcodeproj
```

The repo includes this project's `GoogleService-Info.plist` (public client identifiers only, like the web config; App Check protects the backend), so the app builds and runs against the hosted Voicebridge project as-is — use any bundle ID in `Local.xcconfig`.

**App Check debug token (judges and testers):** run on the device once, copy the line `Firebase App Check debug token: …` from the Xcode console, and [open an issue](https://github.com/aravindsriraj/voicebridge/issues/new?title=App%20Check%20debug%20token) with the token — we'll register it, usually within a day. Until it's registered, Firebase rejects the app's requests; typing and speaking what you typed still work. Or use your own Firebase project: replace the plist with yours and register the token there.

**Evaluations on iPhone** (from Xcode's scheme arguments or `xcrun devicectl … process launch`): `--auto-eval` (suggestions and replies), `--auto-eval --cloud`, `--auto-eval --best` (cloud first), `--auto-eval --personal` (with and without learned examples), `--auto-eval --tools` (calendar, place, texts to carers with stand-in data). Add `--local-config` to use the bundled prompts instead of Remote Config, `--no-bank` to leave out the example bank. Results print as JSON in the console. On the web: `/?local#eval`.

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

Android (no Nano-capable test device), first-letter typing on small on-device models, calendar and texts to carers on the web, core-vocabulary picture layouts, testing with AAC users and speech-language therapists.

## How it was built

- **New for #BuildHybridAI:** Voicebridge was started and built during the submission period (first commit 22 Nov 2026; v1, v2 and v3 are all in this repo's history). No earlier app or pre-existing code was reused.
- **Tools:** built with Claude Code, using the Firebase agent skills (Firebase AI Logic, App Check, Remote Config, Firestore). All AI in the app runs through Firebase AI Logic.
- **Open-source pieces:** the Firebase SDKs (Apache-2.0), Vite and Vitest (MIT), XcodeGen (MIT) and the Newsreader font (OFL). The 30 built-in picture tiles and 46 common key-word pictures were drawn for this project with Gemini image generation through Firebase AI Logic ([`web/make-tiles.html`](web/make-tiles.html)).

## License

Apache-2.0 — see [LICENSE](LICENSE).
