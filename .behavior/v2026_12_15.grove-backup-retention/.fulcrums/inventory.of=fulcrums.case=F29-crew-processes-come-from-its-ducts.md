# F29 — the stray guard runs before the crew stop; the crew's processes come from its ducts

## .the fork

a refused freeze must not cost the human a live crew, so the stray guard runs before the stop. but then the crew's own processes (each clone, its shell, its children) sit in the tree and would read as strays.

- (a) the guard after the stop (prior design): no crew pids to know, but a refusal leaves the crew stopped
- (b) the guard before the stop, less every descendant of the crew's tmux panes, read by `_tree_crew_pane_pids_get <tree>` from the crew's ducts (the supervisor's duct name for the tree); a second guard after the stop catches a child that left its pane

## .taken: (b)

a duct is a tmux session, so its pane pids are the roots of all the crew runs. if the pinned supervisor package exposes the pane pids through a crew verb, the leaf calls that verb instead; either way the leaf owns the read and the transformer takes pids alone.

## .rework: clean

one communicator leaf; its source (tmux or a crew verb) is inside it.

## .confidence: 70%

the duct name pattern is the supervisor's; a change there moves the leaf. a crew verb that names pane pids would be the sturdier source.

## .where

`3.3.1.blueprint.product.yield.md`: `git.tree.freeze`, the guard before the crew stop.

## .verdict

open.
