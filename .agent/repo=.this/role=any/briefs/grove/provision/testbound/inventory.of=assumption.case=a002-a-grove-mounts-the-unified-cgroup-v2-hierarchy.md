# a002 — a grove mounts the unified cgroup v2 hierarchy

## .claim

a grove mounts cgroup v2 alone at `/sys/fs/cgroup`, and its user manager owns a delegated
subtree (`user@<uid>.service`) where it can start a slice and scopes.

## .about

the grove's os image and its kernel line; this bundle never mounts a hierarchy

## .why not converted

the hierarchy is fixed at boot by the kernel line. a per-seat apply with no sudo cannot
change it.

## .evidence

| evidence | strength | source |
|---|---|---|
| the grove's verify read `cgroup2fs` at the cgroup root, 2026-12-02 | a runtime monitor | `rhx grove.provision --what 1.6.8.testbound --mode plan` |
| ubuntu 21.10 and later, and debian 11 and later, boot unified by default | vendor default | each release's systemd build |
| a v1-shaped `/proc/self/cgroup` starts the run pinned and says why | a test of the fallback | `prove.testbound-queues-turn-no-test-red`, claim 6e |

## .blast radius

no scope can cap a run: each jest run starts pinned to a slot's cores, its memory
uncapped. the slot count is read from the cgroup tree, so no run is counted, and two
runs can land on one slot.

## .on break

| break | required response |
|---|---|
| the cgroup root is not `cgroup2fs` | surfaced at the next plan or apply: the verify fails and cites `[a002]` |
| a run starts on such a box | absorbed: it starts pinned, outside test.slice, and says why on stderr |

## .feeds

- `i002-the-jest-runs-share-one-ram-cap`
- `i003-each-run-takes-a-slot-and-no-run-waits`

## .review by

2027-06-01
