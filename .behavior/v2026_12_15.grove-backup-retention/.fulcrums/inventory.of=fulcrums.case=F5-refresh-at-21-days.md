# F5 — the refresh drops from 80 days to 21

## .the fork

- (a) `GROVE_BACKUP_REFRESH_DAYS` = 21: a live grove re-puts each quiet subject every 21 days, so every keeper is under 30 days old, in `STANDARD`, restored at once
- (b) keep 80: a live grove's quiet subjects reach `DEEP_ARCHIVE` at day 30 (rule 4), and their restore waits 12–48h on a thaw, past day 90 an admin's thaw

## .taken, why

(a). today a quiet subject at day 30-80 sits in `GLACIER_IR` and reads at once; (b) would make a live grove's restore slower than today's, a regression the wish never asked for. the same number caps a chain's span (`grove.backup.operations.sh:2315`), which also shrinks the F3 margin.

## .rework

clean: one constant.

## .confidence, why low

80%. the cost is a quiet subject's whole tar once per 21 days while the grove lives. a grove lives about a month, so about one extra put per quiet subject. not measured; the 5.3 verification owes it.

## .where

`1.vision.yield.md`, `.a quiet subject stays in reach while its grove lives`.

## .verdict

open.
