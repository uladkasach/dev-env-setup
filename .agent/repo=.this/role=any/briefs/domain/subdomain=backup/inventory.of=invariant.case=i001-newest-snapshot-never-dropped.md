# i001 — newest snapshot never dropped

## .statement

retention never drops the newest snapshot of a subject, whatever its age.

## .cases

| case | what is true |
|---|---|
| baseline | a subject that changes daily: its newest snapshot is kept |
| boundary | a subject untouched for a year: its newest snapshot, a year old, is kept |
| boundary | a grove retired for good: the newest snapshot of each of its subjects is kept |
| boundary | a subject with one snapshot ever: that snapshot is kept |
| boundary | a newer snapshot lands: the prior one is no longer the newest, and falls under i002 |

## .why

a restore reads the newest snapshot. a subject whose newest is dropped cannot be restored at all, and
its unpushed work and clone conversations are lost. a quiet subject is exactly the one an age-only
rule would drop.

## .governs

- `grove.backup.subject`
- `grove.backup.snapshot`

## .relies on

none itemized.

## .backs

none: no release boundary rests on it.
