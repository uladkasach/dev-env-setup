# F9 — the record keys keep `unit`; stdout says `subject`

## .the fork

the term is settled: `subject`, never `unit`. the rename is owed in code and in stdout. two
readings of "code":

- **a** — every word a human reads, and every name a mechanic reads, says `subject`; the keys of
  the records the agent writes (`status.json` `.units`, the `.unit` of each failure and of each
  `heaviest` entry in `passes.jsonl`) stay as they are
- **b** — the record keys rename too: `.subjects`, `.subject`

## .taken: a, for this stone

- a record key is a contract, not a word. the agent writes `status.json` and `passes.jsonl` into
  its own dir, kept world-readable for infra's stats (`prove.grove-backup-enroll`: "its state
  dir is world-readable, for infra's stats"). infra's reader is out of this repo's sight
- `passes.jsonl` keeps the last 64 passes; a grove already carries lines with `.unit`. a rename
  there forces every reader to read both keys until those lines roll off
- every stdout line, help text, and claim label touched this stone now says `subject`; no human
  reads `unit` from the backup any longer, save the record keys in a raw `jq` read

## .rework: clean

rename the two keys in `grove_backup_status_write` and the pass log, and have `get`, `verify`,
and `cost.get` read `.subjects // .units` and `.subject // .unit` for 64 passes. one stone, no
ripple past this repo, unless infra's stats read the key: then infra changes with it.

## .confidence: 75%

why short of 93: whether infra's stats read `.units` is unverified from here. if they do not,
choice b costs one stone and leaves the term whole.

## .where

- `src/grove.provision/5.devtools/5.27.backup/grove.backup.operations.sh` (`grove_backup_status_write`)
- `.agent/repo=.this/role=any/skills/grove.backup.get.sh`, `grove.backup.cost.get.sh`
- `src/grove.provision/5.devtools/5.27.backup/provision.verify.sh`

## .verdict

open; the wisher rules, and infra answers whether its stats read the key.
