# F20 — `grove.backup.get --from <peer> --list` shows no class for a peer's snapshots

## .the fork

the class comes from the tag record of the box that wrote it (prod research, gap 9). a peer's list has no record. the choice: read each peer object's tag (one GET-class call per object, the per-object read the vision caps), or show a `·` in the class column and say so once.

## .taken, why

a `·` and one line: "class: kept by <peer>'s own record". the list of a peer is a read of what exists; the class is the peer's business, and its own `get` shows it.

## .rework, why clean

a `--tags` flag that reads each object later is an add, no change to the default.

## .confidence, why 80%

a human who reads a peer's list for cost wants the class; they run `get` on the peer.

## .where

`3.3.1.blueprint.product.yield.md`, `grove.backup.get`.
