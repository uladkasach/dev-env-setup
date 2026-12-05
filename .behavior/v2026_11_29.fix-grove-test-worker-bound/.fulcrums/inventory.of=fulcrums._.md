# fulcrums — fix-grove-test-worker-bound

| case | title | rework | status | confidence |
|---|---|---|---|---|
| F1 | 4 cores per slot gives 3 workers, not 4 | clean | ruled: kept | 80% |
| F2 | the bind is a NODE_OPTIONS preload, not a PATH wrapper | dirty | ruled: kept, under a bound | 75% |
| F3 | the bound applies on a laptop too | clean | ruled: (b) — groves only, an approved nurture divergence | 70% |
| F4 | which bundle owns the NODE_OPTIONS line in ~/.zshenv | clean | best-guessed | 65% |
| F5 | a slot is a named transient scope, not a lockfile | clean | best-guessed | 80% |
| F6 | the wait is bounded at 5m, then refuses | clean | superseded by F10 | 70% |
| F7 | blocks of logical cpus, or of whole physical cores | clean | ruled: kept — logical | 60% |
| F8 | the first apply's two planned shell ✋ are the approved midpoint, not a stop | clean | ruled: sound | 85% |
| F9 | a stray child keeps its slot forever: how the slot frees | dirty | settled: (a) alone | 80% |
| F10 | a run past every slot: wait, more slots, or run at once | clean | settled: run at once, shared, in test.slice; worker count ruled accepted | 85% |
| F11 | the undo is an opt-out the bundle converges to; its apply is human only | clean | ruled: kept | 60% |
| F12 | a run no manager answers starts pinned, memory uncapped | clean | ruled: kept | 80% |
| F13 | a single-arg procedure reads its one arg bare | clean | ruled: kept (director review, clean rework) | 75% |
| F14 | a bundle's `_.sh` keeps its shared operations, named as its siblings name theirs | clean | ruled: kept (director review, clean rework) | 70% |
| F15 | a play's sleeps order its starts; its time bounds sit far from the reads | clean | ruled: kept (director review, clean rework) | 70% |
| F16 | the node shim exits 127 under a ✋ header | clean | ruled: kept (director review, clean rework) | 80% |
| F17 | the post-apply play takes the live slots for ~20s, by the director's go | clean | ruled: kept (director review, clean rework) | 75% |
| F18 | the opt-out guard stops an unasked apply, never a deliberate one | clean | ruled: kept | 75% |
| F19 | a play's claim line takes its claim, then its why lines, in order | clean | ruled: kept (director review, clean rework) | 70% |
| F20 | a play's claim keeps its regex beside the assertion that reads it | clean | ruled: kept (director review, clean rework) | 70% |
| F21 | the preload renderer reads its tracked asset; the upsert names a checkout gap first | clean | ruled: kept (director review, clean rework) | 75% |
| F22 | the preload's gate-and-bind split rides its own change | dirty | best-guessed, deferred | 80% |
| F23 | one uid per grove is assumed (`a001`) and watched, not enforced box-wide | clean | best-guessed | 85% |
| F24 | the oom line counts the other runs by the slot table's scopes | clean | best-guessed | 80% |
| F25 | the preload's lines ride stderr, beside jest's own | clean | ruled: kept (director review, clean rework) | 80% |
| F26 | the sessionless door is proven by its cause, not by its transport | clean | ruled: kept (director review, clean rework) | 80% |
| F27 | a slow manager takes the pinned path, never a stop | clean | best-guessed; rides F12 | 80% |
| F28 | the opt-out guard reads a declaration, never a tty | clean | ruled: kept (director review, clean rework); refines F18 | 85% |
| F29 | the zshenv.d dir fallback in `_.sh` stays this round | clean | best-guessed; a dream names the fix | 80% |
| F30 | `slots.get`'s `processes: none` rides its snapped line, unsnapped | clean | ruled: kept (director review, clean rework) | 75% |
| F31 | a slot marker the run cannot prove is refused, not ridden | clean | ruled: kept (director review, clean rework) | 80% |
| F32 | the live play skips its spread claims under crew load; private slots ask them | clean | ruled: kept (director review, clean rework) | 75% |
