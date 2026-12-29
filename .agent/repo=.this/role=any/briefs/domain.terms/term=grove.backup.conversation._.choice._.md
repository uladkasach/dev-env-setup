# domain.term: conversation

term.chosen   = grove.backup.conversation
term.kind     = noun
term.boundary = grove.backup
term.synonyms.forbidden:
- actors        (allowed ONLY as the literal in the key, `<tree>/actors/date=<day>.tar.gz`)
- transcripts
- chain         (how it used to be kept, a base and its parts)

## .what
what a crew **said**: the sessions of its clones, under the tree's `.agent/.actors`. one of the two files a tree is backed up as; the other is the contribution.

its key stays as it is: `<tree>/actors/date=<day>.tar.gz`. a frozen one says the word: `<tree>/freeze=<when>/conversation.tar.gz`.

## .refs
- `grove.backup.contribution` — its pair
- `grove.backup.subject` — what a snapshot is taken of

## .reason
- `term=grove.backup.conversation._.choice.reason.md`
