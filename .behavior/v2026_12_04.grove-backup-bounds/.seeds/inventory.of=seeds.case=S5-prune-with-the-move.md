# S5 — prune the old backups with the move

## .said

can we go ahead and prune some of the old redundant backups of the groves as part of the move too? i.e., we really only need the latest bulked snapshots. cause right now we are spending like $2/day on s3 from these inefficient backups and it is crazy

## .settled

the move copies only the latest of each subject: the newest tree snapshot and the newest chain, whole. the older history in the old lane is redundant and is not copied. infra expires the old lane after the move; a grove cannot delete past recovery [i006]. a copy of all history would double the bytes the move exists to cut.

## .landed

| where | what |
|---|---|
| F10 | latest-only move; infra expires the old lane after it |
| `grove_backup_move_todo` | selects the newest tree snapshot and newest chain per subject |
