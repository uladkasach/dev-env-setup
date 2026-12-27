# i002 — retention keeps the newest of each period

## .statement

for each subject, beside its newest snapshot, retention keeps:

- the newest snapshot of each day, for 7 days (a `day` snapshot)
- the newest snapshot of each week, for 31 days (a `week` snapshot)
- the newest snapshot of each month, forever (a `month` snapshot)

a period in which the subject did not change has no snapshot of its own; an earlier one already
captures it.

## .cases

| case | what is true |
|---|---|
| baseline | a subject that changes daily: about 7 day, 4 week, and one month snapshot per month past are kept |
| boundary | two changes in one day: one snapshot of that day is kept, the later |
| boundary | a week with no change: no snapshot of that week; the prior week's covers it |
| boundary | the last snapshot of a week is also the last of its month: it is kept as the month's |
| boundary | a `day` snapshot 8 days old, not the last of its week: it is dropped |
| boundary | a `week` snapshot 32 days old, the last of its week but not of its month: it is dropped |

## .why

recent history answers "what did this tree look like on tuesday"; older history serves reflection
and evals, where one point per month is enough. to keep every snapshot grows the backup without
bound; to keep fewer loses the history a human or an eval asks for.

## .governs

- `grove.backup.snapshot`

## .relies on

none itemized.

## .backs

none: no release boundary rests on it.
