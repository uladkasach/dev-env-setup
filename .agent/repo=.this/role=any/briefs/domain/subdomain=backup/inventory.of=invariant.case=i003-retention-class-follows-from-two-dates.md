# i003 — retention class follows from two dates

## .statement

a superseded snapshot's retention class follows from its own date and its successor's date alone:

- the successor is in the same week → the snapshot is kept as a day snapshot
- the successor is in a later week of the same month → as a week snapshot
- the successor is in a later month → as a month snapshot

the newest snapshot has no successor, and no class (i001).

## .cases

| case | what is true |
|---|---|
| baseline | monday's snapshot, wednesday's next: monday's is a day snapshot |
| boundary | sunday's snapshot, monday's next: sunday's is a week snapshot |
| boundary | the 31st's snapshot, the 1st's next: the 31st's is a month snapshot |
| boundary | a week that spans two months: the month boundary wins, since a month snapshot is kept longest |
| boundary | the class is derived twice, by two passes: both derive the same class |

## .why

a class that depends on aught else (when a pass ran, the order passes ran in, a value kept in
memory) drifts the first time a pass crashes or runs twice. two dates that persist give the same
answer every time, so any pass can derive a class a prior pass did not reach.

## .governs

- `grove.backup.snapshot`

## .relies on

none itemized.

## .backs

none: no release boundary rests on it.
