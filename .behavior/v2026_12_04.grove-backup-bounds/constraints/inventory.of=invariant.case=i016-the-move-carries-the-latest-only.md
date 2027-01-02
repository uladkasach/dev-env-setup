# i016 — the move carries the latest only

## .statement

the move copies, for each subject, its newest snapshot. older snapshots stay in the old lane and are not copied. a subject the bound already has is not copied again. a conversation is a subject of its own, and its snapshot is one whole file; a chain, the shape of an earlier agent, is no snapshot, and is not copied.

## .formal

```
∀ u ∈ U(g) :
  copy(u) = newest(Old(g, u))   if In(g, u) = ∅
          = ∅                   otherwise
∀ chain c : c ∉ S(u), for any u
```

## .cases

| case | what is true |
|---|---|
| baseline | a subject with 9 daily snapshots in the old lane: one copy, the newest; the 8 older stay behind |
| boundary | a subject whose bound already has a snapshot: naught is copied |
| boundary | a conversation an earlier agent left as a chain: no segment is copied; the next pass puts the conversation whole |
| boundary | a chain whose conversation is no longer on the grove: it stays at its old address, until the backfill makes it one whole file in the bound (`git.grove.backup.backfill --what chains`) |
| boundary | an archived newest snapshot: left, named; a thaw is the admin's [a005] |

## .why

the move exists to cut cost. a copy of all history doubles the bytes in the bucket until the old lane is purged, and the history it copies is the redundant bulk. the newest snapshot of each subject is what a restore asks for.

## .governs

- `grove.backup.snapshot`

## .relies on

- `a004-the-purge-spares-an-unmoved-snapshot`

## .backs

none: no release boundary rests on it.
