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

a conversation dir is part of its subject, never a subject of its own. it rides the subject's
**chain lane**: a base, then one segment per pass with only what changed. the rest of the
subject rides its **full lane**: one tarball per day it changed. both lanes live under the
subject's own key, and a pass counts the subject once:

```
…/tree=<x>/date=<day>.tar.gz                       # full lane: the tree's work
…/tree=<x>/actors/chain=<ts>/seg=NNNN.tar.gz       # chain lane: the tree's .agent/.actors
…/home=.claude/chain=<ts>/seg=NNNN.tar.gz          # ~/.claude rides its chain lane alone
```

a subject has many snapshots (`term=grove.backup.snapshot`); the newest is the one a restore reads.

## .refs
- src/grove.provision/5.devtools/5.27.backup/grove.backup.operations.sh   # its helpers still carry the function name `units_*`; the rename of those names is owed
- .behavior/v2026_12_04.grove-backup-bounds/constraints/

## .reason
- `term=grove.backup.subject._.choice.reason.md`
