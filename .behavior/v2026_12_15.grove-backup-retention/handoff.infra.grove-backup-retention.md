# handoff: ahbode/infrastructure · grove backup retention

📌 owned by the human; the asks of `ahbode/infrastructure` for the grove backup bucket, `provision/aws.infra/account=camp/resources.s3.ts`.

## .the goal

what persists adds about $1 a year to the bill, never $1 a day. today the bucket keeps every snapshot, plus old versions of each day's key.

## .measured on the real bucket, 2026-12-24, from the hetzner grove's own seat

- 42,980 current objects, 692 GB: 640 GB in `STANDARD`, 52 GB in `GLACIER_IR`. old versions are not in that count: the grove may not list them
- on a full day the hetzner grove puts 22 to 31 GB of new current objects
- the chain key shape is admitted, and a copy from the old address into `bound=inside/` lands with an equal sha. **a002 and a003 are answered; infra owes no reply on them**
- the verbs of A1 were asked of s3, and **each one asked is denied today**. two were not asked: the tag write by version id, and the restore of a version

## .what blocks what

| ask | blocks |
|---|---|
| **A1, the grant** | **the one ask that blocks now**: no tag can be written, so no grove can migrate |
| A2 to A6, the rules | the bill cut. they stay **off** until the human says go |
| A7 | the close of the migration |

## .the order

1. infra lands the grant (A1), for the hetzner grove first. rules off.
2. the hetzner grove migrates and proves it. then each other grove.
3. the human reads `rhx git.forest.backup.migration.get`. every grove ✓ → the human asks for the rules (A2 to A6).
4. 31 days on, the bill is read again. then infra removes `migrate` from the grant (A7).

## .the asks

### A1 · the grant, on each grove's own `bound=inside/`

- `s3:PutObjectTagging`, `s3:GetObjectTagging`, `s3:PutObjectVersionTagging`, `s3:GetObjectVersionTagging`
- condition on each tag write: the one tag key is `ttl`, its value one of `keep`, `day`, `week`, `day.chain`, `week.chain`, `month`, `migrate`, `frozen`
- `s3:ListBucketVersions`, `s3:GetObjectVersion`, and `s3:RestoreObject` on a version
- `s3:GetLifecycleConfiguration` on the bucket
- deny both tag writes where `s3:ExistingObjectTag/ttl` is `migrate` and `s3:RequestObjectTag/ttl` is not
- still no delete verb
- the admin tier gets the same tag writes on every bound, for a grove with no box; it goes with A7

### A2 · expiry, each rule filtered by tag

| tag | current expires | noncurrent expires |
|---|---|---|
| `ttl=day` | 7 days | 3 days |
| `ttl=week` | 31 days | 3 days |
| `ttl=day.chain` | 28 days | 3 days |
| `ttl=week.chain` | 52 days | 3 days |
| `ttl=keep` | never | see A4 |
| `ttl=month`, `ttl=frozen` | never | no rule |

⚠️ no prefix-wide noncurrent rule on the bound: where two rules overlap, s3 takes the shorter, which would cut the 3-day recovery.

### A3 · archive

- `ttl=keep`, `ttl=month` → `DEEP_ARCHIVE` at 30 days, in place of `GLACIER_IR` at 30 and `DEEP_ARCHIVE` at 180
- `ttl=frozen` → `GLACIER_IR` at 30 days, `DEEP_ARCHIVE` at 365
- `day`, `week` and their chain values never transition
- each transition carries an `ObjectSizeGreaterThan` filter

### A4 · overwrites

a `ttl=keep` noncurrent version expires at 1 day, in place of `7 days AND keep 24`. a day's key never gathers 24 newer versions, so today no overwrite ever leaves.

### A5 · delete markers

remove a lone delete marker on the bound, with no tag filter.

### A6 · the migration's one-time rules

- `ttl=migrate`: current expires at 1 day, noncurrent at 3 days
- per grove, the old lane `grove=<slug>/user=`: current at 1 day, noncurrent at 3 days. on for a grove only once its proof reads no keeper left there

### A7 · once every grove is proven and the 31-day bill is read

remove `migrate` from the grant's value set, and the admin tier's tag writes with it. the two `ttl=migrate` rules stay on.

## .the answers owed

reply with the policy line that proves each.

| id | the claim | needed by |
|---|---|---|
| a004 | the purge of the old address spares a snapshot not yet moved | before the purge |
| a005 | the newest snapshot stays out of archive while its grove lives | before the rules |
| a006 | a peer may drop into an intake and read naught | before the intake ships |

## .what to send back

1. which of A1 to A6 already stand on infra main
2. the answers above
3. the day A1 lands, so the hetzner grove can be proven the same day

the source spec: `3.3.1.blueprint.product.yield.md`, `## infra dispatch`; `1.vision.yield.md`, `what infra owns`.
