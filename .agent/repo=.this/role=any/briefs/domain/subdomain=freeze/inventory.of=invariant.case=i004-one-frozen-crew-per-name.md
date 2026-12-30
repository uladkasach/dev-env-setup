# i004 — one frozen crew per name

## .statement

one name has at most one frozen crew on the grove, and at most one in the backup.

## .cases

| case | what is true |
|---|---|
| baseline | a crew sleeps, and no other of its name does |
| boundary | a new tree is made at the name of a crew that sleeps on the grove, and is to be frozen below cool: refused, both branches named |
| boundary | a new tree has the name of a crew that sleeps in the backup, and is to go to deep: refused, both branches named |
| boundary | one sleeps on the grove and one in the backup: the one on the grove wakes first, and the other is named |
| boundary | a crew was called back: its old freeze is over, and counts no more |

## .why

a crew is called back by its name alone. two under one name would make each call back a guess, and the
wrong one would be laid over the right one's path.

## .governs

- `tree.freeze`
- `tree.tier`

## .relies on

none itemized.

## .backs

none: no release boundary rests on it.
