# F12 — a frozen tree's newest chain carries `ttl=frozen` too

## .the fork

a tree has two subjects in the bucket: its files (`tree=<dir>/date=…`) and its conversations (`tree=<dir>/actors/chain=…`). when the tree freezes cold, its files key turns `ttl=frozen`. its newest chain either stays `ttl=keep` (so it reaches `DEEP_ARCHIVE` at 30 days, and a rethaw waits 12–48h for its conversations) or turns `ttl=frozen` with the files (so both read at once for a year).

## .taken, why

`ttl=frozen` on both: a rethaw brings the tree back whole, files and conversations, from one storage class. `git.tree.backup` on a cold tree tags the newest chain, every object of it, as it tags the files key.

## .rework, why clean

one tag value on one set of objects, in one verb; no key moves.

## .confidence, why 75%

the cold file on the box may carry the chain inside it, or the chain may stay a bucket-only subject; the blueprint settles which, and the tag follows either way.

## .where

`1.vision.yield.md`, `.the key tree`.
