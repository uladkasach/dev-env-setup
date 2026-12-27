# F56 — the label step is set by the pass entry, and the pack-rules digest names the file that carries the pack rules

## .the fork
- (a) the label step defaults on, and each play that swaps the s3 seam turns it off
- (b) the label step runs where the pass entry sets `GROVE_BACKUP_RETENTION=1`; a caller that sets none labels none
- (c) digest more than `operations.sh`, or move the pack rules to one small file

## .taken
(b). the one production caller of the step is the pass entry (`grove-backup`), which sets the flag; a play opts in where it proves a label. an off default is the safe one for a caller that reaches no tag seam. harm if wrong: a new caller that forgets the flag labels no snapshot, so its snapshots stay unlabeled and kept (toward keep).
the digest stays on `operations.sh` (F28, F39): the pack rules live there, and the grain files carry no rule that decides pack bytes. harm if wrong: a rule added to a grain file moves no digest, so a quiet tree keeps a stale latest object until its next change or refresh. the refresh age (21 days) bounds it.

## .rework
clean: a flag default, or a file split.

## .confidence
65%.

## .where
`.taken` of r011 of round i007.

## .verdict
best-guess, open to the wisher.
