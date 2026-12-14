# inventory.of=invariant — subdomain=backup

## .axes

- `case` = `i$nnn-$slug` — each invariant of the grove backup's retention

## .census

7 invariants

## .index

| case | governs |
|---|---|
| i001-newest-snapshot-never-dropped | grove.backup.subject, grove.backup.snapshot |
| i002-retention-keeps-the-newest-of-each-period | grove.backup.snapshot |
| i003-retention-class-follows-from-two-dates | grove.backup.snapshot |
| i004-snapshot-address-never-changes | grove.backup.snapshot |
| i005-a-dropped-snapshot-is-recoverable-for-30-days | grove.backup.snapshot |
| i006-no-grove-can-erase-past-recovery | grove.backup.snapshot |
| i007-an-unclassed-snapshot-is-kept | grove.backup.snapshot |
