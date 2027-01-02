# F36 — legacy is the migrate's alone

## .the fork

once the tag grant lands, the pass's plan treats an untagged snapshot as out of class, so its first pass would retag every superseded legacy snapshot (about 18,000 on the proof grove), the migrate would then overwrite them all with `migrate`, and a migrate cut short would leave legacy classed `day`, `week`, or `month` where the proof's untagged count cannot see it.

- (a) the pass classes only snapshots put on or after `retention_since` (the day the first tag landed); legacy stays untagged until the migrate tags it
- (b) the pass classes all; cap its tag calls; the proof counts any legacy without `migrate`

## .taken: (a), with (b)'s cap and count too

legacy is exactly the set the migration lets go (F2), so for the pass to class it is work the migrate undoes. (a) writes each tag once, keeps the first pass small, and leaves a cut-short migrate visible as untagged legacy. the cap and the "without migrate" count stay as a second net. `retention_since` is written once, never moved, so the line between the two sets never shifts.

## .rework: clean

one status field, one filter in `_plan_get`, one filter in the migrate's apply.

## .confidence: 80%

## .where

`3.3.1.blueprint.product.yield.md`: `_plan_get`, the status fields, the migration, the proof, `migration-ready`.

## .verdict

open.
