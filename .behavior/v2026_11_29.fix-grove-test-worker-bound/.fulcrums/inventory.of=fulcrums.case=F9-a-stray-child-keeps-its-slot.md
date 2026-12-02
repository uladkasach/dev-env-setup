# F9 — a stray child keeps its slot forever: how the slot frees

- fork: a slot is a scope name, and a scope lives while any process lives in it. measured live: a crew test's SSM port-forward detached (ppid 1), outlived its jest, and kept `test-slot0` for 44m+, so the box ran on one slot. how should a slot free?
  - (a) busy = a jest run lives in one of the slot's scopes; a scope left only to strays keeps them, and the slot moves to its next generation name (`test-slot0-g1`, …)
  - (b) at jest's exit, the preload moves every process still in its scope to a capped `test-stray.slice`, so the scope empties; no help on a SIGKILL
  - (c) both
- taken: **(a) alone.** the director left the call to the driver (seed S9; (c) was acceptable)
  - (a) is the correctness fix, and alone covers a SIGKILL, since it reads who lives in the scope, not how the run ended
  - a stray stays in its old scope inside `test.slice`: still under the 16G cap, which is where a leaked tunnel belongs
  - (b) adds a systemd call at every jest exit for tidiness only: more failure surface in the one file every node loads
- the race it guards: a scope with NO process reads as busy, not stray-only — a run may have just taken it before the manager moved its pid in
- rework: dirty, now paid — the preload's busy test, the wait lines (they name the jest run's scope, not the first pid), the fix line
- confidence: 80% — `GENERATION_MAX = 20` names per slot is a guess; past it the run stops 💥 with the count, never queues silently
- proof: `prove.testbound-strays-free-their-slot` — 5 claims ✔ on the checkout preload; with the stray check reverted, the 2 slot claims go red with the live symptom (`both slots busy … its run just ended`)
- where: `testbound.preload.cjs` `isScopeLeftToStrays`, `setSlotTaken`
- verdict: settled by the driver (a) — the re-apply goes back to the director's gate
