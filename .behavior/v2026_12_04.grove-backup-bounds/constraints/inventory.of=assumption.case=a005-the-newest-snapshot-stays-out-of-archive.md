# a005 — the newest snapshot stays out of archive

## .claim

a subject's newest snapshot is always younger than the bucket's archive age, so the grove can read and copy it with no thaw. a snapshot past the archive age is out of the grove's reach until an admin thaws it.

## .about

ahbode/infrastructure — the bucket lifecycle (archive after 90 days)

## .why not converted

the archive age is infra's. this repo keeps its side by a re-put of each live subject before 80 days; the gap to 90 is the margin.

## .evidence

| evidence | strength | source |
|---|---|---|
| the grant archives an object past 90 days | their contract (prose) | `grove.backup.operations.sh`, the refresh age note |
| the pass re-puts a live subject at 80 days | a test of our own | the refresh clamp |

## .blast radius

the move copies only what is in reach: older dated history stays at its old address. a subject whose box was off past 90 days has its newest snapshot archived, so the move cannot copy it.

## .on break

| break | required response |
|---|---|
| the newest snapshot is archived | surfaced: the move names the subject and that it awaits an admin thaw; the restore reports it as one that awaits a thaw (extant) |
| older history must survive the purge | surfaced to infra: the purge keeps or thaws it; this repo never moves it (a004) |

## .feeds

- `i010-a-subject-stays-restorable-across-the-move`

## .review by

2027-03-01
