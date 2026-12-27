# F38 — `frozen` is a tier tag, never pinned

## .the fork
`frozen` landed only on a put, so a quiet tree frozen cold never got it, and the 21-day refresh re-put cold files. options:
- (a) the step converges the tier tag on put or skip, `frozen` is never stale, and only `migrate` is pinned
- (b) keep `frozen` pinned and force a put on each freeze

## .taken
(a). the tag follows the tier, which is one fact, so a rethaw sets `keep` back and a superseded `frozen` classes by its dates; no stale copy stays pinned forever. (b) puts a second copy of bytes the bucket already has, and still leaves a pinned superseded copy.

## .rework
clean: the convergence is one call in the step through the one tag write path.

## .confidence
80%. the deep freeze still writes `frozen` itself; both writers share the run lock.

## .where
blueprint `### the pass`, the subject step and `grove_backup_retention_class_is_pinned`.

## .verdict
best-guess, open to the wisher.
