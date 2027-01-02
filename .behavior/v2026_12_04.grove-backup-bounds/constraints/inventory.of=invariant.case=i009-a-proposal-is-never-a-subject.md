# i009 — a proposal is never a subject

## .statement

a proposal in a grove's intake is never counted, listed, backed up, or restored as one of that grove's own subjects. it becomes a subject only once the grove accepts it.

## .formal

```
∀ g ∈ G, ∀ p ∈ P(g) :  ¬accepted(p)  ⟹  subjects of p ∩ U(g) = ∅
U(g) is derived from In(g) ∪ Old(g) alone;  Intake(g) ∩ (In(g) ∪ Old(g)) = ∅
```

## .cases

| case | what is true |
|---|---|
| baseline | a grove with one proposal waits: its subject list and subject count are as if the proposal were absent |
| boundary | a restore of the whole grove: no proposal is laid on disk |
| boundary | a proposal arrives mid-pass: the pass neither skips nor re-puts a subject because of it |
| boundary | a list of groves: the proposal shows apart, under its grove, with its sender and expiry |
| boundary | the grove accepts it: its subjects now count, list, and restore as the grove's own |

## .why

a peer chose what to offer; the grove did not. a proposal read as a subject would lay a peer's crew onto this box unasked, or let a peer's subjects shadow the grove's own on restore.

## .governs

- `grove.backup.proposal`
- `grove.backup.subject`

## .relies on

none itemized.

## .backs

none: no release boundary rests on it.
