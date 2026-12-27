# F31 — a snapshot's put date is the earlier of its key's day and its `lastmod`'s day

## .the fork

"newest" must be one rule for the restore, retention, and the migration's keeper. two facts can each lie:

- the key's day, written by the box clock: a clock ahead dates a key past the day it landed
- `lastmod`, stamped by s3: a recover's copy stamps today on an old day's key

- (a) rank by `lastmod` alone (the extant `grove_backup_units_latest`): a recovered old day outranks the real newest; the restore lays the stale one and retention classes the real newest `day` (i001 broken)
- (b) rank by key day alone: a wrong clock's key wins forever (the reason `ops:1149` chose `lastmod`)
- (c) stamp a put time into object metadata, which a copy keeps: the list returns no metadata, so a head per key on every pass
- (d) rank by the earlier of the two days, ties by `lastmod`: each lie pushes its own fact later than the truth, so the earlier fact is the true one in both cases

## .taken: (d)

one pure transformer, `grove_backup_put_date_get <key> <lastmod>`, called by `units_latest` and `snapshots_get`; no extra request. a key per subject per day means a tie inside one day is two puts of the same key, broken by `lastmod`.

## .rework: clean

one transformer and its two callers.

## .confidence: 80%

it rests on a box clock never behind by a day or more. a clock that far behind keys a fresh put before an older one, so the older one ranks newest and the fresh one is classed `day`. the pass's clock check sees this on its own puts (key day before the `lastmod` s3 stamped, past the midnight edge) and ends ✋ exit 2 the same day, and the demoted snapshot is classed `day`, so it stays recoverable 37 days: the harm is a loud stale restore, never a silent loss. the alternatives each cost more: `lastmod` alone reopens the recover's demotion; a put stamp in metadata or the tag record needs a head per key, or a record the restore on a rebuilt box cannot read.

## .where

`3.3.1.blueprint.product.yield.md`: the terms (put date, newest), `grove_backup_units_latest`, `snapshots_get`, the recover's copy note.

## .verdict

open.
