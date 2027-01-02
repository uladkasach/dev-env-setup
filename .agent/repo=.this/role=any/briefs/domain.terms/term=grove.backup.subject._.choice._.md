# domain.term: subject

term.chosen   = grove.backup.subject
term.kind     = noun
term.boundary = grove.backup
term.synonyms.forbidden:
- unit          (retired: names "one whole" of no stated kind, and collides with a systemd unit and a unit of measure)
- chunk
- shard
- part
- object        (allowed ONLY for the s3 object that contains one snapshot)

## .what
what a snapshot is taken of: one whole dir on the box that a backup captures and a restore lays back. its kind is one of:

- `clone` · `worktree` — a tree with git status, packed self-contained
- `orphan` — a `_worktrees/<dir>` with no `.git`, packed as plain files
- `setaside` — a tree set aside by `git tree del`, packed as plain files
- `home` — `~/.claude` or `~/.rhachet`

a conversation dir is part of its tree, never a subject of its own. a tree is two whole files, each put on a day
it changed: what the crew made, and what it said. both sit under the tree's own key, and a pass counts the tree
once. every other subject is one whole file:

```
…/tree=<x>/date=<day>.tar.gz                       # its contribution
…/tree=<x>/actors/date=<day>.tar.gz                # its conversation: the tree's .agent/.actors
…/home=.claude/date=<day>.tar.gz                   # a home, whole
…/tree=<x>/freeze=<when>/contribution.tar.gz       # the same two of a frozen crew, at an address of that freeze alone
…/tree=<x>/freeze=<when>/conversation.tar.gz
```

a subject has many snapshots (`term=grove.backup.snapshot`); the newest is the one a restore reads.

## .refs
- src/grove.provision/5.devtools/5.27.backup/grove.backup.operations.sh   # its helpers still carry the function name `units_*`; the rename of those names is owed
- .behavior/v2026_12_04.grove-backup-bounds/constraints/

## .reason
- `term=grove.backup.subject._.choice.reason.md`
