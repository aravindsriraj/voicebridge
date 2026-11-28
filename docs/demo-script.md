# Demo video script — about 2:20 (hard limit 3:00)

**Plan:** the web app carries the story (it's what judges can try straight away), then one fast iPhone segment shows the same features running on Apple's on-device model, plus what only the iPhone does. Both platforms are seen working, because both are submitted.

**Goal:** in under three minutes a judge should see (1) a real problem and who has it, (2) both platforms working **on the device**, (3) the hybrid switch to Gemini in the cloud and why, and (4) proof that it works.

**The story:** Ravi had a stroke. He can still spell but types slowly, and fast speech is hard for him to follow. Meena (his wife) talks with him.

**Format:** Chrome on a laptop for the web scenes; iPhone screen recordings for the iPhone segment; a short real scene at the start (Ravi typing, Meena waiting). The voice-over is about 150 words (≈ 70 seconds spoken), so the app gets most of the screen time, and there are 40 seconds of slack under the 3:00 limit. Speed up any wait in editing and keep the badge visible.

---

## Script

| Time | On screen | Voice-over |
|---|---|---|
| **0:00–0:15** | **The problem.** Meena asks *"How was the appointment?"* Ravi types with one finger, one letter at a time. Meena turns away; his half-typed sentence stays on screen. Caption: **Speech ≈ 150 words/min · typing to talk ≈ 10** (small: *Waller et al., CACM 2025*). | "We talk at about 150 words a minute. People who type to speak, after a stroke or with ALS, manage about ten. And fast speech can be hard to follow." |
| **0:15–0:28** | **Letters → sentence (web).** Badge **In this browser**. Type `ok bt tird` → three sentences → click *"It was okay, but I'm tired."* → spoken, words light up. | "Voicebridge turns a few letters into the sentence he means, with Gemini Nano, right in Chrome." |
| **0:28–0:46** | **Help me understand + replies (web).** *What did they say?*: `The nurse will come tomorrow morning, then we'll take a taxi to the hospital` → **nurse · tomorrow · morning · hospital** with pictures, a plain sentence, and replies → click one. | "When someone speaks, it shows the key words with pictures, in plain words, and offers replies before he types." |
| **0:46–0:56** | **Pictures (web).** **Pictures** → **pain**, **doctor** → sentences; **Urgent** switches on by itself. | "Can't spell? Tap pictures. It even spots what's urgent." |
| **0:56–1:10** | **Your own picture (web).** Settings → **Balanced**. My tiles → **+** → dog photo → `Bruno` → **Make picture** → Bruno in the same style. | "Gemini in the cloud draws his own world once. Then it lives on his device." |
| **1:10–1:36** | **iPhone.** Badge **On this iPhone**. Quick cuts (5–6 s each): `ok bt tird` spoken in **Ravi's Personal Voice** · **Listen** → Meena's line → the key-word card · `whn s my apt` → his real appointment · `tell mna tired` → Messages, ready to send. | "The same features run on iPhone with Apple's on-device model. Plus his own voice, his calendar, and texts to Meena." |
| **1:36–1:54** | **Hybrid, his choice (web).** Settings: **Private / Balanced / Best quality** → pick **Best quality** → badge flips to **Cloud**. Overlay: `HybridModel(primary: SystemLanguageModel, secondary: gemini)` · `InferenceMode.PREFER_ON_DEVICE`. | "All through Firebase AI Logic's hybrid SDK. Private stays on the device; Best quality puts Gemini first. He chooses." |
| **1:54–2:10** | **Proof.** Card: held-out typing **75% Nano · 60% iPhone · 80% Gemini** · Help me understand **10/12 · 9/12 · 11/12** · *iOS 27 drop fixed through Remote Config*. | "We measured it on both platforms, and when an iOS update changed Apple's model, we fixed it through Remote Config." |
| **2:10–2:20** | **Close.** Ravi's Personal Voice: *"Thank you for today."* Meena smiles. End card: **Voicebridge** · voicebridge-hybrid.web.app · github.com/aravindsriraj/voicebridge. | "Voicebridge. A faster, private voice." |

**Judging criteria, where they're covered:** *Technological implementation*: 0:15, 0:28, 0:56, 1:10, 1:36 (on-device on both platforms, hybrid both ways). *Design*: every scene. *Potential impact*: 0:00 (the speed gap, with a source), 0:28, 0:46. *Quality of the idea*: 0:28 (help understanding, not only speaking), 0:56 (your own pictures). *Proof*: 1:54.

---

## Before recording

**Chrome (web)**
- https://voicebridge-hybrid.web.app on a laptop with Gemini Nano ready (badge **In this browser**). Settings → **Private** for every scene except **Make picture**.
- Settings → About you: name *Ravi*, people *Meena (wife), Anu (daughter)*.
- Run each line once before recording (the appointment question, `ok bt tird`, the nurse line, pain · doctor), so the model is warm and answers fast. If a line gives weak key words, re-run it; known good: the nurse/taxi/hospital line.
- Have the dog photo on the laptop. Gemini's image model is sometimes busy: make a **Bruno** tile once beforehand. If **Make picture** fails during recording, retry after a minute, or use the earlier take.
- Delete any old Bruno tile before the take (the × on the tile), so it's made fresh on camera.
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
