# Voicebridge

**A faster, private voice for people who can't speak.**

Type a few letters, like `ok bt tird`, and Voicebridge offers the sentence you mean: *"It was okay, but I'm tired."* Tap it and it's spoken. Can't spell? Tap pictures: **me · drink · tea** becomes *"I want tea."* Hard to follow fast speech? **Help me understand** shows what the other person said as key words with pictures and one plain sentence.

It runs on the device first, with **Firebase AI Logic hybrid inference** on an iPhone app (Apple Foundation Models) and a web app (Chrome's Gemini Nano). Gemini in the cloud is used only when the user allows it.

- **Try it:** https://voicebridge-hybrid.web.app (Chrome on a computer)
- **iPhone:** build from this repo, see [Run it](#run-it)
- **Built for** [#BuildHybridAI](https://firebasehybridaihackathon.devpost.com/)

**Contents:** [Why](#why) · [Features](#features-and-how-to-try-them) · [On-device or cloud?](#on-device-or-cloud) · [Firebase AI Logic](#how-firebase-ai-logic-is-used) · [Results](#results) · [What we learned](#what-we-learned) · [Safety](#safety-and-trust) · [Run it](#run-it)

## Why

People with ALS/MND, cerebral palsy, a removed voice box, or speech loss after a stroke often still spell perfectly, but typing every letter with one finger, a switch or eye-gaze is far slower than speaking. Conversations move on without them. Google Research's *SpeakFaster* showed that AI expansion of abbreviations speeds up eye-gaze typing; Voicebridge brings that to a free, private, everyday app.

Many others can't spell at all: aphasia after a stroke, some autistic people, low literacy. Picture boards help, but stock symbols rarely show *their* dog or *their* mug, and a row of symbols isn't a sentence. **Pictures** turns tapped pictures into full sentences and draws your own pictures in the same style.

And talking is two-way. Many people with aphasia also find fast speech hard to *understand*. Speech therapists use "Supported Conversation": the partner writes down key words and points to pictures while talking. AAC apps mostly help people speak; **Help me understand** does the partner's half, automatically.

These are conversations with doctors, partners and carers: private, all day, often offline. That's why the AI runs on the device first.

## Features and how to try them

Every web example works at https://voicebridge-hybrid.web.app. If your browser has no on-device model, choose **Settings → Where your sentences are made → Balanced** to use the cloud.

| Feature | iPhone | Web | Try this |
|---|:-:|:-:|---|
| [Sentences from a few letters](#sentences-from-a-few-letters) | ✅ | ✅ | type `pls opn wndw` |
| [Help me understand](#help-me-understand) | ✅ | ✅ | *What did they say?* → `Your appointment with the physio moved to Thursday at three, Meena will drive you` |
| [Instant replies](#instant-replies) | ✅ | ✅ | *What did they say?* → `Do you want tea or coffee?`, type nothing |
| [Pictures](#pictures) | ✅ | ✅ | **Pictures** → tap **me**, **drink**, **tea** |
| [Your own picture tiles](#your-own-picture-tiles) | ✅ | ✅ | Pictures → **My tiles → +** → `Bruno` + a photo → **Make picture** *(cloud)* |
| [Listen](#listen) | ✅ | ✅* | tap **Listen** and let someone talk |
| [Look (photo)](#look) | ✅ | ✅ | camera → a menu photo → type `msla dsa pls` |
| [Urgent and tones](#urgent-and-tones) | ✅ | ✅ | type `cant brth chst pn` |
| [Sounds like you](#sounds-like-you) | ✅ | ✅ | type `bd`, pick *"Bruno, down!"* once; next time it comes first |
| [Profile and quick phrases](#profile-and-quick-phrases) | ✅ | ✅ | Settings → About you: `Meena (wife)`, then type `cl mna` |
| [Calendar](#calendar-and-place-iphone) | ✅ | — | Settings → Calendar on, then type `whn s my apt` |
| [Where you are](#calendar-and-place-iphone) | ✅ | — | Settings → Where I am on, then type `whr am i` |
| [Text a carer](#text-a-carer-iphone) | ✅ | — | add a person in Settings, then type `tell mna tired` |
| [Voices and read-along](#voices) | ✅ | ✅ | tap a sentence; on iPhone, use your Personal Voice |
| [Best quality](#private-balanced-or-best-quality) | ✅ | ✅ | Settings → **Best quality** |
| [Sync](#sync-and-keyboard) | ✅ | ✅ | the person icon → create an account on both |
| [Keyboard only](#sync-and-keyboard) | — | ✅ | type, press **↑**, then **Enter** to speak |

\* Web listening only where the browser can recognise speech on the device; otherwise there's no Listen button.

### Sentences from a few letters

Drop the vowels, or type the first letter of each word. Three sentences stream in, plainest first; tap one and it's spoken. What you typed is always offered last as **Say as typed**, so nothing is spoken that you didn't choose.

<table><tr><td align="center"><img src="docs/screenshots/ios-suggestions.png" width="220" alt="Typing 'pls opn wndw' on iPhone suggests 'Please open the window.' and two variations, plus 'Say as typed'"><br><sub>iPhone: <code>pls opn wndw</code>, on the device</sub></td><td align="center"><img src="docs/gifs/letters.gif" width="480" alt="After 'How was the appointment?', typing 'ok bt tird' brings 'It was okay, but tired.' and two more, made by Gemini Nano in the browser"><br><sub>Web: what they said guides the meaning (Gemini Nano, in the browser)</sub></td></tr></table>

| You type | Top suggestion |
|---|---|
| `pls opn wndw` | Please open the window. |
| `ok bt tird` | It was okay, but I'm tired. |
| `wht r sd efcts` | What are the side effects? |
| `iwsw` (first letters) | I want some water. *(cloud; small on-device models struggle with this style)* |

What the other person said guides the meaning: after *"Did the nurse come?"*, `nt tdy` becomes *"Not today."* The badge at the top shows where it ran: **On this iPhone**, **In this browser** or **Cloud**.

### Help me understand

On by default (Settings → **Help me understand**). When the other person speaks (Listen, or typed into *What did they say?* on the web), a card shows **2 to 4 key words**, each with its picture, and the line as **one plain sentence**.

<table><tr><td align="center"><img src="docs/gifs/understand.gif" width="480" alt="Typing what the other person said; Gemini Nano shows nurse, tomorrow, morning and hospital with pictures or word cards, and 'Nurse comes tomorrow morning. Taxi to hospital. Soup for lunch.'"><br><sub>Key words with pictures (a word card when there is none), then plain words, on-device</sub></td></tr></table>

*"Your appointment with the physio moved to Thursday at three, Meena will drive you"* → **Meena · physio · Thursday · 3 pm** and *"Meena will drive you to your physio on Thursday at 3 pm."*

- **Pictures:** first the built-in and your own tiles, then **46 pre-drawn common words** (meals, places, transport, clothes, physio, nurse…) and other names for tiles ("tablets" → medicine). They ship with the app, so they work offline.
- **A word with no picture** shows as a large word card at once. With Balanced or Best quality, Gemini draws it in the same style in the background, and it's kept on the device for next time. Names, days, times and changes of plan ("moved", "cancelled") are never drawn: a made-up face for "Meena" would mislead.
- **Nothing invented:** a key word is kept only if it was actually said (a time may be rewritten, "three" → "3 pm"). Apple's model once added a name nobody said; the app drops it.

### Instant replies

When the other person says something and you haven't typed, three replies appear at once under *Reply to: "…"*. One tap answers. Start typing and they become normal suggestions; clear the field and they come back.

<table><tr><td align="center"><img src="docs/gifs/replies.gif" width="480" alt="After 'Do you want tea or coffee?', tea and coffee pictures and the replies 'Tea, please.' and 'Just coffee, thanks.' appear before anything is typed"><br><sub>Replies (and the key words) before a letter is typed, on-device</sub></td></tr></table>

| They say | Replies (examples) |
|---|---|
| Do you want tea or coffee? | Tea, please. · Coffee, please. · Neither, thank you. |
| Is the music too loud? | Yes, it is too loud. · No, it is fine. · Could you turn it down? |

### Pictures

Tap **Pictures**, then tap pictures in order. They line up in a strip and three sentences appear, made by the same on-device model as typing.

<table><tr><td align="center"><img src="docs/screenshots/ios-pictures.png" width="220" alt="Pictures mode on iPhone: tapping 'me' and 'drink' suggests 'I need a drink.' and two more"><br><sub>iPhone: me · drink</sub></td><td align="center"><img src="docs/gifs/pictures.gif" width="760" alt="Tapping pain then doctor gives 'I am in pain.', 'I need to see a doctor.' and a longer sentence; the Urgent tone switches on by itself"><br><sub>Web: pain · doctor → sentences, and Urgent switches on by itself</sub></td></tr></table>

| You tap | Top suggestion |
|---|---|
| me · drink | I need a drink. |
| me · drink · tea | I want tea. |
| pain · doctor | I am in pain, please call a doctor. *(Urgent switches on by itself)* |
| yes | Yes. |

30 built-in pictures in six groups (People, Needs, Feelings, Things, Places, Answers), drawn for this project with Gemini image generation and shipped with the app.

### Your own picture tiles

**My tiles → +**: give it a name (`Bruno`) and, if you like, a photo.

- **Balanced or Best quality:** tap **Make picture** and Gemini draws your dog, your mug or your daughter in the same style. Or use your photo instead.
- **Private:** your photo (cropped square) or a plain tile with the name. Nothing is sent.

The tile is kept on the device and works offline: in Airplane mode, **Bruno · outside** still becomes *"Bruno is outside."*

### Listen

Tap **Listen**: the other person's speech becomes text **on the device only**, with instant replies and Help me understand. Listening pauses while Voicebridge speaks, so it never hears itself.

### Look

Tap the **camera** and take or choose a photo of a menu, a medicine box or a sign. It's read once into a short note, and for the next 10 minutes your suggestions use it: with a café menu, `msla dsa pls` → *"Masala dosa, please."*

<table><tr><td align="center"><img src="docs/screenshots/ios-look.png" width="220" alt="A menu photo read on the iPhone; typing 'msla dsa pls' suggests 'I need the Masala dosa, please.'"><br><sub>iPhone: read on the device</sub></td><td align="center"><img src="docs/screenshots/web-look.jpg" width="420" alt="A menu photo on the web; typing 'msla dsa pls' suggests 'Masala dosa please.'"><br><sub>Web: the photo shapes the suggestions</sub></td></tr></table>

- **iPhone:** Apple's Vision reads the text on the iPhone. Only a photo with almost no text goes to Gemini for a description, and only when the cloud is allowed.
- **Web:** Gemini Nano reads the photo in the browser; the cloud only if you allowed it.
- Photos are never saved or synced.

### Urgent and tones

Pain, breathing, falls and emergencies are flagged, and the **Urgent** tone switches on by itself: `cant brth chst pn` → *"I can't breathe and I have chest pain."* **Plain, Warm, Urgent, Playful** change how the next sentence sounds, never the words.

### Sounds like you

Everyone abbreviates differently. When you pick a sentence, Voicebridge remembers what you typed and what you meant, on the device and never synced. Next time your closest examples go with the request, so `bd` offers *"Bruno, down!"* and `mt` offers *"Meena, can you bring my tablets?"* Settings → **Forget what it learned** clears it.

### Profile and quick phrases

Settings → **About you**: names, places and how you talk, so `cl mna` becomes *"Call Meena."* **Quick phrases** are one tap away on the home screen, and sentences you say often are added for you.

<table><tr><td align="center"><img src="docs/screenshots/ios-home.png" width="220" alt="iPhone home screen with quick phrases, the tone bar, camera and Listen buttons"><br><sub>Quick phrases on the home screen</sub></td><td align="center"><img src="docs/screenshots/ios-settings.png" width="220" alt="iPhone Settings: About you and Quick phrases"><br><sub>About you and quick phrases</sub></td></tr></table>

### Calendar and place (iPhone)

Settings → **Let suggestions use** → **Calendar** and **Where I am**. The app looks these up itself on the iPhone:

- `whn s my apt` → *"When is my appointment?"* · *"Appointment with Dr. Rao, Thursday 26 November, 3:00 pm, City Hospital."*
- `whr am i` → *"I'm at City Hospital, Main Road, Chennai."*

A sentence stating a time or place that didn't come from them is dropped. If the answer leaves the real detail out, Voicebridge adds it as its own tile.

### Text a carer (iPhone)

Settings → **People to text → Add a person** (Voicebridge only gets that person's name and number). Then type `tell`, `txt` or `msg`, a few letters of the name, and the message: `tell mna tired` → **Text Meena: "I'm tired."** Messages opens with the text filled in, and **you** tap Send.

### Voices

- The device voice, with **read-along** highlighting each word as it's spoken.
- **Apple Personal Voice** (iPhone): if you recorded one, Voicebridge speaks in **your own voice**, on the iPhone. For someone losing their speech to ALS, it is still them talking.
- **Expressive cloud voice** (optional): for Warm, Urgent or Playful, Gemini text-to-speech speaks the exact sentence you chose, and nothing else is sent.

<table><tr><td align="center"><img src="docs/screenshots/ios-speaking.png" width="220" alt="The chosen sentence spoken on iPhone, with letters saved"><br><sub>iPhone: tap to speak</sub></td><td align="center"><img src="docs/screenshots/web-speaking.jpg" width="420" alt="Read-along on the web: the word being spoken is highlighted"><br><sub>Web: read-along</sub></td></tr></table>

### Private, Balanced or Best quality

One choice in Settings decides where sentences are made. **Private** is the default.

<table><tr><td align="center"><img src="docs/screenshots/web-onboarding.jpg" width="480" alt="First launch on the web: when the browser can't run the AI privately, the cloud is offered plainly, off by default"><br><sub>First launch: the cloud is offered, never assumed</sub></td></tr></table>

- **Private:** only on the device. Nothing you type leaves it.
- **Balanced:** on the device first; Gemini in the cloud only when the device can't. Also lets Gemini draw pictures.
- **Best quality:** Gemini in the cloud first, the device as backup. On the iPhone it lifts our typing score from about 55% to 80%. What you type goes to Google every time while it's on, and Settings says so.

### Sync and keyboard

- **Sync:** the person icon → create an account (email and password) on both. Your profile and quick phrases stay the same everywhere. Conversations, photos, learned phrases and people to text are never synced.
- **Keyboard (web):** type, press **↑** to reach the suggestions, arrow keys to move, **Enter** or **Space** to speak. The iPhone app has VoiceOver labels on every control.

<table><tr><td align="center"><img src="docs/screenshots/ios-sync.png" width="220" alt="Sign in to sync: only the profile and quick phrases sync"><br><sub>Sync: profile and quick phrases only</sub></td></tr></table>

## On-device or cloud?

**The rule:** the device first; the cloud only when you choose it. The badge always shows where the last answer was made.

### iPhone

| Feature | On the device | In the cloud, only when… |
|---|---|---|
| Suggestions, replies, picture sentences, Help me understand | Apple Foundation Models, through Firebase AI Logic | …you chose **Balanced** and Apple's model isn't available (no Apple Intelligence, turned off, or still downloading), or you chose **Best quality**. Model: `gemini-3.5-flash-lite` |
| Pictures for tiles and key words | Built-in tiles and 46 common words ship with the app; drawn pictures are kept on the iPhone | …you tap **Make picture**, or a key word has no picture, with **Balanced** or **Best quality**. Model: `gemini-3.1-flash-lite-image` |
| Look (photo) | Apple Vision reads the text | …the cloud is allowed and the photo has almost no text |
| Calendar, place | Read by the app on the iPhone | sent along only if that request goes to the cloud |
| Learned abbreviations | Stored and chosen on the iPhone | sent along only with a cloud request |
| Listen | Apple speech recognition, on the device only | never |
| Speaking | iPhone voice or your **Personal Voice** | …a Warm, Urgent or Playful tone with the cloud voice on and no Personal Voice. Model: `gemini-3.8-flash-tts`, sent only the sentence |
| Sync | — | …you sign in (profile and quick phrases only) |

### Web

| Feature | On the device | In the cloud, only when… |
|---|---|---|
| Suggestions, replies, picture sentences, Help me understand | Gemini Nano in Chrome (desktop, version 139+), through Firebase AI Logic | …you chose **Balanced** and Nano isn't available here, or you chose **Best quality**. With neither, you can still speak what you type |
| Pictures for tiles and key words | Built-in tiles and 46 common words ship with the app; drawn pictures are kept in this browser | …**Make picture** or a key word without a picture, with **Balanced** or **Best quality** |
| Look (photo) | Gemini Nano reads the photo | …**Balanced** and Nano can't take images here |
| Learned abbreviations | Stored and chosen in this browser | sent along only with a cloud request |
| Listen | The browser's on-device speech recognition | never; without it there's no Listen button |
| Speaking | The browser's voice | …a Warm, Urgent or Playful tone with the cloud voice on. Sent only the sentence |

A cloud request carries only what that feature needs: what you typed, the recent conversation, your profile and quick phrases, and the photo text or photo.

**Why on-device first:** a suggestion must land in about a second, mid-conversation; these conversations are private; AAC is used all day, so per-keystroke cloud calls would make a free app impossible; and hospitals and homes are often without signal.

## How Firebase AI Logic is used

Every generative AI call (text, images and the cloud voice) goes through Firebase AI Logic. Speech recognition and reading text in photos use the platform's own on-device APIs.

| Capability | iPhone | Web |
|---|---|---|
| **Hybrid, on-device first** | [`Suggester.swift`](ios/Voicebridge/Suggester.swift): `HybridModel(primary: SystemLanguageModel(guardrails: .permissiveContentTransformations), secondary: geminiModel)`; on-device only in Private | [`ai.ts`](web/src/ai.ts): `InferenceMode.PREFER_ON_DEVICE` / `ONLY_ON_DEVICE`; `inferenceSource` drives the badge |
| **Hybrid, cloud first** (Best quality) | `HybridModel(primary: geminiModel, secondary: SystemLanguageModel)` | `InferenceMode.PREFER_IN_CLOUD` |
| **Structured output** | `@Generable` `Suggestions { sentences, urgent }` and `Understanding { simple, words }` | one JSON Schema for Nano (`responseConstraint`) and the cloud (`responseJsonSchema`) |
| **Streaming** | partial snapshots fill the tiles | `generateContentStream`; finished sentences taken from partial JSON |
| **Image generation** | [`TileArt.swift`](ios/Voicebridge/TileArt.swift): your tiles and missing key-word pictures | [`tile-art.ts`](web/src/tile-art.ts): the same, plus the page that drew the shipped sets |
| **Image input** | a scene description when Vision finds little text ([`Look.swift`](ios/Voicebridge/Look.swift)) | the photo to Gemini Nano, cloud fallback ([`look.ts`](web/src/look.ts)) |
| **Function calling** | `whereAmI` tool with Best quality ([`Tools.swift`](ios/Voicebridge/Tools.swift)) | — (Nano has no tools) |
| **Text-to-speech** | [`Speaker.swift`](ios/Voicebridge/Speaker.swift) | [`voice.ts`](web/src/voice.ts) |

- **Provider:** Agent Platform Gemini API (Vertex AI), `global` location.
- **App Check:** required. The debug provider in development (tokens are never committed); reCAPTCHA Enterprise on the hosted web app.
- **Remote Config:** the main prompts (suggestions, replies, pictures, Help me understand), model names and tuning live in [`shared/defaults.json`](shared/defaults.json), turned into the Remote Config template by [`scripts/rc-template.mjs`](scripts/rc-template.mjs). When iOS 27 changed Apple's model, most of the fix shipped through Remote Config without an app release.
- **Authentication + Cloud Firestore:** optional sync (`users/{uid}`, last edit wins, unsynced edits never overwritten), with owner-only, schema-checked [security rules](firestore.rules).
- **Hosting:** https://voicebridge-hybrid.web.app
- **One shared core, twice:** prompt building, parsing and the safety checks are written in TypeScript and Swift, and both are tested against the same [`shared/vectors.json`](shared/vectors.json).

## Results

Our test set ([`shared/eval.json`](shared/eval.json)) has 40 shortened-word and 10 first-letter items used for tuning, **20 held-out items never used for tuning**, 15 replies, 10 "sounds like you" items, 10 iPhone calendar/place/carer items and 12 Help me understand items. Typing is scored strictly: the exact expected sentence must be in the top 3. We wrote the set ourselves, not AAC users. Full log: [`eval/README.md`](eval/README.md).

**Latest (iPhone 16 Pro on iOS 27.2.1, Chrome desktop, 24–28 Nov):**

| | iPhone on-device | Chrome Gemini Nano | Best quality (Gemini first) |
|---|---|---|---|
| Typing, held-out | 60% | **75%** | 80% |
| Typing, tuning set | 48–57% (~37/40 by meaning) | 70% | 80% |
| Sounds like you: without → with learned | **0 → 8** of 10 | **0 → 9** of 10 | — |
| Help me understand | 9/12 | **10/12** | 11/12 |
| Calendar, place, carer texts | 8/10 | — | 10/10 |
| Typical time per answer | ~1.2–1.6 s | ~1.3–2.7 s | ~1–1.7 s |

- **No wrong texts to carers** in any run, and **no invented names or times** in Help me understand.
- On-device misses in Help me understand: "appointment" chosen over "physio", a lost choice ("soup or sandwich"), and one line about tablets that Apple's guardrail blocks (Best quality answers it).
- Replies are usually right in meaning on the device but rarely the exact expected words. First-letter typing (`iwsw`) stays weak on the device (10–20%) and works in the cloud (60%).
- **Before iOS 27** (22 Nov), the same iPhone scored about 80% on typing; see [What we learned](#what-we-learned).

## What we learned

- **The on-device model changed under us.** After updating to iOS 27, our *unchanged* build fell from about 80% to 28%: the new OS shipped a new system model (`nd bthrm` → "And both of them"). Apple's adapter toolkit doesn't support it, so every fix was in the prompts, measured on the phone after each change: more worked examples, a short-forms list, examples in the structured-output shape, and the two closest examples from a built-in bank. Held-out went from 35% to 60%, and **Best quality** covers the rest. A hybrid app must re-measure its on-device model after every OS update, and keep prompts in Remote Config so the fix ships the same day.
- **Apple's default guardrails refused 31 of 50 ordinary prompts** ("Thanks for today"). Rewriting the user's own text is a *content transformation*; `permissiveContentTransformations` fixed every refusal.
- **Small models skip tools and invent facts.** Given calendar and clock tools, Apple's model often answered without calling them: *"My appointment is at 1700 hours."* A wrong time in someone's own voice is worse than none, so the app looks up the clock, calendar and place itself, drops any time or place that didn't come from them, and adds the real detail if the model leaves it out.
- **Guard in code, not just in the prompt.** Asked for key words, Apple's model wrote ALL CAPS, padded with "you", copied example times from the prompt, and once added a name nobody said. A stricter prompt alone made it worse (67% → 42%); a small tested check (a key word must have been said) fixed it: 75%, nothing invented.
- **Retrieval beats rules for small models.** Showing the model its user's own past abbreviations took personal items from 0/10 to 8/10; a built-in example bank lifted held-out by 15 points.
- **Structured output needs exact counts.** With "1 to 3 sentences", Gemini Nano often returned one; asking for exactly three restored the choices.
- **Image models have tight rate limits.** Gemini's image model returns `429` after a couple of quick pictures, so the 30 tiles and 46 common words are pre-drawn and shipped, and drawing in the app is one picture at a time with retries and a word card meanwhile.
- **Text-to-speech models read their stage directions aloud.** So the cloud voice gets only the exact sentence, and tone is applied on the device.

## Safety and trust

- **Nothing is spoken or sent without a tap.** What you typed is always offered as *Say as typed*. Texts to carers open Messages; you press Send.
- **Real details only from real sources.** A time or place the model made up is dropped; key words must have been said.
- **Conversations and photos stay in memory only:** never stored or synced. Learned phrases can be forgotten in Settings.
- **No medical advice:** suggestions only rephrase what you typed or tapped.

## Run it

**Web** (Chrome 139+; for on-device AI, enable `chrome://flags/#prompt-api-for-gemini-nano-multimodal-input`):

```bash
cd web && npm install && npm run dev
```

Open the browser console, copy the *App Check debug token*, and register it in Firebase console → App Check → your web app → *Manage debug tokens*. The evaluation page is at `/#eval`.

**iPhone** (Xcode 26+, an iPhone with Apple Intelligence on iOS 26+, a free Apple account works):

```bash
cd ios && cp Local.xcconfig.example Local.xcconfig   # set your team ID and any bundle ID
```

```bash
brew install xcodegen && xcodegen && open Voicebridge.xcodeproj
```

The repo includes this project's `GoogleService-Info.plist` (public client identifiers only; App Check protects the backend), so the app runs against the hosted Voicebridge project as is.

**App Check debug token (judges and testers):** run on the iPhone once and copy the line `Firebase App Check debug token: …` from the Xcode console. **Never post the token publicly:** anyone who has it can use the project's AI as if they were the app. Instead, [open an issue](https://github.com/aravindsriraj/voicebridge/issues/new?title=App%20Check%20debug%20token%20request) **without the token**, and we'll reply with a private way to send it, then register it, usually within a day. Tokens are removed after judging. Until then, Firebase rejects the AI requests; typing and speaking what you typed still work. Or use your own Firebase project (below).

**Evaluations on iPhone** (Xcode scheme arguments or `xcrun devicectl … process launch`): `--auto-eval` runs suggestions and replies; add `--best` (cloud first), `--cloud`, `--personal` (with and without learned examples), `--tools` (calendar, place, carer texts with stand-in data) or `--understand` (Help me understand). `--local-config` uses the bundled prompts instead of Remote Config. Results print as JSON in the console.

**Your own Firebase project:** Blaze plan, AI Logic with the Agent Platform (Vertex AI) provider, App Check enforced (reCAPTCHA Enterprise for the web), Authentication with Email/Password, and Firestore. Update `web/src/firebase-config.ts`, then:

```bash
node scripts/rc-template.mjs && firebase deploy --only hosting,remoteconfig,firestore:rules
```

**Tests** (the same shared cases against both cores):

```bash
cd web && npx vitest run
```

```bash
cd ios/Core && swift test
```

## Not yet

Android (no Nano-capable test device), first-letter typing on small on-device models, calendar and carer texts on the web, core-vocabulary picture layouts, and testing with AAC users and speech-language therapists.

## How it was built

- **New for #BuildHybridAI:** Voicebridge was started and built during the submission period (first commit 22 Nov 2026; v1, v2 and v3 are all in this repo's history). No earlier app or code was reused.
- **Tools:** built with Claude Code and the Firebase agent skills (Firebase AI Logic, App Check, Remote Config, Firestore).
- **Open-source pieces:** the Firebase SDKs (Apache-2.0), Vite and Vitest (MIT), XcodeGen (MIT) and the Newsreader font (OFL). The 30 built-in tiles and 46 common key-word pictures were drawn for this project with Gemini image generation through Firebase AI Logic ([`web/make-tiles.html`](web/make-tiles.html)).

## License

Apache-2.0, see [LICENSE](LICENSE).
