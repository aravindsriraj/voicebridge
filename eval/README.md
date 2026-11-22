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

## Pending

- iOS on-device (Task 4).
