# i011 — enforcement: a copy within the bucket, under the same subject and day

entry: `inventory.of=invariant.case=i011-a-moved-snapshot-keeps-its-day-and-content.md`

## .kind

structural, by abstraction; plus a devtime proof

## .asserts

- the target address is the old address with `bound=inside/` set after `grove=<g>/`: the same subject path, the same `date=`, the same `chain=` and `seg=`
- the copy happens inside the bucket and carries the object's metadata, `sha256` included, so content and fingerprint cannot change
- the local chain marks are pointed at the new chain addresses in the same step, so the next pass continues the chain

## .covers

- a dated subject keeps its day
- the pass after the move skips an unchanged subject
- a chain continues where it stopped
- a proposal accepted keeps the sender's day (D4 reuses the copy)

## .code

planned: the copy operation and the chain mark rewrite in `grove.backup.operations.sh`

## .proof

planned: `[i011] a moved subject keeps its day and fingerprint, and the next pass puts naught` — the round-trip play moves, reads each copy's key and `sha256`, runs a pass; red if a day or fingerprint differs or the pass puts.
