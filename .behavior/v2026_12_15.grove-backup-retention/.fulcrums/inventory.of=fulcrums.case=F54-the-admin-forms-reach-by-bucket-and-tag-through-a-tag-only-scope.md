# F54 — the admin forms reach by the bucket and the credential, and tag through a tag-only scope

## .the fork
the admin forms (`git.forest.backup.migrate`, `git.forest.backup.migration.get`, `git.grove.backup.migration.verify --grove`) act on a grove that has no box. two seams assumed a box:
- the reach check read the box's own grove name; the admin seat names its grove by `--grove`
- the tag seams asserted the grove's bound, so an old-lane key the admin form means to tag was refused (rc 7)

options:
- (a) a second set of admin tag seams that skip the assert
- (b) one scope check beside the bound assert; the admin form sets `GROVE_BACKUP_TAG_SCOPE=grove-prefix`, and the scope reaches tag writes alone

## .taken
(b). `grove_backup_assert_in_tag_scope` admits the grove's whole prefix only where the admin form set the scope, and only for a tag. the put and the copy keep the bound assert [i008]. the reach for a named grove asks `grove_backup_reach_check no`: the bucket and the credential, never the box's name. the bucket read (`--bucket`) now resolves its grove and bucket from the box before it queries.

## .rework
clean: one function and three call sites.

## .confidence
80%. the play `prove.grove-backup-admin-reach` runs the real seams, the real reach check against temp declarations, and the real `cost_main`.

## .where
`.taken` of r007 of round i006.

## .verdict
best-guess, open to the wisher.
