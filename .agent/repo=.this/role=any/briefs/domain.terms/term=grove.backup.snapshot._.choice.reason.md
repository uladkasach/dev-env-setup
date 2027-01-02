# domain.term.choice.reason: snapshot

## .etymology

the backup domain's own word. restic, borg, and zfs each call one point-in-time capture a
snapshot, and an operator who has used any of them reads it with no gloss.

rejected:

- `version` — the retention design keeps several storage versions of one object (a snapshot
  overwritten on its own day, or one deleted and kept for recovery). one word for both would
  overload it
- `copy` — generic: it names any duplicate, and says naught of the point in time
- `revision` — a word from source control, where a commit already names it; a snapshot is not a
  commit

## .evidence

### the dimensional walk

| axis | values |
|---|---|
| subject kind | clone · worktree · orphan · setaside · home |
| place in time | newest · superseded |
| retention class, once superseded | day · week · month |

a snapshot is one cell of `subject × point in time`. every subject kind has snapshots; the newest has
no derived class: its tag is `keep`, which no expiry rule reads (invariant i001); a superseded one is in exactly one (i003).

### the narrative

a tree changes at 09:00 monday and again at 18:00. the grove packs it twice: the 18:00 snapshot
replaces the 09:00 one, since a subject keeps one snapshot per day. on wednesday it changes again;
the new snapshot is the newest, and monday's is superseded. monday's is the last of its day, in
the same week as wednesday's, so it is kept as a day snapshot for 7 days.

## .disputes

none.
