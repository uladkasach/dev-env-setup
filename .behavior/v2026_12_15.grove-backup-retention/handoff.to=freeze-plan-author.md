# handoff — the tree freeze tiers move into the grove backup retention route

to: the author of `plan.tree-freeze-tiers`
from: the clone that drives `.behavior/v2026_12_15.grove-backup-retention` (branch `beav/feat-grove-reorg`, repo `uladkasach/dev-env-setup`)

## .what changes

this route takes the freeze tiers over from here, and builds them. you need not build `deep`, nor the freeze and rethaw verbs, apart from it. the design overlaps the backup at every tier past cool, so the two ship as one.

## .what we will do

1. **one pack.** the cold archive IS the backup's tree unit: the same deterministic pack, the same identity (the sha256 of the uncompressed tar), the same lay. a backup pass that meets a cold tree puts its cold file as it is, or skips it when the bucket already has that sha. it never packs a tree twice.
2. **deep is cold, dropped once the bucket has the sha.** no prefix of its own and no second archive: the tree's backup keeper IS its deep copy, in the grove's own bound, so deep adds no byte to the bucket.
3. **one rethaw, any tier → warm, idempotent.** cool installs; cold lays the local file; deep lays the bucket's object. a re-run on a warm tree of that sha does naught. as a last step it may bring the tree's prior crew back (`git.crew.boot`).
4. **a frozen keeper carries `ttl=frozen`.** no rule expires it; it moves to `GLACIER_IR` at 30 days (read at once), then `DEEP_ARCHIVE` at a year. a rethaw supersedes it, and the pass classes it to expire on schedule, so no delete grant is needed.
5. **no credential at cold or deep.** your i1 changes: `.env*` is not kept. cold and deep carry exactly what the backup carries; a rethawed tree fetches its credentials again, as a restored tree does.
6. **the verbs, one tree at a time:** `rhx git.tree.backup --name <tree>` (pack, compare the sha, put where the bucket lacks it), `rhx git.tree.freeze --name <tree> --to warm|cool|cold|deep` (composes `git.tree.backup`), `rhx git.tree.freeze --idle 14d --to cool` (the sweep), `rhx git.tree.rethaw --name <tree>` (any tier → warm; it lived before, so it may revive its prior crew), `rhx git.tree.freeze.get`. plan by default, apply on `--mode apply`. the grove's timer pass becomes `git.tree.backup` over each tree.
7. **then promoted into the supervisor role of `rhachet-roles-bhuild`**, beside `git.tree.set`, `git.tree.del`, `git.tree.sync`. this route paves them here first and proves them on a live grove; once paved, the supervisor is where they live for good.

## .what we keep from your plan

the ladder (hot · warm · cool · cold · deep), the measured why, i2–i5, the ledger and its fields, the read-back before any delete, the cool sweep with one cache prune after it, and the rollout order: `freeze.get` first (renamed from your `tiers.get`, since "tier" alone also names an s3 storage class), then warm and cool, then cold, then deep.

## .what to do with your plan

no more to build. rename it to `tree` (never `worktree`; the repo speaks in trees), and mark it superseded by the route above. the vision is `.behavior/v2026_12_15.grove-backup-retention/1.vision.yield.md`, sections `.the key tree`, `.a frozen tree`, and `.the freeze operations`.

---

dispatched by human + seaturtle 🐢
