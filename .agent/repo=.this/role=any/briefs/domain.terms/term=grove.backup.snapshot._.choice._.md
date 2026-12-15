# domain.term: snapshot

term.chosen   = grove.backup.snapshot
term.kind     = noun
term.boundary = grove.backup
term.synonyms.forbidden:
- version       (reserved for a storage version of one object, which a snapshot may have several of)
- copy
- revision

## .what
one packed capture of one subject at one point in time. a subject has many snapshots; the newest is the one
a restore reads. retention decides how long each older one is kept.

## .refs
- `.agent/repo=.this/role=any/briefs/domain/subdomain=backup/inventory.of=invariant._.md`
- `term=grove.backup.subject._.choice._.md` — what a snapshot is a capture of

## .reason
- `term=grove.backup.snapshot._.choice.reason.md`
