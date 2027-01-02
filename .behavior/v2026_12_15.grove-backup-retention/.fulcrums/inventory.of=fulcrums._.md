# inventory.of=fulcrums

| case | title | rework | status | confidence |
|---|---|---|---|---|
| F1 | windows: day 7d, week 31d, month forever, archive at 30d | clean | settled (S20, S23) | — |
| F2 | the migration lets go of all history but each subject's last usable snapshot | clean | best-guess | 90% |
| F3 | a chain carries its span (21d) as margin on its own tag values (`ttl=day.chain` 28d, `ttl=week.chain` 52d), never on the day and week windows | clean | settled (S20) | — |
| F4 | a hibernated grove's keeper set (every subject's newest) may alone spend the $1 a year bar; drop month snapshots or keep fewer subjects | clean | best-guess | 50% |
| F5 | the refresh drops from 80 days to 21, so a live grove's keepers stay in `STANDARD` | clean | best-guess | 80% |
| F6 | tags, not a fixed `latest` key with prefix-expired history | dirty | best-guess | 85% |
| F7 | a frozen keeper tags `ttl=frozen`: `GLACIER_IR` at 30 days, `DEEP_ARCHIVE` at 365 | clean | settled (S15) | — |
| F8 | a frozen tree keeps no credential: cold and deep carry the unit alone, no local residue | clean | settled (S15) | — |
| F9 | this route builds the freeze and rethaw operations, not only the seam | clean | settled (S16) | — |
| F11 | the route stays nano with the freeze inside it | dirty | overruled (S19): mini | — |
| F10 | a tree removed with no ledger entry keeps its keeper forever (toward keep) | clean | best-guess | 60% |
| F12 | a frozen tree's newest chain carries `ttl=frozen` too | clean | best-guess | 75% |
| F13 | a freeze to a tier above the tree's own refuses, and names the rethaw | clean | best-guess | 85% |
| F14 | the put lands untagged via `s3 cp`, then one tag call sets `ttl=keep` | clean | best-guess | 90% |
| F15 | "same week" is the iso week, monday first, in utc | clean | best-guess | 85% |
| F16 | idle days count from the newest of the HEAD log and the crew transcripts | clean | best-guess | 70% |
| F17 | cold removes the tree through git: dir and admin entry go, the branch stays | clean | best-guess | 80% |
| F18 | the pack pins no file mtimes; a rethaw then re-freeze packs one new snapshot | clean | best-guess | 85% |
| F19 | the migration tags each old version `migrate` by version id (two more grants) | clean | best-guess | 75% |
| F20 | a peer's `--list` shows no class; the class is the peer's own record | clean | best-guess | 80% |
| F21 | the recover is a grove verb (`git.tree.backup.recover`), one more grant: `s3:GetObjectVersion` | clean | best-guess | 80% |
| F22 | "rules on" is read from the bucket's lifecycle config once a day (grant: `s3:GetLifecycleConfiguration`) | clean | best-guess | 80% |
| F23 | a cold tree's chain rides the bucket (chain step before the dir goes), not the cold file | clean | best-guess | 80% |
| F24 | the new bash functions take positional args, as every bundle function does (a named-args sweep is a dream) | clean | disputed (arch-smell-scopeleaks r005, arch-opport-decomposition r004) | 70% |
| F25 | new bash functions carry a sanctioned verb, last; a plural noun reads all | clean | best-guess | 75% |
| F26 | the freeze and the pass are one bounded context, tree backup; the ledger lives in `grove.backup.tree.sh` (amended by F28), reached by a declared surface | clean | disputed (arch-smell-scopeleaks r005, i002) | 70% |
| F27 | `ttl=migrate` keeps 30 days noncurrent (i005, i006), the old same-day versions too, once | clean | best-guess (enroll-blueprint-behavior-intent r012) | 85% |
| F28 | the tree grain (step, ledger, cold subjects) is its own declared asset outside the digest, loaded after `ops`; one release | clean | best-guess (enroll-blueprint-arch-defects r011) | 80% |
| F29 | the stray guard runs before the crew stop, less the crew pane descendants read from its ducts | clean | best-guess (enroll-blueprint-behavior-intent r012) | 70% |
| F30 | three l3 nitpicks kept as written: put-time `keep`, one run lock, a version thaw twin | clean | disputed (enroll-blueprint-arch-defects r011) | 75% |
| F31 | a put date is the earlier of the key day and the `lastmod` day, so a clock ahead and a recover each rank true; a clock behind is caught loud by the pass's clock check | clean | best-guess (r011 at i008, i009) | 75% |
| F32 | the tag record reconcile loop stays; a class-at-supersession path would still owe a backlog sweep | clean | overruled (S21; F41 records the per-subject convergence design; first disputed in enroll-blueprint-arch-defects r011 i008) | — |
| F33 | the restore lays a named day (`--day`), the recover's way back onto a box | clean | best-guess (enroll-blueprint-arch-defects r011 i009) | 80% |
| F34 | newest is the restore's two rules (`units_latest`, `chain_segs`), never a third; a baseless stamp is never newest | clean | best-guess (r011, r012 at i009) | 85% |
| F35 | four additions stay (`--subject`, `skipped_by`, `rules_on`, the ready rung), each answers a harm a review found | clean | disputed (enroll-blueprint-arch-defects r011 i010) | 80% |
| F36 | legacy (put before `retention_since`) is the migrate's alone; the pass never classes it | clean | best-guess (enroll-blueprint-behavior-intent r012 i010) | 80% |
| F37 | a grove with no box is let go after a proof: `git.forest.backup.migrate --grove <slug>`, admin tier | clean | settled (S23) | — |
| F38 | `frozen` is a tier tag the step converges on put or skip, never pinned; a superseded `frozen` classes by its dates | clean | best-guess (enroll-blueprint-arch-defects r011 i011) | 80% |
| F39 | two releases: A is retention + migration (step ttl `keep`), B is the freeze; B edits no `ops`, so no second repack | clean | best-guess (enroll-blueprint-arch-defects r011 i012) | 75% |
| F40 | a `week` snapshot's month is 31 days | clean | settled (S23) | — |
| F41 | each step labels its own subject at the upload that settles it; bulk is an imperative `git.grove.backup.backfill` | clean | settled (wisher) | — |
| F42 | one namespace split by subject: `git.tree.backup` · `git.grove.backup` · `git.forest.backup` | clean | best-guess (S22, S23) | 75% |
| F43 | `kept` → `retained`, `refused` → `unclassed` in the render | clean | best-guess (audit) | 80% |
| F44 | the proof receipt sits in the bound at `.proof/`, untagged, skipped by every snapshot read | clean | best-guess (audit) | 80% |
| F45 | a clock off, a decline past 7 days, or a tag fault fails the unit; every backup still lands | clean | best-guess (audit) | 75% |
| F46 | the proof checks every keeper's head and hashes the bytes of two | clean | best-guess (audit) | 80% |
| F47 | the freeze ledger is one file per tree | clean | best-guess (audit) | 85% |
| F48 | the deep freeze calls the one-tree step, not the `git.tree.backup` skill | clean | best-guess (audit) | 80% |
| F49 | peer concerns in code this stone did not change are disputed by name, not reworked | clean | best-guess (peer round i001) | 72% |
| F50 | concerns the route already gates, or an earlier stone approved, stay disputed by name | clean | best-guess (peer round i002) | 70% |
| F51 | the grain splits of whole-file operations are a tracked follow-up; the release A gaps are deferred, each with its harm: the `.bad` set-aside (a bad record costs one drift read) · a chain's older days in the recover and `restore --day` (the newest chain restores whole) · the recover takes no pass lock (one idempotent copy) · no own play for `retag-converges`, `chain-tagged-whole`, `tag-grant-absent`, `clock-check` (their claims sit in `step-labels`, `retention-journey`, `drift-adopts`) · no play for the ready rung (phase 12 reads it live) | clean | best-guess (peer round i003) | 65% |
| F52 | the release A reads and proofs that wait for phase 11 and 12 are tracked deferrals, each with its harm: `get --list` has no retention class column, legend, or `❄` (a human reads the class from `--days`) · the status line has no counts and the cap stops with no journal line (the backfill plan names every unlabeled snapshot) · the migration proof reads no keeper tag or chain gap (the migrate apply tags each keeper) · the lifecycle-parity claims need infra's rule source (phase 11) · the ready rung reads the record from the box, not through the backup reader · the recover text has no sha, big-version size, or expiry date · no `fault` field in the status record | clean | best-guess (peer round i004) | 60% |
| F53 | a whole link in the chain pack is prefixed like a file, and a play proves it | clean | best-guess (peer round i005) | 92% |
| F54 | the admin forms reach by the bucket and the credential, and tag through a tag-only scope over the grove's prefix | clean | best-guess (peer round i006) | 80% |
| F55 | the migrate plan's bytes, the proof's depth, the live tag smoke, the parity check, and the grain splits are tracked deferrals, each with its harm and gate | clean | best-guess (peer round i007) | 65% |
| F56 | the label step is set by the pass entry, and the pack-rules digest names the file that carries the pack rules | clean | best-guess (peer round i007) | 65% |
| F57 | a play's snap is the demo of a release A critipath, and an alterpath stays itemized | clean | best-guess (peer round i001 of 5.3) | 70% |
| F58 | the live-service proof and four off-ladder items wait on a grove and the human, each with its gate | clean | best-guess (peer round i002 of 5.3) | 65% |
| F59 | the freeze is release B, and the base reorg's test edits carry named proofs; the dox carve-out is the item for the human to verify | clean (freeze), dirty-ish (dox carve-out) | best-guess (peer round i007 of 5.3) | 55% |