# F23 — a cold tree's chain rides the bucket, not the cold file

## .the fork

each tree has two subjects: the tree unit, and its chain unit `<tree unit>/actors` (the clones' conversations in `.agent/.actors`, `ops:2200-2226`). the tree unit carries no untracked or ignored path under `.agent/.actors` by design (`ops:98`), so the cold file alone loses the conversations once cold removes the dir. the vision's render says cold packs "the unit, and its chain". two ways to keep the chain:

- **a. pack the chain onto the box too**: a second local file beside the cold file, or the chain dir merged into the cold file
- **b. make the bucket's chain current before the dir goes**: run the chain step on the tree's chain unit, head-read its newest segment, record the chain stamp in the ledger; the rethaw lays the chain from the bucket by the restore lay

## .taken, why

b. the chain already lives in the bucket as segments; the pass puts them every run. a local chain copy would be a second chain format with its own lay, and a chain merged into the cold file breaks "the cold file IS the unit" (one sha, one artifact, the pass skips it). b reuses `grove_backup_chain_step` and the restore lay unchanged.

## .rework, why clean

the choice lives in the cold step and one rethaw line. a switch to a local chain file adds a file and a lay branch, and touches no caller.

## .confidence, why 80%

the cost of b: a cold freeze now needs the bucket reachable, where the vision framed cold as box-local. a freeze with no reach refuses (✋, the dir stays), which is safe but may surprise a human on a box with no network. the wisher may prefer a local chain file so cold works offline.

## .where

`3.3.1.blueprint.product.yield.md`, the freeze family: the cold step, the rethaw, and `git-tree-freeze-guards`.
