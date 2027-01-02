# F16 — a tree's idle days count from the newest of its git HEAD log and its crew transcripts

## .the fork

`git.tree.freeze --idle <days>` and `git.tree.freeze.get` need an "idle since". no pattern declares one (prod research, gap 4). candidates: the newest mtime of any file in the tree (a full walk, and a build or an editor swap file moves it), the day of the tree's newest backup put (the refresh moves it every 21 days, so it never reads idle past 21), or the newest of two work signals: the tree's `HEAD` log (a commit, a checkout, a rebase) and the newest transcript under its `.agent/.actors` (a clone at work).

## .taken, why

the newest of the HEAD log and the transcripts. both move only when a human or a clone works the tree; neither moves for a build, a watcher, or the backup. two stat calls per tree, no walk, so `freeze.get` over every tree stays cheap.

## .rework, why clean

one function, `_tree_freeze_idle_since`, owns the rule; `freeze.get` and the `--idle` select both read it.

## .confidence, why 70%

a human who edits files and never commits or runs a clone reads idle while at work. the guard covers the act that matters: a freeze refuses a tree with a live process in it, so an open editor stops it.

## .where

`3.3.1.blueprint.product.yield.md`, the freeze family.
