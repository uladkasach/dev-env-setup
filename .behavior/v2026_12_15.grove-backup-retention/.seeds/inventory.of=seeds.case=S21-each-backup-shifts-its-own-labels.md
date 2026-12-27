# S21 — each backup shifts its own labels; a backfill does bulk

## .said

why would it be a nightly backup pass ? is there a more reliable way to do that than a nightly pass ? e.g., nightly pass is the backup, but each backup also operates on its tree, so we should never have the nightly pass need to catch anything ? or what

i'd like us to be more proactive rather than reactive, knawmean?

ok, then yeah, why wouldnt each backup simply do the label shifts on the tree it touches (part of the per tree operations)

and then we just have a backfill one which operates in bulk when needed, with plan and apply modes, imperatively

so the regular cron proactively maintaines the labels

## .settled

- each subject's backup step shifts that subject's labels as its last act; no pass-level retag sweeps after the loop
- the timer keeps labels current; it never catches up in bulk
- bulk work is `grove.backup.backfill`, imperative, `--mode plan|apply`, run when needed
- F32 is overruled; F41 records the design

## .landed

| artifact | where |
|---|---|
| `grove_backup_retention_subject_converge`, the per-subject cap | `3.3.1.blueprint.product.yield.md`, the pass |
| `grove.backup.backfill`, its play, the step-labels play | `3.3.1.blueprint.product.yield.md`, filediff |
| F32 | overruled |
| F41 | settled |
