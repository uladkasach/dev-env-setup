# i016 — enforcement: one latest filter

entry: `inventory.of=invariant.case=i016-the-move-carries-the-latest-only.md`

## .kind

structural, by abstraction (one filter every copy reads through); plus a devtime proof

## .asserts

- the move's copy list is the output of `grove_backup_move_todo`, the one filter: no other path copies an old-lane snapshot
- a tree ranks by the stamp the bucket put on it, never its key text; a chain by its stamp, and only a chain whose base landed counts
- a bound chain with a later stamp owes naught; the same stamp is a chain cut short, and its absent segments are still copied

## .covers

- a subject with many daily snapshots, a chain with an older chain behind it, a key dated ahead, a newer chain with no base, a move cut mid-chain

## .code

`grove_backup_move_todo` in `grove.backup.operations.sh`

## .proof

the round-trip play: `move · only the latest of each subject is copied, once` and `move · the bound has those and no other`, plus the `latest ·` claims over a handmade list: a key dated ahead is not latest, a newer chain with no base is not latest, a chain cut short owes its rest, a later bound chain owes naught.
