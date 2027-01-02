# i016 — enforcement: one latest filter

entry: `inventory.of=invariant.case=i016-the-move-carries-the-latest-only.md`

## .kind

structural, by abstraction (one filter every copy reads through); plus a devtime proof

## .asserts

- the move's copy list is the output of `grove_backup_move_todo`, the one filter: no other path copies an old-lane snapshot
- a snapshot ranks by the stamp the bucket put on it, never its key text
- a subject with a snapshot in the bound owes naught
- a segment of a chain is no snapshot: the filter passes over its key

## .covers

- a subject with many daily snapshots, a key dated ahead, a subject the bound has already, a move cut midway, a chain in the old lane

## .code

`grove_backup_move_todo` in `grove.backup.operations.sh`

## .proof

the round-trip play: `move · only the latest of each subject is copied, once`, `move · the bound has those and no other`, `move · a conversation left as a chain is not copied: the tree's own pass put it whole`, and `cut move · it copies the rest, and only the rest`; plus `latest · a tree ranks by the stamp the bucket put, not the date its key names`, over a handmade list.
