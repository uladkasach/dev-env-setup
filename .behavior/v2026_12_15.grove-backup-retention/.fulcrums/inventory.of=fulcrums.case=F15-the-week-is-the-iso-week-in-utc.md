# F15 — "same week" means the iso week, monday first, in utc

## .the fork

i003 and the vision's class table say "same week" and "same month", and declare no week. the choice: the iso week (`%G-W%V`, monday first), a sunday-first week (`%U`), or a span of seven days back from the successor.

## .taken, why

the iso week, in utc. each key's day is already a utc day (`grove_backup_today`, `grove.backup.operations.sh:501`: `date -u … +%F`), so the class reads the same zone the key was written in, and two boxes in two zones class one snapshot alike. a calendar week, not a span back from a date, keeps the class a function of two dates alone (i003), so a re-run writes the same tag. iso is the week `date` names with no locale.

## .rework, why clean

one transformer, `grove_backup_retention_class_of`, owns the week; a change of week is one line there and one case of its caselist.

## .confidence, why 85%

a sunday-first week would keep a different snapshot per week; either keeps one per week, which is the wish. the risk is taste, not loss.

## .where

`3.3.1.blueprint.product.yield.md`, `grove_backup_retention_class_of`.
