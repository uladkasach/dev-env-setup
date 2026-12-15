# inventory.of=invariant — subdomain=backup, bounds and transfer

## .axes

- `case` = `i$nnn-$slug` — each invariant of a grove's bound, its move into the bound, and a crew transfer
- ids continue the repo-wide `subdomain=backup` sequence (i001 to i007 live in `.agent/repo=.this/role=any/briefs/domain/subdomain=backup/`)

## .notation

each entry's `.formal` reads in these terms:

| symbol | means |
|---|---|
| `G` | the groves; `g, h ∈ G` |
| `U(g)` | the subjects of grove `g` (a tree, a home dir, a conversation chain) |
| `S(u)` | the snapshots of subject `u`; `newest(u) ∈ S(u)` |
| `In(g)` | the addresses in `g`'s own bound |
| `Old(g)` | the addresses `g` wrote before the bound |
| `Intake(g)` | the addresses in `g`'s intake |
| `P(g)` | the proposals that wait in `Intake(g)` |
| `at(s, t)` | the addresses at which snapshot `s` exists at time `t` |
| `sees(r, g)` | the snapshots of grove `g` that reader `r` can read |
| `day(s)`, `sha(s)` | the day a snapshot was taken; its content fingerprint |
| `put(g, a)` | grove `g` writes an object at address `a` |
| `runs(c, t)` | the groves on which crew `c` runs at time `t` |

## .census

9 invariants · i004 kept as is: the bound is where each address lives from release on

## .index

| case | governs |
|---|---|
| i008-a-grove-writes-only-its-own-bound | grove.backup.snapshot |
| i009-a-proposal-is-never-a-subject | grove.backup.proposal, grove.backup.subject |
| i010-a-subject-stays-restorable-across-the-move | grove.backup.subject, grove.backup.snapshot |
| i011-a-moved-snapshot-keeps-its-day-and-content | grove.backup.snapshot |
| i012-the-move-converges | grove.backup.snapshot |
| i013-a-read-names-the-edge-of-its-reach | grove.backup.subject |
| i014-a-proposal-lands-once | grove.backup.proposal |
| i015-a-crew-runs-on-one-grove | grove.crew |
| i016-the-move-carries-the-latest-only | grove.backup.snapshot |