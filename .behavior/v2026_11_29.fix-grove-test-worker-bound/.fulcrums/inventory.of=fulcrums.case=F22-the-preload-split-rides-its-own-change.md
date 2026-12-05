# F22 — the preload's gate-and-bind split rides its own change

- fork: split `testbound.preload.cjs` into a gate every node parses and a bind module only jest loads, in this route; or defer it
- taken: defer it, caught as `.dream/v2026_12_02.refactor.testbound-preload-gate-apart-from-its-bind.md`
- why:
  - the split is a second artifact through the upsert, the verify, the parse gate, the snaps, and five plays. that is a rework of the one file every node on the box loads, past the diff a review round answers
  - the harms the split would cut are already cut another way: a syntax slip is refused by the parse gate before any file lands, and a non-jest node pays ~4ms per start (spares play, `q2`)
- rework: dirty — callers (the upsert's five writes, the verify, the plays' copies of the preload) harden against one file
- confidence: 80%. low because the unit-test seam it buys is real, and every later round that touches the preload pays the end-to-end cost instead
- where: `1.6.8.testbound/testbound.preload.cjs`; raised as i004 r11 blocker.2 and i005 r11 nitpick.4
