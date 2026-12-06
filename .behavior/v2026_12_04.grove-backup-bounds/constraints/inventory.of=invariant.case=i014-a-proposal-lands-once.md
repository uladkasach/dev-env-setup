# i014 — a proposal lands once

## .statement

a grove accepts a proposal at most once. each subject of an accepted proposal lands in the grove's bound and on its disk once, and an accept that runs again changes naught.

## .formal

```
accept ∘ accept = accept
∀ p ∈ P(g), ∀ u ∈ p :  |copies of u in In(g)| ≤ 1
expired(p)  ⟹  ¬accept(p)
∀ u ∈ p :  path(u) ∈ paths(U(g))  ⟹  u is refused and named, never laid over the grove's own
```

## .cases

| case | what is true |
|---|---|
| baseline | a proposal of 3 subjects is accepted: 3 subjects join the grove |
| boundary | the accept halts midway, then runs again: the rest land; none lands twice |
| boundary | the same proposal is accepted a second time: no effect |
| boundary | a proposal past its expiry: it can no longer be accepted, and the grove says so |
| boundary | the grove already has a subject of the same path: the accept refuses that subject and names it, never overwrites |

## .why

a doubled accept lays a crew twice or overwrites the grove's own newer work with the sender's older copy.

## .governs

- `grove.backup.proposal`

## .relies on

- `a006-a-peer-may-drop-into-an-intake-and-read-naught`

## .backs

none: no release boundary rests on it.
