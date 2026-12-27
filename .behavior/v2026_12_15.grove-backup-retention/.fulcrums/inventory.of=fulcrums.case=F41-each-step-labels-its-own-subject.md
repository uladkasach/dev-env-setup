# F41 — each step labels its own subject; bulk is an imperative backfill

## .the fork
- (a) a pass-level retag after the upload loop lists the whole bound and labels whatever any subject superseded (the prior design, F32)
- (b) each subject's backup step labels its own subject as its last act; a bulk `git.grove.backup.backfill --mode plan|apply` handles backlogs on demand

## .taken
(b), the wisher's direction. the upload that supersedes a snapshot is the event that settles its label, so the step labels it in the same act, for the timer pass and `git.tree.backup` alike. the timer keeps labels current; no background sweep catches up. a miss (a crash between upload and label, a declined grant) converges on that subject's next step, three hours on; a backlog past the per-subject cap is named in the journal with the backfill command.

## .rework
clean: blueprint only; no code is written yet.

## .confidence
85%. the residue: a subject no step visits again (a deleted tree) keeps whatever labels it had at its last step, which is already correct, since each superseded snapshot was labeled when its successor landed.

## .where
blueprint `### the pass`: `grove_backup_retention_subject_converge`, the step cap; filediff: `git.grove.backup.backfill.sh` and its play.

## .verdict
settled (the wisher, this round).
