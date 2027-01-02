# F48 — `git.tree.freeze --to deep` calls the one-tree step, not the `git.tree.backup` skill

## .the fork
the freeze composes the backup (S17). `git.tree.backup` takes the box's run lock, and the freeze already owns it.
- (a) the freeze calls `rhx git.tree.backup`, which then waits on or refuses the lock the freeze owns
- (b) the freeze calls `grove_backup_unit_step`, the one function `git.tree.backup` calls, inside its own lock

## .taken
(b). the skill is a thin entry over the step: the lock, the args, the render. a call to it from inside the lock meets its own lock (`-n` refuses), so (a) needs a lock bypass flag, a second path into the step. (b) is the same code the skill runs, so "freeze uses backup" stays true at the function the skill is made of.

## .rework
clean: one call site.

## .confidence
80%. the seed said the skill by name.

## .where
blueprint `git.tree.freeze`, the deep tier step.

## .verdict
best-guess, open to the wisher.
