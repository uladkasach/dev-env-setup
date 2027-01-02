# F47 — the freeze ledger is one file per tree, not one per box

## .the fork
the vision says one ledger file per box, one entry per frozen tree.
- (a) one file per box, every tree an entry in it
- (b) one file per tree, `<agent dir>/freeze/<mark id>.json`

## .taken
(b). each tier step writes its own tree's entry by temp-then-move, the same way the mark is written, so a crash mid-write can corrupt one tree's entry, never every tree's. a one-file ledger needs a read, a rewrite of every entry, and a move per step. the reader (`freeze.get`, the walk) lists the dir, so the per-box view the vision shows is unchanged.

## .rework
clean: the three ledger functions are the only readers and writers.

## .confidence
85%.

## .where
blueprint `### the freeze ledger`.

## .verdict
best-guess, open to the wisher.
