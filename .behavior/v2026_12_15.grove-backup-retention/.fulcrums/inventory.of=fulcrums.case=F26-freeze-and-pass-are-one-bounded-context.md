# F26 — the freeze and the pass are one bounded context: tree backup

## .the fork

the freeze family (`git.tree.backup`, `git.tree.freeze`, `freeze.get`, `rethaw`) calls functions in the backup bundle's `ops`, and the freeze ledger lives in `ops` where the pass reads it.

- (a) two bounded contexts: the freeze owns its ledger in its own file, and a shared contract carries the cold subjects to the pass
- (b) one bounded context, tree backup: a freeze is a tier of the backup's own subject (a tree); `git.tree.backup` IS the pass's step for one tree, and cold and deep ARE backup tiers (the cold file is the subject's unit; deep is its snapshot, tagged `frozen`). the ledger is that context's data, in `ops`, and the family reaches `ops` through a declared surface alone

## .taken: (b)

- the vision defines the pass as `git.tree.backup` over each tree; the freeze writes the very units and tags the pass reads. split them and the cold file, the `frozen` tag, and the ledger each sit on a seam, with two writers to keep in step
- the box loads only its declared assets (`_.sh:22-25`); a ledger in the skills dir is out of the pass's reach, so (a) needs a second copy or a second write path on the box, which is the multi-writer hazard
- the leak the reviewer names (a reach into another context's internals) is closed inside (b): the family calls only the functions listed under `.contract = tree backup` at the head of `ops`, a play claims the family file names no other `grove_backup_*`, and the restore is reached through its skill

## .rework: clean

the ledger and the cold-subject read are four functions; a relocation to a freeze file plus a published subject file is a rename and one new file, no caller beyond the walk.

## .confidence: 70%

a reviewer read the two as separate contexts twice. the case for one rests on the vision's own definition of the pass, which the wisher may read otherwise.

## .where

`3.3.1.blueprint.product.yield.md`, the freeze ledger section ("the ledger lives in `ops`", "the tree contract of `ops`").

## .verdict

open. amended by F28: still one bounded context, but its functions and the ledger live in `grove.backup.tree.sh`, a declared asset each loader sources after `ops`, so the file is the contract and its edits move no digest.
