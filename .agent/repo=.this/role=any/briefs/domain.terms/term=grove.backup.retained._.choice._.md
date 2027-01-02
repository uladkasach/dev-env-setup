# domain.term: retained

term.chosen   = grove.backup.retained
term.kind     = adj
term.boundary = grove.backup
term.synonyms.forbidden:
- protected
- preserved

## .what
a snapshot inside its retention window: still in the bucket, and no rule has acted on it. a day snapshot is retained for 7 days, a week snapshot for 31 days, a month snapshot forever. past its window a snapshot expires, and stays recoverable for 30 days (i005).

## .refs
- `.agent/repo=.this/role=any/briefs/domain/subdomain=backup/inventory.of=invariant.case=i003-retention-class-follows-from-two-dates.md`
- `term=grove.backup.snapshot._.choice._.md`

## .reason
- `term=grove.backup.retained._.choice.reason.md`

---

written by human + seaturtle 🐢
