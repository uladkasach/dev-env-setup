# F24 — the new bash functions take positional args, as every bundle function does

## .the fork

`rule.forbid.positional-args` asks for named args (`key=value`) in bash. the backup bundle declares every one of its functions positionally, with a named local on its first line: `grove_backup_s3_put() { local file="$1" key="$2" sha="$3"; … }` (`ops:666`), `grove_backup_s3_copy` (`ops:677`), `grove_backup_s3_head` (`ops:649`), and the rest. the plays override the s3 seam by function name with the same positional shape (`prove.grove-backup-round-trip.play.sh:40-80`). two ways for the new functions:

- **a. named args** for each new multi-input function: `grove_backup_retention_class day=… successor=… class=…`
- **b. positional, with a named local on the first line**, as the bundle does, so each new function and each new fake reads like its neighbours

## .taken, why

b, for this route. a mixed bundle, with new functions named and old ones positional, is two conventions in one library: a reader of `ops` must check each call's form, and each fake in a play must know which form its target takes. the consistency review (`has-consistent-conventions`) asks the blueprint to match extant conventions unless the ask was to refactor. the rule's harm (a call site that reads unclear, and an arg order that breaks) is mitigated in the bundle by the named local on each function's first line and by plays that call each function.

a move of the whole bundle to named args is a real improvement, and a refactor across ~100 functions and every play. it is caught as a dream, not smuggled into this route.

## .rework, why clean

each new function is new code; a switch to named args before 5.1 changes only the blueprint's signatures. after 5.1, a bundle-wide sweep converts old and new in one pass.

## .confidence, why 70%

the rule is a blocker in the mechanic role, and the reviewer cites it fairly. the wisher may prefer that new code obey the rule now and the old code follow, at the cost of a mixed library for a while.

## .where

`3.3.1.blueprint.product.yield.md`, every new `[+]` signature in the codepath trees.
