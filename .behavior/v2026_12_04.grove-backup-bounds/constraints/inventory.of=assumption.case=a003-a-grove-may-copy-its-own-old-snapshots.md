# a003 — a grove may copy its own old snapshots

## .claim

a grove's own seat may read its snapshots at their old addresses and write copies of them into its own inside bound, within the bucket, with no download.

## .about

ahbode/infrastructure — the per-grove grant

## .why not converted

the grant is infra's. a copy within the bucket needs a read of the source and a write of the target under one identity; only the grant decides both.

## .evidence

| evidence | strength | source |
|---|---|---|
| the grove reads its old keys today (restore) | a test against the real dependency | the round-trip play |
| the handoff lets a grove write its own `bound=inside/` | their contract (prose) | the handoff, D1 |
| a copy from old to bound lands on the hetzner grove, its sha equal to its source | a test against the real dependency | 2026-12-24, `prove.backup-copy-live`. the 342 copies that failed before it were this repo's own defect (a source url-encoded twice), never the grant |

## .blast radius

the move cannot run: no subject reaches the bound by copy, so each subject re-uploads whole on its next put.

## .on break

| break | required response |
|---|---|
| the copy is refused | surfaced: the pass names the subject and the refused key; absorbed for restore: a subject not yet copied still restores from its old address (i010) |
| the read of the old address is refused | surfaced: the restore names the subject as out of reach, never skips it in silence |

## .feeds

- `i010-a-subject-stays-restorable-across-the-move`
- `i011-a-moved-snapshot-keeps-its-day-and-content`

## .review by

2027-03-01
