# i013 — a read names the edge of its reach

## .statement

a list or restore never reports a grove as empty, or a set of subjects as complete, when snapshots of that grove may exist beyond what the reader can see. it names what it cannot see and who can.

## .formal

```
verdict(r, g) ∈ { complete, partial-in-reach, empty-in-reach, none-yet }
verdict(r, g) = complete   ⟹  sees(r, g) = all snapshots of g        (r is g's own seat)
verdict(r, g) = none-yet   ⟹  g has never written a snapshot
otherwise the verdict names the edge: what r cannot see, and who can
```

## .cases

| case | what is true |
|---|---|
| baseline | the grove's own seat reads its own grove: it sees every subject, so no edge is named |
| boundary | a successor reads a predecessor that moved every subject: it sees them all |
| boundary | a successor reads a predecessor that never moved: it says the bound is empty and that subjects may wait elsewhere, never "no backup" |
| boundary | a successor reads a predecessor that moved in part: it lists what it sees and says the rest may be out of reach |
| boundary | a grove named before its first backup: "none yet" stays its one sense |

## .why

a human who reads "no backup" moves on, and a dead box's work is lost while its snapshots still exist.

## .governs

- `grove.backup.subject`

## .relies on

- `a007-a-successor-reads-its-predecessor-bound-alone`

## .backs

none: no release boundary rests on it.
