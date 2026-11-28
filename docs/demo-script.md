# Demo video script — 2:50 (hard limit 3:00)

**Plan:** the web app carries the story (it's what judges can try straight away), then one fast iPhone segment shows the same features running on Apple's on-device model, plus what only the iPhone does. Both platforms are seen working, because both are submitted.

**Goal:** in under three minutes a judge should see (1) a real problem and who has it, (2) both platforms working **on the device**, (3) the hybrid switch to Gemini in the cloud and why, and (4) proof that it works.

**The story:** Ravi had a stroke. He can still spell but types slowly, and fast speech is hard for him to follow. Meena (his wife) talks with him.

**Format:** Chrome on a laptop for the web scenes; iPhone screen recordings for the iPhone segment; a short real scene at the start (Ravi typing, Meena waiting). The voice-over is about 290 words (≈ 2 minutes at a calm pace), leaving room for Meena's line and the app speaking. Speed up any wait in editing and keep the badge visible.

---

## Script

| Time | On screen | Voice-over |
|---|---|---|
| **0:00–0:20** | **The problem.** Meena asks *"How was the appointment?"* Ravi types with one finger, one letter at a time: `i… t… w… a… s…`. A small timer runs in the corner. Meena glances at her phone and turns away; his half-typed sentence stays on the screen. Caption: **Speech ≈ 150 words/min · typing to talk ≈ 10** (small source line: *Waller et al., CACM 2025*). Title card: **Voicebridge**, *A faster, private voice*. | "Conversation moves at about 150 words a minute. People who type to speak, after a stroke, or with ALS or cerebral palsy, often manage about ten. Ravi knows exactly what he wants to say. By the time he's typed it, Meena has moved on. And when she talks fast, he can't always follow her either." |
| **0:20–0:36** | **Letters → sentence (web).** https://voicebridge-hybrid.web.app, badge **In this browser**. *What did they say?*: `How was the appointment?` Then type `ok bt tird` → three sentences appear → click *"It was okay, but I'm tired."* → spoken, each word lights up. | "With Voicebridge, a few letters become the sentence he means. Gemini Nano writes it right here in Chrome, through Firebase AI Logic, and nothing he typed leaves the laptop." |
| **0:36–0:58** | **Help me understand + replies (web).** *What did they say?*: `The nurse will come tomorrow morning, then we'll take a taxi to the hospital` → **nurse · tomorrow · morning · hospital** with pictures, one plain sentence, and replies waiting → click one. | "So Voicebridge helps with both. When Meena speaks, it shows the key words with pictures and one plain sentence, the way a speech therapist would write them down, and offers replies before he types a letter." |
| **0:58–1:10** | **Pictures (web).** **Pictures** → click **pain**, then **doctor** → *"I am in pain."* · *"I need to see a doctor."* → **Urgent** switches on by itself. | "For people who can't spell, there are pictures. Two taps, a whole sentence, and it notices when something is urgent." |
| **1:10–1:28** | **Your own picture, then offline (web).** Settings → **Balanced**. My tiles → **+** → dog photo → `Bruno` → **Make picture** → Bruno in the same style → Save. Settings → **Private**, turn **Wi-Fi off** → click **Bruno · outside** → *"Bruno is outside."*, badge still **In this browser**. | "When he allows it, Gemini in the cloud draws his own world once: his dog, his mug. After that it's stored on his device, and with Wi-Fi off, it still works." |
| **1:28–2:00** | **iPhone (same features, plus more).** Badge **On this iPhone**. Quick cuts: type `ok bt tird` → tap → spoken in **Ravi's Personal Voice**. Tap **Listen**; Meena says the nurse line → the same key-word card. Type `whn s my apt` → *"Appointment with Dr. Rao, Thursday, 3:00 pm."* Type `tell mna tired` → **Text Meena** → Messages opens, ready to send. | "Everything you've seen also runs on iPhone, with Apple's on-device model through the same Firebase AI Logic SDK. There's more: it speaks in his own recorded voice, listens on the device, knows his real appointment from his calendar, and texts Meena in a few keystrokes. He still taps Send." |
| **2:00–2:18** | **Privacy choice + hybrid (web).** Settings → *Where your sentences are made*: **Private / Balanced / Best quality**. Pick **Best quality** → type `ok bt tird` again → badge changes to **Cloud**. Overlay two code lines: `HybridModel(primary: SystemLanguageModel, secondary: gemini)` and `InferenceMode.PREFER_ON_DEVICE`. | "Ravi chooses. Private stays on the device. Balanced uses Gemini only when the device can't. Best quality puts Gemini first. One hybrid SDK, both directions, with App Check and Remote Config behind it." |
| **2:18–2:38** | **Proof.** Results card (from the README): held-out typing **75% Gemini Nano · 60% iPhone · 80% Gemini**; Help me understand **10/12 · 9/12 · 11/12**; *no invented names or times*. Then: *iOS 27 changed Apple's model: 80% → 28%; retuned through Remote Config to 60%, Best quality 80%*. | "We measured everything. When an iOS update changed Apple's model and our scores dropped, we retuned the prompts and shipped most of the fix through Remote Config, without an app release." |
| **2:38–2:50** | **Close.** Ravi's Personal Voice (iPhone): *"Thank you for today."* Meena smiles. End card: **Voicebridge** · voicebridge-hybrid.web.app · github.com/aravindsriraj/voicebridge · *iPhone and web*. | "Voicebridge. A faster, private voice, on the web and on iPhone." |

**Judging criteria, where they're covered:** *Technological implementation*: 0:20, 0:36, 1:10, 1:28, 2:00 (on-device on both platforms, hybrid both ways, cloud only for what needs it). *Design*: every scene (one click to speak, pictures, plain words, the badge). *Potential impact*: 0:00 (the speed gap, with a source), 0:36, 0:58 (stroke, aphasia, people who can't spell). *Quality of the idea*: 0:36 (help understanding, not only speaking) and 1:10 (your own pictures, offline). *Proof*: 2:18.

