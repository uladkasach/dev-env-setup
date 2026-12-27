# F51 — the grain splits of whole-file operations, and the release A gaps, are a tracked follow-up

## .the fork
a lane of round i003 asks that each large operation the branch added (the pack, the chain step, the restore, the migrate, the recover) split into transformers, communicators, and a narrative orchestrator, and that each release A gap in the yield be delivered or tracked as a deferral.
- (a) split every large operation in this stone
- (b) split the sites this stone changed, and track the rest as a follow-up with the gaps named here

## .taken
(b). the sites this stone changed are split: `grove_backup_retention_snapshot_classes_get`, `grove_backup_move_fail_why_get`, `grove_backup_heaviest_units_get`, `grove_backup_migration_aside_line_get`, `grove_backup_versions_current_keys_get`, `grove_backup_key_class_get`, `grove_backup_file_slice`, and `backfill_subjects_get`. the rest is a split of about fifteen large operations, each with its own plays and a ripple to every caller; that is neither safe nor clean in one stone, so it rides as a follow-up dream.

the release A gaps, each a tracked deferral and none a blocker for release A:
- the `.bad` set-aside for a malformed retention record: the record is a cache, and a drift read rebuilds it, so a bad record costs one read
- a chain's days are not addressable in the recover or in `restore --day`: the newest chain restores whole; a chain's older days wait for a release that asks for them
- the recover takes no pass lock: it copies one version onto its own key, an idempotent write
- `retag-converges`, `chain-tagged-whole`, `tag-grant-absent`, and `clock-check` have no plays of their own: their claims sit in `step-labels`, `retention-journey`, and `drift-adopts`
- the ready ladder's retention rung has no play of its own: phase 12 reads it live on a grove

## .rework
clean for each: an extract, with its own play.

## .confidence
65%. a lane that reads the whole branch weighs the file as new, and the split is a real cost to the reader.

## .where
`.taken` files of r004, r005, r008 of round i003.

## .verdict
best-guess, open to the wisher.
