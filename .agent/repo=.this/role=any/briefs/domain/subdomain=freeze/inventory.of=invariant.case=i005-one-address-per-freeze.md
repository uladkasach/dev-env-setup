# i005 — one address per freeze

## .statement

a freeze has one address in the bucket, and no other freeze ever has it.

## .cases

| case | what is true |
|---|---|
| baseline | a crew frozen at a given second has the address of that second |
| boundary | a freeze is cut and run again: what was already sent is reused only where it is that same freeze's |
| boundary | the grove's clock was set back: the new freeze still takes an address later than the last |
| boundary | the same crew is frozen twice: two addresses, and each one whole |

## .why

an address used twice would write one freeze over another, and a half of one could be read as a half of
the other. each would look whole.

## .governs

- `tree.freeze`
- `grove.backup.snapshot`

## .relies on

none itemized.

## .backs

none: no release boundary rests on it.
