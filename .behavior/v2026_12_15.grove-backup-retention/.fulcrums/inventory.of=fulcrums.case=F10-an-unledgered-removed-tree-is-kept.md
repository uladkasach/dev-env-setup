# F10 — a tree removed with no ledger entry keeps its keeper forever

## .the fork

a tree removed by hand (a fell, `git.tree.del`) leaves no ledger entry. its last snapshot stays the newest, `ttl=keep`, forever. either keep it (toward keep), or class it to expire some time after its subject vanished.

## .taken, why

keep it: a vanished subject may be a fell gone wrong, and its keeper is the one copy. it archives with its grove, so it costs `DEEP_ARCHIVE` cents.

## .rework, why clean

a later pass can class a subject absent N days, one rule in the retag.

## .confidence, why 60%

over many groves and many fells the keepers add up; the $1 a year bar may want them to go.

## .where

`1.vision.yield.md`, `.open questions`.
