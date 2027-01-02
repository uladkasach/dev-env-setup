# F18 — the pack pins no file mtimes; a rethaw then re-freeze packs a new snapshot

## .the fork

only the manifest's mtime is pinned in the pack; each file carries its disk mtime (prod research, gap 7). so a tree's cold file is stable while it sits, but a rethaw lays files with new mtimes, and a re-freeze packs a new sha. the choice: pin every file's mtime in the pack (a digest move, a repack of every tree on every grove), or accept one new snapshot per rethaw cycle.

## .taken, why

no pin. a rethaw then re-freeze costs one put and one superseded snapshot, which the retention classes like any other: cents a cycle. a pin costs a full repack of every tree on every grove and makes the restored mtimes lie about when a human touched a file. the freeze's own read-back compares the cold file against a pack of the same dir in the same moment, so it needs no pin.

## .rework, why clean

a pin later is one flag in `grove_backup_pack_tree`, landed in the one heavy pass of the next digest move.

## .confidence, why 85%

a tree thawed and refrozen often would add snapshots; each is classed and expires by the windows, so the cost stays bounded.

## .where

`3.3.1.blueprint.product.yield.md`, the freeze family, cold.
