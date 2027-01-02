# F10 — the move carries the latest only; infra expires the old lane

## .the fork

the move can copy all of an old lane's history, or only the newest of each subject. the wisher
wants the s3 bill cut; a copy of all history doubles the bytes until the old lane is purged.

## .taken: latest only [i016]

- per subject: the newest tree snapshot, and the newest chain with every segment
- older history stays in the old lane, not copied; infra expires the old lane [a004, amended]
- a grove cannot delete past recovery [i006], so the expiry is infra's, by lifecycle
- i002 (retention keeps the newest of each period) stands for the bound from release on; the move
  restarts each subject's history at its latest. backups are in beta [S4]

## .rework: clean

widen `grove_backup_move_todo` to keep every snapshot; one function, one claim set.

## .confidence: 80%

why short of 93: whether the wisher wants the older daily history of a live subject kept for the
14-day window. if so, the move keeps the newest 14 days of each subject: a widened filter.

## .where

- `src/grove.provision/5.devtools/5.27.backup/grove.backup.operations.sh` (`grove_backup_move_todo`)
- `.play/permanent/prove.grove-backup-round-trip.play.sh` (the move claims)
- `constraints/inventory.of=invariant.case=i016-the-move-carries-the-latest-only.md`

## .verdict

accepted by the wisher (S5 asked for the latest only). infra sets the expiry of the old lane.
