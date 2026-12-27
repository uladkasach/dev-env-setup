# F34 — newest is the restore's two rules, never a third

## .the fork

the restore picks a files subject's newest by `grove_backup_units_latest` and a chain subject's by `grove_backup_chain_segs` (the newest stamp whose base landed, ranked by stamp). retention ranked a chain by its last segment's put date, and the migration's keeper read `units_latest` alone, which skips every chain key.

- (a) retention, the keeper, and the proof call the restore's two functions for the newest; a baseless stamp is never newest and stays untagged until a based stamp follows it
- (b) one new rank for both kinds, and the restore moves onto it

## .taken: (a)

i001 asks that retention never expire what the restore lays. to call the restore's own functions makes that true by construction; a third rank, however careful, can drift from them (b rewrites the restore's read for no gain this route needs). a chain ranks by its stamp text, as the restore does; a wrong clock there is the restore's extant behavior, and retention mirrors it rather than disagree with it.

## .rework: clean

`snapshots_get` reads two extant functions; the keeper reads `units_listed` plus `chain_segs`.

## .confidence: 85%

## .where

`3.3.1.blueprint.product.yield.md`: terms (newest, keeper), `snapshots_get`, the migration, the proof, `chain-tagged-whole`, `migration-ready`.

## .verdict

open.
