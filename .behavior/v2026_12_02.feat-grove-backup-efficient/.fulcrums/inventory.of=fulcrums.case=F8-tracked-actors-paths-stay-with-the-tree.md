# F8 — a tracked path under `.agent/.actors` stays with the tree

## .the fork

this repo tracks files under `.agent/.actors` (`actor.via.repo=ambient/brain/.claude/hooks.dispatch.manifest`, `settings.of.grove.json`, `settings.of.repo.json`), and its own worktree has uncommitted edits to them. the chain could carry the whole dir, tracked paths too, or only what git does not track.

## .taken

only what git does not track. a restore checks out HEAD, then a chain lays and keeps each present file; a tracked edit carried in the chain alone would meet HEAD's copy, be kept out, and be lost with no error. so a tracked path stays in the tree unit, and the tree's fingerprint reads the tracked paths under `.agent/.actors` that differ from HEAD, so its edit still repacks the tree.

## .rework

clean: one filter on the chain's file list, one line in the fingerprint.

## .confidence

90%. found by the self-review `has-grounded-in-reality`, from this worktree's own `git status`.

## .where

`1.vision.yield.md` · `.the contract` §1
