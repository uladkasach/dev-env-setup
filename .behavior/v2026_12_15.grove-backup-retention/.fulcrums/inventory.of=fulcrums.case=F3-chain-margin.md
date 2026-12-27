# F3 — the chain margin on the day and week windows

## .the fork

- (a) each expiry window carries the chain span as margin: `ttl=day` at 7d + 21d, `ttl=week` at 28d + 21d
- (b) no margin; a superseded chain's base may expire before its last segment's window ends

## .taken, why

(a). the bucket counts expiry from each object's creation, so a chain's base ages ahead of its last segment, by up to the span (`GROVE_BACKUP_REFRESH_DAYS`, 21 per F5). without the margin, a day or week chain could lose its base while its segments live: a torn chain no restore can lay. `ttl=day` and `ttl=week` never transition (rule 4), so the margin costs `STANDARD` days, never an archive minimum.

## .rework

clean: two numbers in infra's rules.

## .confidence, why low

75%. the margin keeps a busy subject's chains in `STANDARD` up to 21 more days. a per-object window (from each segment's day, not the base's) would be tighter, but s3 counts from creation only; the 5.3 verification owes the measured live bytes.

## .where

`1.vision.yield.md`, `.a chain is kept whole`, `.the windows fit the storage classes`.

## .verdict

amended (S20): the margin rides a chain's objects alone, as their own tag values (`day.chain` 28, `week.chain` 52); a files snapshot's window is exact. two more rules and two more grant values, the cost the earlier call avoided.
