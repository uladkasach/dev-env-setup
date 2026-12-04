# i004 — snapshot address never changes

## .statement

once a snapshot is written, its address never changes. its retention class, and where in its life it
is, change around it; the address does not.

## .cases

| case | what is true |
|---|---|
| baseline | a snapshot superseded: same address, now in a retention class |
| boundary | a snapshot moved to slower, cheaper retrieval: same address |
| boundary | a snapshot overwritten on its own day: same address, newer content |
| boundary | a reference to a snapshot taken a year ago: it still reaches that snapshot, or the snapshot was dropped by i002 |

## .why

a reference outlives the moment it was taken: a restore plan, a list a human saved, an eval that
cites a point in time. an address that moves strands each one, and a move can fail half done,
which leaves a snapshot at two addresses or none.

## .governs

- `grove.backup.snapshot`

## .relies on

none itemized.

## .backs

none: no release boundary rests on it.
