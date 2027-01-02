# F27 — `ttl=migrate` keeps 30 days noncurrent, the old same-day versions too

## .the fork

the migration tags each non-keeper and each old version `migrate`. one noncurrent rule acts on every `migrate` version; it cannot tell a non-keeper (a snapshot the wish says stays recoverable 30 days, i005) from an old same-day overwrite (which the vision lets go at 1 day, `1.vision.yield.md`, the lines on "old versions of a day's key").

- (a) noncurrent `migrate` at 1 day: the old overwrites go fast, but each non-keeper is gone ~2 days after the migration, past i005's promise, and a `migrate` write erases past recovery (i006)
- (b) noncurrent `migrate` at 30 days: every version the migration lets go is recoverable for 30 days; the old overwrites stay one month more, once

## .taken: (b)

i005 and i006 are invariants; the vision's 1-day line for old overwrites is a cost choice. the vision's own step 7 already names "a tagged-expired version kept 30 days as noncurrent (i005)". the price is one month of the old bytes, paid once, never growth.

## .rework: clean

one number in the infra dispatch and the 5.3 proof's "31 days after" read.

## .confidence: 85%

the wisher may prefer the old overwrites gone at once and accept a short window for non-keepers.

## .where

`3.3.1.blueprint.product.yield.md`: the migration's old-versions note, "`migrate` is a one-time admission", and the infra dispatch.

## .verdict

open.
