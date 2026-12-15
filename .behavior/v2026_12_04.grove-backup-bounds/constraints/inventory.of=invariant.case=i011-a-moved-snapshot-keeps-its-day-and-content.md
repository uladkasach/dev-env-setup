# i011 — a moved snapshot keeps its day and content

## .statement

a snapshot moved into the bound, or from an intake into the bound, keeps the day it was taken and its content fingerprint. a move never makes a snapshot newer, older, or different.

## .formal

```
∀ s, s' :  s' = move(s)  ⟹  day(s') = day(s)  ∧  sha(s') = sha(s)
∀ chain c :  move(c) keeps its base and every segment, in order
```

## .cases

| case | what is true |
|---|---|
| baseline | a subject last changed on 2026-11-30, moved on 2026-12-05: its snapshot still reads 2026-11-30 |
| boundary | the pass after the move: an unchanged subject matches its moved snapshot and is not written again |
| boundary | a conversation chain: its base and every segment move together, in order; the chain continues where it stopped |
| boundary | a proposal accepted: each subject keeps the day the sender took it |

## .why

retention keys on the day a snapshot was taken (i002, i003); a move that re-dates resets each subject's history and costs a full re-upload of the fleet for no new content.

## .governs

- `grove.backup.snapshot`

## .relies on

none itemized.

## .backs

none: no release boundary rests on it.
