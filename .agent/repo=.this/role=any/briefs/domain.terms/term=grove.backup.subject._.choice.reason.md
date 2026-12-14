# domain.term.choice.reason: grove.backup.subject

## .etymology

a snapshot is a photograph's word, and a photograph has a subject: what the camera points at. `subject` names what a backup points at, and composes with `snapshot` with no gloss: "a snapshot of a subject", "the subject's newest snapshot".

chosen over:
- `unit` — the prior word. it says "one whole of a set" and not of what; it collides with the systemd unit the bundle installs and with a unit of measure
- `dataset` — the zfs pair (a snapshot of a dataset), exact for a storage expert, but read by most as a table of data
- `tree` — already a worktree in this repo; a home dir or a conversation dir is no worktree
- `volume` — a whole disk (time machine, lvm); too large for one dir

## .disputes

### dispute: unit — raised 2026-12-06 — status: RESOLVED (subject wins)
- raised.by  = the wisher, in the grove backup bounds route
- claim      = `unit` is too ambiguous for a contract
- counter    = `unit` was settled once, with an enumeration of its kinds
- resolution = `subject` replaces `unit`; `unit` becomes a forbidden synonym. the code and stdout rename is owed on the grove backup branch

### dispute: a conversation dir as a subject of its own — raised 2026-12-06 — status: RESOLVED (it is part of its subject)
- raised.by  = the wisher, on the grove backup efficiency and bounds routes
- claim      = a tree's `.agent/.actors` is its own subject, since it rides apart as a chain
- counter    = the chain is per tree: its key sits under the tree's own key (`…/repo=<r>/tree=<t>/actors/chain=…`), a pass counts the tree and its chain once, and a restore lays the tree, then its chain
- resolution = a conversation dir is part of its subject. the subject rides two lanes (`term=grove.backup.lane`): the full lane for its work, the chain lane for its conversation dir. `~/.claude` is a home subject that rides its chain lane alone

## .evidence

enumerated before the word was picked (`rule.require.enumerate-before-you-name`): clone, worktree, orphan, setaside, home. `subject` covers each and excludes its neighbours: a lone file is no subject; a whole grove is the backup, not one subject; a conversation dir is a lane of its subject, not a subject.
