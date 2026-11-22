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

## Pending

- Web on-device (user's Chrome with Gemini Nano), cloud off and on.
- iOS on-device (Task 4).
