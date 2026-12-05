# a001 — every crew on a grove runs as one uid

## .claim

every crew on a grove runs its jest as the one uid of the camp seat.

## .about

the grove's provisioner and the crew boot — they pick the uid a crew runs as; this
bundle never does

## .why not converted

each uid's user manager keeps its own `test.slice` and its own slots, on the same core
blocks. a box-wide bound across uids needs a system slice and a lock dir all uids
share, and both need root. the bundle is a per-seat apply with no sudo, so it cannot
make a second uid share this uid's slots; it can only see one.

## .evidence

| evidence | strength | source |
|---|---|---|
| crew worktrees on a grove sit under the one camp home | belief, from the layout | `rhx testbound.slots.get` on a grove: every scope's cwd sits under one home |
| the grove's verify read no other uid with a live `test.slice`, 2026-12-02 | a runtime monitor | `rhx grove.provision --what 1.6.8.testbound --mode plan` |
| a fake cgroup tree with a second uid's `test.slice` is named | a test of the monitor | `prove.testbound-verify-names-slice-drift`, the claims that cite `[a001]` |

## .blast radius

two uids' runs stack on one core block, so a slot carries two runs' workers. the ram
cap counts once per uid: two uids reach 32G before a kill, and the seats page again —
the failure the bound exists to stop.

## .on break

| break | required response |
|---|---|
| a second uid runs jest under its own live `test.slice` | surfaced at the next plan or apply on either uid: the verify fails, names the uid, and cites `[a001]` |
| a second uid runs jest with no bound | not seen by this uid: its runs sit outside this uid's slots and caps. the seats' own `claude.slice` and the box's swap watch are the only signal |

## .feeds

- `i002-the-jest-runs-share-one-ram-cap`
- `i003-each-run-takes-a-slot-and-no-run-waits`

## .review by

2027-06-01