---

## Before recording

**Chrome (web)**
- https://voicebridge-hybrid.web.app on a laptop with Gemini Nano ready (badge **In this browser**). Settings → **Private** for every scene except **Make picture**.
- Settings → About you: name *Ravi*, people *Meena (wife), Anu (daughter)*.
- Run each line once before recording (the appointment question, `ok bt tird`, the nurse line, pain · doctor), so the model is warm and answers fast. If a line gives weak key words, re-run it; known good: the nurse/taxi/hospital line.
- Have the dog photo on the laptop. Gemini's image model is sometimes busy: make a **Bruno** tile once beforehand. If **Make picture** fails during recording, retry after a minute, or use the earlier take.
- Delete any old Bruno tile before the take (the × on the tile), so it's made fresh on camera.
- **Rehearse the Wi-Fi-off moment** once: after saving Bruno, set Settings back to **Private**, turn Wi-Fi off and tap **Bruno · outside**. If no sentence appears offline, drop the Wi-Fi part and say "it's stored on his device" instead.
- Hide bookmarks, other tabs and extensions; zoom the page so text is readable on a phone screen.

**iPhone**
- Run the app from Xcode on the recording day (free signing expires after about 7 days). Settings → **Private**.
- **Personal Voice** recorded and allowed (Voicebridge asks once).
- **Calendar** on, with a test event *"Appointment with Dr. Rao"*, Thursday 3 pm, City Hospital. **People to text:** Meena, with a test number. **No real personal data on screen.**
- **Rehearse the Listen line** two or three times; the on-device answer varies.
- Record each iPhone moment as its own short clip (Control Center → Screen Recording; microphone **on** only for the Listen clip).
- Do Not Disturb on; volume up; ring switch on.

## Editing

- Cut or speed up every wait: answers should *appear* fast; keep the badge in view.
- Short captions per scene: *In this browser · Gemini Nano*, *On this iPhone · Apple's model*, *Cloud · Gemini, only when allowed*.
- In the iPhone segment, keep each cut 5–8 seconds; that is enough to read the result.
- **English captions** for the whole voice-over (YouTube auto-captions, then correct them).
- No copyrighted music; no third-party logos beyond the app's own screens.
- Check the final length is **under 3:00**.
- Upload to YouTube as **Public**, add the thumbnail (`docs/thumbnail/thumbnail-youtube.png`), then paste the link into Devpost.
