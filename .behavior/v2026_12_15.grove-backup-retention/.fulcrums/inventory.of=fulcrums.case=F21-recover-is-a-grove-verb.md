# F21 — the recover is a grove verb, `rhx grove.backup.recover`, not a hand copy

## .the fork

case 4 and usecase 4 have the commander copy an expired snapshot's noncurrent version back to its key, within 30 days. the vision names the act and no verb. the choice: leave it a hand `aws s3api copy-object --copy-source …?versionId=…` at the admin tier, or a grove verb that finds the version, copies it back, and checks its sha.

## .taken, why

a grove verb, `rhx grove.backup.recover --from <grove> --subject <subject> --day <day> --mode plan|apply`. a hand copy at 3am is the step most likely to pick the wrong version id, and the repo forbids an adhoc path where a skill can carry it. the verb reuses the version list the migration already needs (F19), copies the newest non-marker version before the delete marker back to its key (a PUT: a new current version, untagged, so kept by i007 and classed by the next pass), and compares the copy's sha metadata to the version's. no delete verb is used: the delete marker stays noncurrent and leaves by the same rules.

it needs one more grant on the grove's own bound: `s3:GetObjectVersion`, the read a copy from a version id makes. it goes into the infra dispatch beside the version grants.

## .rework, why clean

one new skill; it reads two seams that the migration already adds.

## .confidence, why 80%

infra may prefer the recover stay an admin act, since it reads old versions. then the verb runs from the admin seat with the same code, and the grove grant drops `s3:GetObjectVersion`.

## .where

`3.3.1.blueprint.product.yield.md`, the recover; `.temp/dispatch.infra-retention-rules.md`, the grant.
