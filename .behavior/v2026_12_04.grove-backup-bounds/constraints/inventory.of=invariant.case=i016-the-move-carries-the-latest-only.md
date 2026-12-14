# i016 — the move carries the latest only

## .statement

the move copies, for each subject, its newest tree snapshot and its newest chain, whole. older snapshots stay in the old lane and are not copied. a kind the bound already has for a subject is not copied again.

## .formal

```
∀ u ∈ U(g), kind k ∈ {tree, chain} :
  copy(u, k) = newest_k(Old(g, u))   if In(g, u) has no snapshot of kind k
             = ∅                     otherwise
```

## .cases

| case | what is true |
|---|---|
| baseline | a subject with 9 daily tree snapshots in the old lane: one copy, the newest; the 8 older stay behind |
| boundary | a chain of base and 4 segments, newest of its subject: all 5 segments are copied, in order |
| boundary | a subject with an older chain and a newer chain: only the newer chain is copied |
| boundary | a subject whose bound already has a tree snapshot: no tree snapshot is copied |
| boundary | an archived newest snapshot: left, named; a thaw is the admin's [a005] |

## .why

the move exists to cut cost. a copy of all history doubles the bytes in the bucket until the old lane is purged, and the history it copies is the redundant bulk. the newest snapshot of each subject is what a restore asks for.

## .governs

- `grove.backup.snapshot`

## .relies on

- `a004-the-purge-spares-an-unmoved-snapshot`

## .backs

none: no release boundary rests on it.
