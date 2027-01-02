# i011 — enforcement: a copy within the bucket, under the same subject and day

entry: `inventory.of=invariant.case=i011-a-moved-snapshot-keeps-its-day-and-content.md`

## .kind

structural, by abstraction; plus a devtime proof

## .asserts

- the target address is the old address with `bound=inside/` set after `grove=<g>/`: the same subject path, the same `date=`
- the copy happens inside the bucket and carries the object's metadata, `sha256` included, so content and fingerprint cannot change
- a local mark that named the old address still vouches for its subject, so the next pass puts naught

## .covers

- a dated subject keeps its day
- the pass after the move skips an unchanged subject
- a proposal accepted keeps the sender's day (D4 reuses the copy)

## .code

`grove_backup_move_into_bound` and `grove_backup_s3_copy` in `grove.backup.operations.sh`

## .proof

the round-trip play: `move · each twin keeps its day, its bytes, and its sha`, `move · a mark that named the old address still vouches: naught is packed`, and `move · and naught is put`.
