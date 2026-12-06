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
- a conversation dir (`.agent/.actors`, `~/.claude`) put as a chain of segments

a subject has many snapshots (`term=grove.backup.snapshot`); the newest is the one a restore reads.

## .refs
- src/grove.provision/5.devtools/5.27.backup/grove.backup.operations.sh   # today named `unit`; the rename is owed
- .behavior/v2026_12_04.grove-backup-bounds/constraints/

## .reason
- `term=grove.backup.subject._.choice.reason.md`
