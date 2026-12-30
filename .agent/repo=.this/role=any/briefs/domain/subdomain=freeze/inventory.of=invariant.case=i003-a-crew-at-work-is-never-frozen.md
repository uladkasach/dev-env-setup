# i003 — a crew at work is never frozen

## .statement

a crew that is at work, that someone types to, or whose activity cannot be read, is never frozen. it is
left exactly as it was, and named.

## .cases

| case | what is true |
|---|---|
| baseline | each clone of the crew rests, and no one typed lately: it may be frozen |
| boundary | one clone of two is in the middle of a turn: the crew is refused |
| boundary | a human has a prompt half typed: the crew is refused, and told to send it, clear it, or skip it |
| boundary | a clone runs and says no word on whether it works: refused, never taken for idle |
| boundary | a clone waits on an answer of a human: that is rest, by how long it waited |
| boundary | every clone crashed: no one is at work, so it is frozen like any other |

## .why

a freeze ends each clone. in the middle of a turn that loses the turn, and in the middle of a prompt it
loses what a human wrote. a sweep takes tens of crews with no one there to stop it.

## .governs

- `tree.freeze`
- `tree.crew`

## .relies on

- `[freeze.a001]`
- `[freeze.a005]`

## .backs

none: no release boundary rests on it.
