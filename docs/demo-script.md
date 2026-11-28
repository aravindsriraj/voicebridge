# Demo video script — 2:50 (hard limit 3:00)

**Goal:** in under three minutes a judge should see (1) a real problem and who has it, (2) both platforms working **on the device**, (3) the hybrid switch to Gemini in the cloud and why, and (4) proof that it works: our measured results.

**The story:** Ravi had a stroke. He can still spell but types slowly, and fast speech is hard for him to follow. Meena (his wife) talks with him. Every scene is one moment of their day.

**Format:** iPhone screen recording for most scenes, Chrome for the web scene, a few seconds of real hands at the start. The voice-over is about 270 words (≈ 2 minutes at a calm pace), which leaves room for Meena's line, the app speaking, and a beat of silence after each result. Speed up any wait in editing and keep the badge visible.

---

## Script

| Time | On screen | Voice-over |
|---|---|---|
| **0:00–0:12** | **Hook.** Close-up: a finger typing one letter at a time on a phone. Meena waits, then turns away. Title card: **Voicebridge**, *A faster, private voice*. | "After a stroke, Ravi can still spell, but every letter takes effort. By the time he's typed a sentence, the conversation has moved on." |
| **0:12–0:30** | **Letters → sentence (iPhone).** Badge **On this iPhone**. Type `ok bt tird` → three sentences stream in → tap *"It was okay, but I'm tired."* → spoken in **Ravi's Personal Voice**, words light up. Counter: *letters saved*. | "Voicebridge turns a few letters into the sentence he means. Apple's on-device model writes it, through Firebase AI Logic, and it speaks in his own recorded voice. Nothing left the phone." |
| **0:30–0:55** | **Help me understand + instant replies (iPhone).** Tap **Listen**. Meena (off camera): *"The nurse will come tomorrow morning, then we'll take a taxi to the hospital."* → card: **nurse · tomorrow · morning · hospital** with pictures, and one plain sentence. Below: replies already waiting → tap one. | "Talking is two-way. Many people with aphasia also struggle to follow fast speech. So Voicebridge listens, on the device, and shows the key words with pictures and one plain sentence, like a speech therapist would write down. And it offers replies before he types a letter." |
| **0:55–1:12** | **Pictures (iPhone).** Switch to **Pictures** → tap **pain · doctor** → *"I am in pain."* · *"I need to see a doctor."* → the **Urgent** tone switches on by itself → tap to speak. | "For people who can't spell, there are pictures. Two taps, a whole sentence, and it notices when something is urgent." |
| **1:12–1:32** | **Your own picture, then offline (iPhone).** My tiles → **+** → photo of the dog → `Bruno` → **Make picture** → Bruno appears in the same style. Swipe on **Airplane mode** → tap **Bruno · outside** → *"Bruno is outside."* | "Gemini in the cloud draws his own world once: his dog, his mug. After that, it lives on the phone and works offline." |
| **1:32–1:50** | **Real details (iPhone).** Camera → café menu → chip *Read on this iPhone* → type `msla dsa pls` → *"I need the Masala dosa, please."* Then type `whn s my apt` → *"Appointment with Dr. Rao, Thursday, 3:00 pm."* | "It reads a menu on the device, and knows his real appointment from his calendar. Real details come from real sources. It never makes them up." |
| **1:50–2:08** | **Web (Chrome on a laptop).** Badge **In this browser**. Type into *What did they say?*: *"Do you want tea or coffee?"* → tea and coffee pictures + replies. Then Pictures → **me · drink · tea**. | "The same app runs on the web, with Gemini Nano in Chrome, also through Firebase AI Logic. Same features, two platforms, both private by default." |
| **2:08–2:25** | **Privacy choice + hybrid.** Settings → *Where your sentences are made*: **Private / Balanced / Best quality**. Pick **Best quality** → type again → badge changes to **Cloud**. Quick overlay of two code lines: `HybridModel(primary: SystemLanguageModel, secondary: gemini)` and `InferenceMode.PREFER_ON_DEVICE`. | "Ravi chooses. Private stays on the device. Balanced falls back to Gemini when the device can't. Best quality puts Gemini first. One hybrid SDK, both directions, with App Check and Remote Config behind it." |
| **2:25–2:42** | **Proof.** Results card (from the README): held-out typing **60% iPhone · 75% Gemini Nano · 80% Gemini**; Help me understand **9/12 · 10/12 · 11/12**; *no invented names or times*. Then a single line: *iOS 27 changed Apple's model: 80% → 28%; retuned through Remote Config to 60%, Best quality 80%*. | "We measured everything. When an iOS update changed Apple's model and our scores dropped, we retuned the prompts and shipped most of the fix through Remote Config, without an app release." |
| **2:42–2:50** | **Close.** Ravi's Personal Voice says: *"Thank you for today."* Meena smiles. End card: **Voicebridge** · voicebridge-hybrid.web.app · github.com/aravindsriraj/voicebridge | "Voicebridge. A faster, private voice." |

**Judging criteria, where they're covered:** *Technological implementation*: 0:12, 0:30, 1:12, 1:50, 2:08 (on-device on both platforms, hybrid both ways, cloud only for what needs it). *Design*: every scene (one tap to speak, pictures, plain words, badge). *Potential impact*: 0:00, 0:30, 0:55 (stroke, aphasia, people who can't spell). *Quality of the idea*: 0:30 (help understanding, not only speaking) and 1:12 (your own pictures, offline). *Proof*: 2:25.

---

## Before recording

**iPhone**
- Run the app from Xcode on the recording day (free signing expires after about 7 days). Settings → *Where your sentences are made* → **Private** for every on-device scene; switch to **Balanced** just before **Make picture**, then back.
- Settings → About you: name *Ravi*, people *Meena (wife), Anu (daughter)*.
- **Personal Voice** recorded and allowed (or skip that line of voice-over).
- **Calendar** on, with a test event *"Appointment with Dr. Rao"*, Thursday 3 pm, City Hospital. **No real personal data on screen.**
- Have a dog photo ready. Gemini's image model is sometimes busy: make the **Bruno** tile once before recording, and in the video show it being made from that earlier attempt if a retry fails.
- A printed or on-screen café menu with *Masala dosa*.
- **Rehearse the Listen line** two or three times. The on-device model varies; if a line gives weak key words, use the one that worked. Known good lines: the nurse/taxi/hospital line above; *"Do you want soup or a sandwich for lunch?"*

**Chrome (web)**
- https://voicebridge-hybrid.web.app on a laptop with Gemini Nano ready (badge **In this browser**). Settings → **Private**.
- Type the tea/coffee line once before recording, so the model is warm and the answer is fast.

**Recording**
- iPhone: Control Center → Screen Recording (turn on the microphone only for Meena's line, or record her separately).
- Do Not Disturb on; hide notifications; full battery icon; clean home screen.
- Laptop: hide bookmarks and other tabs; zoom the browser so text is readable on a phone.

## Editing

- Cut or speed up every wait: suggestions should *appear* fast; keep the badge in view.
- Add short captions for each scene (*On this iPhone · Apple's model*, *In this browser · Gemini Nano*, *Cloud · Gemini, only when allowed*).
- **English captions** for the whole voice-over (YouTube auto-captions, then correct them).
- No copyrighted music; no third-party logos beyond the app's own screens.
- Check the final length is **under 3:00**.
- Upload to YouTube as **Public**, add the YouTube thumbnail (`docs/thumbnail/thumbnail-youtube.png`), then paste the link into Devpost.
