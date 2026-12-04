# F5 — when a chain starts over with a fresh base

## .the fork

a chain that only grows makes a restore apply ever more segments, and keeps a deleted file's bytes alive in every segment before its delete. a fresh base caps both, at the cost of one whole repack of that dir.

## .taken

a fresh base when any of: the chain has 24 segments (3 days of passes), the chain's bytes pass its base's bytes, the base's key reaches the 80-day refresh age (`GROVE_BACKUP_REFRESH_DAYS`), or the pack rules' digest moved.

## .rework

clean: the thresholds are constants; a restore reads any chain length.

## .confidence

70%. the numbers are a first guess; the execution measures the chain lengths a week of passes actually builds.

## .where

`1.vision.yield.md` · `.the contract`
