# Understand mode — design (short)

**Why.** Most people with aphasia also find fast speech hard to follow. Speech therapists use
"Supported Conversation": the partner writes key words and points to pictures while talking. Voicebridge
so far only helped the user *speak*; this helps them *understand* the other person.

**What.** When the other person's line arrives (Listen, or typed into "What did they say?"), a card under
"They said" shows:
- 2–4 **key words** (who, what, when, where), each with a picture when one exists, else a large word card;
- the line as **one short, plain sentence** (every name, day, time and place kept; nothing added).

Instant replies work as before, below it.

**Pictures on demand.** A key word with no picture (built-in, My tiles, or drawn earlier) shows as a word
card at once. With Balanced or Best quality, Gemini draws it in the shared tile style in the background
(one at a time, at most 3 per line, words without digits only); it's kept on the device under `w-<word>`,
so next time it's instant and offline. Private: word card only. 429s fail quietly (word card stays).

**How.** One structured hybrid request `{simple, words}` with its own prompt (`understand_template`, in
Remote Config), same Private / Balanced / Best quality routing as suggestions. Shared pure logic in both
cores (tested against shared/vectors.json): `buildUnderstandPrompt`, `cleanKeyWords`, `matchTile`,
`wordTileId`, `canDraw`. Settings: "Help me understand" (on by default). Eval: `"style": "understand"`
items scored by whether every must-have word appears in the key words.

**Non-goals.** No per-word speech, no new board group for drawn words, no Android.

**Approaches considered.** (a) Ask the reply model for key words too — one call, but it would change the
tuned reply prompt and its scores. (b) Separate small request — chosen: replies stay unchanged. (c) Key
words by plain text rules (no AI) — fast, but can't simplify and picks filler words.
