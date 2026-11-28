# Demo video script (target 2:50, hard limit 3:00)

Record on the iPhone 16 Pro (screen recording + a second camera on the conversation) and Chrome on the Mac.
Re-run the iOS app from Xcode the same day: free signing expires after ~7 days.

**Before recording (iPhone):**
- Settings → About you: name *Ravi*, people *Meena (wife), Anu (daughter)*.
- Settings → Calendar on (a test event "Appointment with Dr. Rao", Thursday 3 pm, City Hospital).
- People to text → add Meena (a phone you can show receiving the text).
- Personal Voice recorded and allowed (or skip that shot).
- Cloud suggestions **off** for the on-device shots; **on** only for the Make picture shot.
- Make a personal tile ahead of time as a fallback (Gemini image generation is rate-limited): "Bruno" from a photo of a dog or toy.
- Type `bd` → pick "Bruno, down!" once, so "sounds like you" has learned it.
- A printed café menu with *Masala dosa*.

| Time | Show | Say (voice-over, short) |
|---|---|---|
| 0:00 | Someone typing letter by letter on a phone, slowly; the other person waiting | "People who can't speak type every letter. Conversations don't wait." |
| 0:10 | Voicebridge, badge **On this iPhone**. Type `ok bt tird` → three sentences stream in → tap → spoken in **Ravi's Personal Voice**, read-along | "A few letters become the sentence you mean — on the phone, in your own voice." |
| 0:28 | **Instant replies.** Listen on; partner: "Do you want tea or coffee?" → *Reply to* tiles before typing → tap "Tea, please." | "It hears the other person and offers answers before a letter is typed." |
| 0:38 | **Help me understand.** Partner: "Your appointment with the physio moved to Thursday at three, Meena will drive you." → card: **physio** (picture) · **Thursday** · **3 pm** · **Meena** · "Your physio moved to Thursday at 3." | "Most people with aphasia also struggle to follow fast speech. It shows the key words, with pictures, in plain words — on the phone." |
| 0:53 | **Pictures.** Switch to Pictures → tap **me · drink** → "I need a drink." → tap | "Can't spell? Tap pictures. Two taps, a whole sentence — still on the phone." |
| 1:08 | **Your own tile.** My tiles → + → photo of the dog → "Bruno" → **Make picture** (cloud) → Bruno appears in the same style. Then Airplane mode → **Bruno · outside** → "Bruno is outside." | "Gemini draws your own world once, in the cloud. After that it lives on the phone, and works offline." |
| 1:35 | **Look.** Camera → menu → chip "Read on this iPhone" → `msla dsa pls` → "I need the Masala dosa, please." | "Point the camera at a menu; the suggestions know what's in front of you." |
| 1:50 | **Calendar + carer.** `apt` → the real appointment time; `tell mna tired` → Messages → Send; Meena's phone buzzes | "Real times from your calendar. Four keystrokes to reach someone who isn't in the room — you always press Send." |
| 2:08 | Chrome: badge **In this browser** (Gemini Nano) → Pictures → **pain · doctor** → Urgent switches on by itself | "Same app on the web, with Gemini Nano. When it's serious, it says so." |
| 2:20 | Settings → **Best quality (cloud first)**; code split: `HybridModel(primary: SystemLanguageModel…)` / `PREFER_ON_DEVICE` and `PREFER_IN_CLOUD`, `@Generable`, image generation | "One Firebase AI Logic hybrid SDK: on-device first, cloud first when you choose quality — structured output, streaming, images in and out." |
| 2:35 | eval/README: iOS 27 drop 80% → 28%, back to 60% held-out | "When an iOS update changed Apple's model, we measured it, retuned it, and shipped most of the fix through Remote Config." |
| 2:45 | Ravi's line spoken: "Thank you for today." | "Voicebridge. A faster, private voice." |

Checklist: English captions on; no personal data on screen (test calendar, test contact); under 3:00;
upload to YouTube as **Public** (the rules say *publicly visible*).
