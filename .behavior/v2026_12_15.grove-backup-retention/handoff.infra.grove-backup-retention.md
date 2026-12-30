# handoff: ahbode/infrastructure · grove backup retention

📌 owned by the human; what `ahbode/infrastructure` and this repo owe each other for the grove backup bucket. their change is #176; their list is #186.

## .the shape

a tree is two whole files. its **contribution** is what the crew made on top of origin's main: commits, edits, new files. its **conversation** is what the crew said. "tree" means both. no chains.

## .every key a grove writes in `bound=inside/`

`<tree>` = `user=<u>/org=<o>/repo=<r>/tree=<t>`. a main clone is the tree named for its repo.

| key | what | tag |
|---|---|---|
| `<tree>/date=<YYYY-MM-DD>.tar.gz` | the contribution | `keep`, `day`, `week`, `month` |
| `<tree>/actors/date=<YYYY-MM-DD>.tar.gz` | the conversation | the same |
| `user=<u>/home=<name>/date=<YYYY-MM-DD>.tar.gz` | a home dir; `.claude` was a chain, and is one whole file from here on | the same |
| `user=<u>/org=<o>/repo=<r>/setaside=<name>/date=<YYYY-MM-DD>.tar.gz` | a tree set aside as it was removed | the same |
| `user=<u>/org=<o>/orphan=<name>/date=<YYYY-MM-DD>.tar.gz` | a dir whose clone is gone | the same |
| `<tree>/freeze=<YYYY-MM-DDTHHMMSSZ>/contribution.tar.gz` | a frozen tree | `frozen` |
| `<tree>/freeze=<YYYY-MM-DDTHHMMSSZ>/conversation.tar.gz` | a frozen tree | `frozen` |
| `<tree>/freeze=<YYYY-MM-DDTHHMMSSZ>/crew.json` | **the record of a frozen tree** | none, ever |
| `<tree>/freeze=<YYYY-MM-DDTHHMMSSZ>/rethaw.json` | the record that it came back | none, ever |
| `.proof/migration.json` | the migration's receipt | none |

- a crew brought back on a grove that replaced its own puts `rethaw.json` at the same path under the new grove's prefix
- ⚠️ the two records carry no tag on purpose. they are read to tell whether a tree is frozen, so they must never expire, and never go to a class that takes hours to read. **be sure no rule without a tag filter cools an untagged object under `/freeze=`**
- **a grove that replaces another reads its frozen trees where they are**, under the old prefix, and copies none of them. so it needs `s3:GetObject` there, granted today, and naught more. ⚠️ **keep the old prefix readable by its successor until a human says that grove's backups may go.** a crew that slept through two replacements is copied over by hand
- each put sends its sha256, and s3 refuses other bytes
- a file past 5 GB goes up in parts, each with its own sha256. `s3:PutObject` covers the parts. a cut upload can leave parts that no list shows, and a grove has no verb to end one, so one rule is wanted: end an unfinished upload after a day

## .the order

1. this repo deploys the code with no chains, and says so. infra reads the box's puts
2. this repo writes each old chain out as one whole conversation file, and proves it, while the timer runs on. no chain goes
3. infra applies #176: the grant, and every key by name. the expiry rules are off
4. this repo tags the old chains `migrate`, tags any tree frozen before the grant, migrates the rest, and proves it: `rhx git.forest.backup.migration.get` reads ✓
5. the human says go, and the rules turn on
6. 31 days on, the bill is read again. then `migrate` leaves the grant

## .the asks

### A1 · the grant, on each grove's own `bound=inside/`

- `s3:PutObjectTagging`, `s3:GetObjectTagging`, `s3:PutObjectVersionTagging`, `s3:GetObjectVersionTagging`
- condition on each tag write: the one tag key is `ttl`, its value one of `keep`, `day`, `week`, `month`, `migrate`, `frozen`. **no chain value**
- `s3:ListBucketVersions`, `s3:GetObjectVersion`, and `s3:RestoreObject` on a version
- `s3:GetLifecycleConfiguration` on the bucket
- deny both tag writes where `s3:ExistingObjectTag/ttl` is `migrate` and `s3:RequestObjectTag/ttl` is not
- still no delete verb
- old chains sit in `bound=inside/` too, so the same grant reaches them
- the admin tags a gone grove's backups, by its whole prefix

### A2 to A6 · the rules, off until the human says go

| tag | current expires | cools |
|---|---|---|
| `day` | 7 days | never |
| `week` | 31 days | never |
| `keep`, `month` | never | the slow archive at 30 days |
| `frozen` | never | `GLACIER_IR` at 30 days, the slow archive at 365 |
| `migrate` | 1 day | never |

- every old version leaves at 3 days, by one rule for the whole bucket. that keeps the 3 days of undo
- a lone delete marker is removed
- per grove, the old address `grove=<slug>/user=` empties once its migration reads ✓

## .what looked like build output

| what infra saw | what it is | verdict |
|---|---|---|
| near 98 MB, on some eight trees | compiled `*.bc` binaries, up to 132 MB a tree over 31 trees | **left out**, from the next deploy |
| near 35 MB, a web app | `.artifact/`, the zip a deploy builds, up to 85 MB a tree | **left out**, from the next deploy |
| near 35 MB, a service | `.yalc/`, a package no registry has | rides |
| 124 MB, on nearly every pass | 110 MB of commits that origin's main lacks | rides: it is the crew's work. it ends when that branch lands, or its crew is frozen |

## .the answers owed

reply with the policy line that proves each.

| id | the claim | needed by |
|---|---|---|
| a004 | the purge of the old address spares a snapshot not yet moved | before the purge |
| a005 | the newest snapshot stays out of the slow archive while its grove lives | before the rules |
| a006 | a peer may drop into an intake and read naught | before the intake ships |
| a007 | an untagged object under `/freeze=` never cools and never expires | before the rules |
| a009 | a grove's role may put, copy to, and delete under its own `grove=<g>/` **alone**. a put at another grove's prefix is `AccessDenied` | before a second remote grove: a crew called back runs an install from its pack, so whoever can write there could run code here |

the source specs: `3.3.1.blueprint.product.yield.md` here, and in `.behavior/v2026_12_27.grove-freeze-and-deferred/`.
