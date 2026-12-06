# i008 — a grove writes only its own bound

## .statement

every snapshot a grove writes lands in that grove's own bound. a grove never writes a snapshot into another grove's bound, nor outside any bound.

## .formal

```
∀ g ∈ G, ∀ a :  put(g, a)  ⟹  a ∈ In(g)  ∨  (∃ h ≠ g : a ∈ Intake(h) ∧ a is an offer from g)
```

## .cases

| case | what is true |
|---|---|
| baseline | a pass writes a dated subject: it lands in the grove's own bound |
| boundary | a pass writes a conversation chain segment: same bound, same rule |
| boundary | a grove offers a crew to a peer: the offer lands in the peer's intake, never in the peer's own bound (i009) |
| boundary | the first pass after release: the move copies each old snapshot into the grove's own bound, never elsewhere |

## .why

a peer's bound is the peer's record of its own work. a stray snapshot there would restore onto the wrong box, or read as the peer's own subject; a snapshot outside any bound sits where no grant, retention, or purge expects it.

## .governs

- `grove.backup.snapshot`

## .relies on

- `a001-the-bucket-refuses-a-stray-key`

## .backs

- `g001-every-key-takes-an-allowed-shape`
