# i012 — the move converges

## .statement

the move into the bound may run any number of times, from a pass or a restore, at once or apart; the bound ends with exactly one copy of each snapshot moved.

## .formal

```
move ∘ move = move                                   (idempotent, any interleave)
∀ s :  |at(s, t) ∩ In(g)| ≤ 1
∀ a ∈ In(g) present before move :  move leaves the object at a unchanged
```

## .cases

| case | what is true |
|---|---|
| baseline | first run: each old snapshot gains one copy in the bound |
| boundary | second run: no snapshot gains a second copy; none is changed |
| boundary | a run halts midway, then runs again: it finishes the rest and leaves the moved ones alone |
| boundary | a pass and a restore both start the move at once: the bound still has one copy each |
| boundary | a subject already written fresh into the bound: the move leaves it as is |

## .why

the move rides every pass until it finishes and may be cut off by a sleep, a reboot, or a lost network. if a re-run duplicated or overwrote, the only safe move would be one a human supervises.

## .governs

- `grove.backup.snapshot`

## .relies on

none itemized.

## .backs

none: no release boundary rests on it.
