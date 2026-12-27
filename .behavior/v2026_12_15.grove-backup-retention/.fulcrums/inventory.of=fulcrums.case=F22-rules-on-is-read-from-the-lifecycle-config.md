# F22 — "rules on" is read from the bucket's lifecycle config, once a day

## .the fork

uc.6 and vision case 5 have `grove.backup.get` say 🌙 "the rules are off" while infra's grant is live and its rules are not. a grove has no way to know that today. the choice: read the bucket's lifecycle config (`get-bucket-lifecycle-configuration`, one more grant), or infer from evidence (a `ttl=day` snapshot still current a day past its window means the rules are off), which needs no grant but is blind for the first ten days and reads "off" on a grove that has not yet aged a day snapshot.

## .taken, why

read the config. it answers the question asked, on the first day, with no inference. the pass reads it at most once a day beside the drift read, writes `rules_on` and the rule ids it saw into `status.json`, and `get` reads the status. the grant is `s3:GetLifecycleConfiguration` on the bucket. the config names every grove's rules, and they are tier-filtered tag rules with no secret in them, so a read of them leaks naught.

## .rework, why clean

one communicator (`grove_backup_s3_lifecycle_get`) and one status field. a switch to inference later changes that one function.

## .confidence, why 80%

infra may decline a bucket-level read for a grove role. then the inference path is the fallback, and `get` says "rules: not yet observed" until a day snapshot ages.

## .where

`3.3.1.blueprint.product.yield.md`, the pass's status write and `grove.backup.get`; `.temp/dispatch.infra-retention-rules.md`, the grant.
