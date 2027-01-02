# i015 — a crew runs on one grove

## .statement

once a crew's transfer is accepted, it runs on the grove that accepted it and on no other. the sender's copy stops and leaves the sender's backups.

## .formal

```
∀ c, ∀ t :  |runs(c, t)| ≤ 1,  save a named gap between accept and the sender's stop
accepted(transfer(c, X → Y)) at t₀  ⟹  eventually runs(c, t) = { Y }
¬accepted(transfer(c, X → Y))      ⟹  runs(c, t) ⊆ { X }
```

## .cases

| case | what is true |
|---|---|
| baseline | a crew moves from grove X to grove Y: after the accept, it runs on Y alone |
| boundary | the proposal sits unaccepted: the crew still runs on X |
| boundary | the proposal expires: the crew still runs on X; naught moved |
| boundary | the accept succeeds, X has not yet stopped its copy: the gap is named until X stops it |

## .why

two live copies of one crew both commit and both back up; their work diverges and one side's work is lost at the next merge or restore.

## .governs

- `grove.crew`

## .relies on

none itemized.

## .backs

none: no release boundary rests on it.
