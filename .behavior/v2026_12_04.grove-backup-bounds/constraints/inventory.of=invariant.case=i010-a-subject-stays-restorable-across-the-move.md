# i010 — a subject stays restorable across the move

## .statement

at every moment before, inside, and after the move into the bound, each subject's newest snapshot is reachable by its own grove. an old address is dropped only after its copy in the bound exists.

## .formal

```
∀ g, ∀ u ∈ U(g), ∀ t :  at(newest(u), t) ∩ (In(g) ∪ Old(g)) ≠ ∅          (g can reach it, under a003)
∀ s, ∀ a ∈ Old(g) :  a ∈ at(s, t) ∧ a ∉ at(s, t+1)  ⟹  at(s, t) ∩ In(g) ≠ ∅   (no drop before its copy)
```

## .cases

| case | what is true |
|---|---|
| baseline | before the move: each subject restores from its old address |
| boundary | the move halts midway: moved subjects restore from the bound, the rest from their old address |
| boundary | a restore runs before any pass after the release: it still lays every subject |
| boundary | after the move: each subject restores from the bound |
| boundary | the old addresses are purged: no subject loses its newest snapshot |
| boundary | a grove dies before it moves: its subjects are not lost, though its successor may not reach them (i013) |

## .why

a backup that cannot restore in the window a migration opens is a backup that fails exactly when the fleet changes, which is when a box is most likely to need it.

## .governs

- `grove.backup.subject`
- `grove.backup.snapshot`

## .relies on

- `a003-a-grove-may-copy-its-own-old-snapshots`
- `a004-the-purge-spares-an-unmoved-snapshot`
- `a005-the-newest-snapshot-stays-out-of-archive`

## .backs

none: no release boundary rests on it.
