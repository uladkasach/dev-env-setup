# F19 — the migration tags each old version of a key `migrate`, by its version id

## .the fork

today's bucket has every old version of each day's key, untagged (the noncurrent rule `7d AND keep 24` never fires). tags are per version (3.1.1, topic 1, [1][2]). once infra's six tag-filtered rules replace today's rules, an untagged old version matches no rule, so it stays forever: the waste this route exists to cut would stay. the choice: a one-time prefix-wide noncurrent expiry (it would also match `ttl=day` versions once they go noncurrent, and the shorter expiry wins, which cuts the 30-day recovery), or the migration tags each old version `migrate` by its version id, and a one-time rule expires noncurrent `ttl=migrate` at 1 day.

## .taken, why

tag each old version. the act stays the grove's tag and the bucket's rule, like every other expiry here, and it converges: a re-run tags what is left. it needs two more grants on the grove's own bound: `s3:ListBucketVersions` (read) and `s3:PutObjectVersionTagging` with the same `ttl` conditions as the object grant. both go into the infra dispatch beside the grant.

## .rework, why clean

`grove_backup_migrate_plan` and its apply; one more list seam (`grove_backup_s3_list_versions`) and one more tag seam (`grove_backup_s3_tag_version`).

## .confidence, why 75%

that a lifecycle tag filter reads a noncurrent version's own tags is a [SUMP] from the per-version tag fact; the live migration proof (5.3) reads one tagged old version and its expiry a day on before the rules turn on wide.

## .where

`3.3.1.blueprint.product.yield.md`, the migration; `.temp/dispatch.infra-retention-rules.md`, the grant.
