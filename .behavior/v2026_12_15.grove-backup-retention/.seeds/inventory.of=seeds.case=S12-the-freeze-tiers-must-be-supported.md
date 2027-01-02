# S12 — the freeze tiers must be supported

## .said

whatdya think of this? does it change our design? we must support htis;

(the pasted plan: `plan.tree-freeze-tiers` — hot · warm · cool · cold · deep; cold packs a tree into one archive on the box; deep moves that archive to s3, one ledger entry left on the box)

## .settled

the retention design must support the tree freeze tiers. the cold and deep tiers touch the backup: deep lands in its bucket, and a frozen tree's dir is gone from the box.

## .landed

| artifact | where |
|---|---|
| 1.vision.yield.md | the freeze seam |
