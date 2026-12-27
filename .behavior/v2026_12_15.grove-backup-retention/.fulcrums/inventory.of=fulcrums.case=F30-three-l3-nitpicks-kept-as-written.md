# F30 — three structural nitpicks kept as written

## .the fork

the l3 arch reviewer (r011) offered three simplifications, each graded a nitpick.

1. one tag site: the put stays retention-blind and only the retag writes `keep`
2. a per-subject lock for the per-tree acts, the bucket-wide lock for migrate and the retag
3. extend `grove_backup_s3_thaw` with an optional version id, not a twin in the version seam file

## .taken: keep each as written

1. the approved vision tags `keep` at each put (`1.vision.yield.md`, `ttl=keep`: "every put"), and F14 keeps that as put-then-tag. with the tag at the put, a fresh newest is never untagged between passes, and the decline shows on the first pass. the deep freeze's `frozen` rides the same path, so the step needs no second notion of "cold"
2. a recover has 30 days; a pass blocks it for minutes to hours, under 1% of its window. per-subject locks would split one writer guarantee into two, and the pass's retag across subjects would need both kinds. one lock, `-n`, with a ✋ that names the active pass, is the smaller surface
3. the version seams serve only migrate and recover, and they live outside `ops` and its digest (the version seams note). a version arg on `_thaw` would edit `ops` for a caller the pass never has

## .rework: clean

each is local: a call site, a lock path, or one function.

## .confidence: 75%

## .where

`3.3.1.blueprint.product.yield.md`: the put path, `.the lock`, the version seams.

## .verdict

open.
