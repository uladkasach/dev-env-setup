# F2 — the migration keeps only the last usable snapshot

## .the fork

- (a) per subject, keep the newest snapshot a restore would lay; let every older snapshot, both lanes, and every old version go
- (b) backfill the day/week/month classes onto the whole history, and let the windows trim it

## .taken, why

(a). the wisher scoped it so (S10). (b) keeps month snapshots of the old history forever, which the $1 a year bar (S11) cannot carry, and it tags thousands of old objects with no reader.

## .rework

clean: (b) is (a) plus a backfill pass; no step of (a) blocks it later, until infra's rule step 7 runs.

## .confidence, why low

90%. lossless here means lossless of the last usable snapshot, never of the history; the verify gate (step 5) is what makes that safe.

## .where

`1.vision.yield.md`, `.the migration`.

## .verdict

settled by S10.
