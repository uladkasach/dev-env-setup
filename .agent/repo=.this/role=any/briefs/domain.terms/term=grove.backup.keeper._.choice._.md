# domain.term: keeper

term.chosen   = grove.backup.keeper
term.kind     = noun
term.boundary = grove.backup
term.synonyms.forbidden:
- survivor
- latest      (a rank by put date alone; a chain's newest is its newest based chain, which this word skips)
- pinned

## .what
the one snapshot per subject the migration lets stay: the restore's own newest (a files subject's latest by put date; a chain subject's newest based chain, every segment). a keeper carries the tag `keep`, which no expiry rule reads, so it never expires while it is the newest [i001]. a newer put supersedes it, and the next pass classes it by its dates.

## .refs
- `.agent/repo=.this/role=any/briefs/domain/subdomain=backup/inventory.of=invariant.case=i001-newest-snapshot-never-dropped.md`
- `term=grove.backup.snapshot._.choice._.md` — what a keeper is one of
- `.agent/repo=.this/role=any/skills/git.grove.backup.migrate.sh` — `grove_backup_migrate_keepers_get`

## .reason
- `term=grove.backup.keeper._.choice.reason.md`

---

written by human + seaturtle 🐢
