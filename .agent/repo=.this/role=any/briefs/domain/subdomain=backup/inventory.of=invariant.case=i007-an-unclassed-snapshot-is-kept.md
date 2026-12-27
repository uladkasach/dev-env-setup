# i007 — an unclassed snapshot is kept

## .statement

a superseded snapshot that has no retention class yet is kept, for as long as it has none.

## .cases

| case | what is true |
|---|---|
| baseline | a snapshot superseded, and classed in the same pass: falls under i002 |
| boundary | a pass crashes after the new snapshot lands, before the prior one is classed: the prior one is kept |
| boundary | the next pass classes it: from then it falls under i002, aged from its own date |
| boundary | a snapshot from before retention existed: kept, until the migrate classes it (a pass never classes a legacy snapshot) |

## .why

a step that decides what to drop can fail. if its failure drops, a crash loses work; if its
failure keeps, a crash costs only storage until the next pass.

## .governs

- `grove.backup.snapshot`

## .relies on

none itemized.

## .backs

none: no release boundary rests on it.
