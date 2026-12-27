# F53 — a whole link in the chain pack is prefixed like a file, and a play proves it

## .the fork
a lane of round i005 reads `--transform='flags=r;s|^|whole/|'` as a rename of regular files alone, so a whole-path link would keep a bare name and the segment's admit would refuse it.
- (a) rework the pack to prefix link names by a second pass
- (b) take GNU tar's own sense of the flags (`r` renames member names of every type; `s` and `h` rename link targets), and prove it with a play

## .taken
(b). the play `prove.grove-backup-chain-link-whole` packs a file and a symlink with the same flags. both land under `whole/`, the link's target stays as written, and `grove_backup_chain_admit` takes the segment. no rework is owed.

## .rework
none.

## .confidence
92%. the play runs the same tar flags on this box.

## .where
`.taken` of r007 of round i005.

## .verdict
best-guess, open to the wisher.
