# i002 — a frozen copy is never written over, and never expires

## .statement

a frozen crew's files in the bucket are never written over, and no rule of time deletes them.

## .cases

| case | what is true |
|---|---|
| baseline | a crew frozen in december and called back in february finds the same bytes |
| boundary | a new tree of the same name is backed up each day beside it: the frozen files are untouched |
| boundary | the crew is called back: the files stay, and the crew counts as awake |
| boundary | the crew is frozen again: a second address, and the first is as it was |
| boundary | the files move to cheaper storage with age: the bytes are the same, and a call back waits for a thaw |

## .why

the daily copies expire on purpose, since the crew itself is still on the grove. for a frozen crew the
bucket has the only copy, so an expiry or an overwrite there is a loss no one asked for.

## .governs

- `tree.freeze`
- `grove.backup.snapshot`

## .relies on

- `[freeze.a003]`
- `[freeze.a006]`

## .backs

none: no release boundary rests on it.
