# i006 — no grove can erase past recovery

## .statement

no grove can make any snapshot unrecoverable: not its own, not another grove's. the most a grove can
do is cause a snapshot to leave view, and i005 then keeps it recoverable.

## .cases

| case | what is true |
|---|---|
| baseline | a grove backs up its subjects: it writes snapshots, and erases none |
| boundary | a compromised grove marks its own newest snapshot for drop: the snapshot leaves view, and is recoverable for 30 days |
| boundary | a compromised grove asks to erase a snapshot outright: refused |
| boundary | a compromised grove asks to erase a recoverable snapshot: refused |

## .why

a backup is worth what survives the worst day of the machine it protects. a grove that can erase
its backup takes its backup down with it when it is compromised, which is the one day the backup
is needed.

## .governs

- `grove.backup.snapshot`

## .relies on

none itemized.

## .backs

none: no release boundary rests on it.
