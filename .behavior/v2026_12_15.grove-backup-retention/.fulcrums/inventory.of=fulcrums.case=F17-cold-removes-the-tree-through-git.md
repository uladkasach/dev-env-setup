# F17 — cold removes the tree through git, so its admin entry goes with the dir; the branch stays

## .the fork

a linked tree has an admin entry under its clone (prod research, gap 6). a bare dir removal leaves that entry behind, which keeps its branch checked out and blocks the rethaw's add at the same path. the choice: remove the dir and prune later, or remove the tree through git (`git -C <clone> worktree remove --force <path>`), which drops the dir and the entry and keeps the branch.

## .taken, why

through git, and only after the read-back of the cold file matches. the branch and its commits stay in the clone, so the rethaw re-adds the tree on the same branch through the restore lay. no residue for a later prune to find.

## .rework, why clean

one step of `git.tree.freeze --to cold`.

## .confidence, why 80%

the restore lay's add of a tree onto a branch that already exists is not read here. `prove.git-tree-freeze-round-trip` proves it in a fixture clone: cold, then rethaw, then the branch, HEAD, and every file equal.

## .where

`3.3.1.blueprint.product.yield.md`, the freeze family, cold.
