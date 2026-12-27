# F28 — the tree grain is its own declared asset, loaded after `ops`

## .the fork

the pack-rules digest hashes the whole `ops` text (`ops:129-135`), so any edit to `ops` repacks every tree on every grove once.

- (a) the one-tree step, the ledger, and the cold-subject read go into `ops` (one library): every later freeze or step fix repacks the fleet
- (b) they go into `grove.backup.tree.sh`, a declared asset beside `ops`, as `grove.backup.retention.sh` is; `ops` keeps what packs, admits, and reaches s3

## .taken: (b)

the step decides whether to put, never what a pack has inside, so the digest need not cover it; the pack functions (`_pack_tree_settled`, `_unit_fingerprint`) stay in `ops`. the load order is one way: each loader sources `ops`, then retention, then tree; `ops` sources and calls neither, so the layers never loop, and a play claims `ops` names no function the other two define. this amends F26's "the ledger lives in `ops`": still one bounded context, now in its own file. the release stays one: a claim that the freeze ships apart was struck, since the retention release would still carry the freeze's seams.

## .rework: clean

a relocation between sourced files; no caller changes its call.

## .confidence: 80%

## .where

`3.3.1.blueprint.product.yield.md`: the filediff tree, the relocation note, the freeze ledger section, `.release`.

## .verdict

open.
