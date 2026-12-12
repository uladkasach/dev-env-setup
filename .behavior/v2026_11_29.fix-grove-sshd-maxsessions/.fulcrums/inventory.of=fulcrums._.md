# inventory.of=fulcrums

| case | title | rework | status | confidence |
|---|---|---|---|---|
| F1 | this repo's `2.3.ssh` writes its own capacity drop-in; infra's auth drop-in is untouched | clean | best-guessed | 80% |
| F2 | `MaxStartups 64:30:128` | clean | best-guessed | 60% |
| F3 | the drop-in sorts ahead of infra's (`00-grove-capacity.conf`) | clean | best-guessed | 75% |
| F4 | `git.grove.sshd.caps` is absent on every reachable main; the route authors a thin read skill if it is still absent at execution | clean | best-guessed | 70% |
| F5 | old masters: every verify counts connections born before the drop-in and warns with the close; the bundle never reaches the client | clean | best-guessed | 80% |
| F6 | camper seat: declared value read, effective value 🌙 (no `sshd -T` without root) | clean | best-guessed | 85% |
| F8 | the drop-in lives in a peer bundle `2.10.sshd`, dispatched right after `2.3.ssh`; phases read `GROVE_SSHD_DIR` and `GROVE_SSHD_BIN` overrides for a play | clean | best-guessed | 80% |
| F9 | a local grove declines the whole bundle: it has no ssh server by invariant, so no `sshd` to test with | clean | best-guessed | 75% |
| F10 | the approved vision stays as approved; its three overtaken lines are corrected in F3, F8, and the 5.1 yield | clean | best-guessed | 70% |
| F11 | the bundle's files keep the runtime's shape: operations in phase files or `_.sh`, a verify exits 1, the play's checks stay one-line `eval` | clean | best-guessed | 80% |
| F7 | plan and proof need no ask; the live apply to `<grove>` waits for the wisher's go | clean | ruled (b) by the director: go is the director's, on the plan text + case=5 proof; go given 2026-11-30 for one order of four gates | 70% |
| F12 | gate 2 passes before the apply when the ground plan's declarer list reads `none`, with claim 2 at 10 per seat; the apply's own verify is a second check | clean | best-guessed, put to the director | 70% |
