# domain.term: tier

term.chosen   = tree.tier
term.kind     = noun
term.boundary = tree
term.synonyms.forbidden:
- level
- depth
- stage
- class         (the bucket's word for how it keeps an object; and a sweep's, for what it does with a crew)

## .what
how far down a crew is. five, and each step down gives the grove back more:

| tier | what of the crew is on the grove | what a rethaw does |
|---|---|---|
| **live** | all of it | naught |
| **warm** | all but its clones | starts each clone again |
| **cool** | the same, less its packages | + an install |
| **cold** | one packed copy | + an unpack |
| **deep** | its tombstone alone (`tree.tombstone`): it is in the camp's backup alone | + a download |

a tier is read off the disk and the bucket, never kept in a file of its own. a crew cut midway is at none of the five, and is called `freeze unfinished` or `rethaw unfinished`.

`live` says that a clone of it runs. so a crew whose clones a human closed is at warm, though no freeze put it down; its record says which of the two it is.

## .refs
- `freeze_tier_rank`, `grove_backup_tier_get`
- `tree.freeze` · `tree.rethaw`: the two ways along it

## .reason
- `term=tree.tier._.choice.reason.md`
