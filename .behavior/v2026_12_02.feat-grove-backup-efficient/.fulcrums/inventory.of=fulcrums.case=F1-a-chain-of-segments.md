# F1 — conversations ride as a chain of segments per tree

## .the fork

three shapes carry a tree's `.agent/.actors` apart from its tree unit:

| shape | cost per pass, measured 2026-12-02 |
|---|---|
| one unit per tree, repacked whole on any change | 171 trees · 16.3 GB raw · ~4 GB gzip |
| one object per file | 257,731 objects across 264 trees, 9,687 in the largest; the list the pass reads at its start grows by that much |
| a base, then one segment per pass with only what moved | the moved bytes alone; ~1 object per moved tree per pass |

## .taken

the chain of segments. it ships what moved and adds one object per moved tree, so the bucket list stays near today's size.

## .rework

clean at this stone: no caller yet leans on the lane's key shape. dirty once objects land in the bucket under it, since a restore must read every shape a pass ever wrote (`GROVE_BACKUP_UNIT_VERSIONS_READ`).

## .confidence

85%. the residual doubt: a restore that must apply a chain is more code to trust than one tar per unit. the round trip clamps it.

## .where

`1.vision.yield.md` · `.the contract`
