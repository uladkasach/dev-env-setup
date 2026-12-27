# howto.migrate-a-grove-to-retention

## .what
the order that lets go a grove's old snapshots and turns its retention on. each step names the seat that runs it.

## .why
the skills split between the grove and the admin tier. the order lives in no single skill, and a step out of order refuses (a tag grant, an old-lane keeper) or lets go too soon.

## .the order

| # | seat | step | the command |
|---|---|---|---|
| 1 | grove | read the plan: the keepers, the legacy snapshots, the old versions | `rhx git.grove.backup.migrate` |
| 2 | infra | grant the tag permissions; a pass labels one snapshot, which lands the marker | owed by ahbode/infrastructure |
| 3 | grove | move each keeper out of the old lane: a pass does it. a hibernated grove wakes first | `rhx git.grove.wake <grove>`, then `rhx git.grove.send <grove>.ground --what 'sudo systemctl start grove-backup.service'` (the camper seat has no sudo; the admin seat is the `<grove>.ground` entry. a grove with no `.ground` entry registered has no seat here that can start it: the admin who runs the grove starts it) |
| 3b | admin | a keeper in `DEEP_ARCHIVE` thaws first; the plan names the thaw, and the refusal prints it for the admin seat | `rhx git.grove.backup.migrate` (plan), then `rhx git.grove.backup.thaw --grove <grove> --key <key>` (add `--read` to read the head only) |
| 4 | grove | write the tags: keepers `keep`, every other legacy snapshot and each old version `migrate` | `rhx git.grove.backup.migrate --mode apply` |
| 5 | grove | prove it: four counts at zero, the refused lays at zero, one tree and one chain laid aside | `rhx git.grove.backup.migration.verify` |
| 6 | admin | read every grove at once | `rhx git.forest.backup.migration.get` |
| 7 | infra | turn the lifecycle rules on, only when step 6 reads ✓ for every grove | owed by ahbode/infrastructure |

a grove with no box has no pass and no grant of its own. the admin tier does steps 1 to 5 for it, over its whole prefix:
- `rhx git.forest.backup.migrate --grove <slug>`, a plan first, then `--mode apply`
- `rhx git.grove.backup.migration.verify --grove <slug>`

## .what each step refuses
- step 4 refuses until a label has landed (step 2), and while a keeper sits in the old lane (step 3).
- step 5 reads ✗ for a refused lay, and for a keeper that awaits a thaw; rerun it once the thaw lands.
- step 6 reads ✗ for a receipt with a count above zero, or a bound that moved more than 1% since the proof.

## .see also
- `howdoes.a-grove-backs-up-and-restores`
- `howto.audit-a-backup-pass`

---

written by human + beaver 🦫
