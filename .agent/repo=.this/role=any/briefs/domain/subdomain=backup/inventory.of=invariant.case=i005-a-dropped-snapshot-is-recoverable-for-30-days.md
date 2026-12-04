# i005 — a dropped snapshot is recoverable for 30 days

## .statement

a snapshot that is dropped or overwritten stays recoverable for 30 days after it leaves view, by
whatever cause it left: retention, an overwrite, or a mistake.

## .cases

| case | what is true |
|---|---|
| baseline | a day snapshot dropped at 14 days: recoverable until day 44 |
| boundary | the newest snapshot overwritten by a bad pack: the prior content is recoverable for 30 days |
| boundary | a snapshot put into the wrong retention class, and dropped early: recoverable for 30 days |
| boundary | 31 days after it left view: it may be gone for good |

## .why

retention acts on its own, so a wrong class, a bad pack, or a hostile grove drops a snapshot with no
human in the loop. a 30-day window turns each of those into a recovery, not a loss.

## .governs

- `grove.backup.snapshot`

## .relies on

none itemized.

## .backs

none: no release boundary rests on it.
