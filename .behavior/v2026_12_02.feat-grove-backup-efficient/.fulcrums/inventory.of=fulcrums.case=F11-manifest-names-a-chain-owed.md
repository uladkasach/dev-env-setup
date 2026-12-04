# F11 — a manifest names whether its tree owes a chain

## .the fork

a v3 tree unit's restore looks for its chain. where none is found, the restore can read that as fine (some trees have no conversation), or as short (a chain lost). with no other fact, the two cannot be told apart.

## .taken, why

the tree's manifest carries `chain: true|false`: true where an untracked file sits under `.agent/.actors` at pack time. the restore owes a chain only where the manifest says so, so a lost chain stays a loud ✗ and a tree with none reads clean.

## .rework

clean. one manifest field, one read in the restore. a manifest with no field (an older v3) reads as owed, the safe side.

## .confidence, why not higher

90%. the field records a fact at pack time; a chain dir that gains its first file between the pack and the chain step reads as owed with no chain only until the next pass.

## .where

`grove.backup.operations.sh` (`grove_backup_tree_owes_chain`, the manifest) · `grove.backup.restore.sh` (`restore_tree_chain`)
