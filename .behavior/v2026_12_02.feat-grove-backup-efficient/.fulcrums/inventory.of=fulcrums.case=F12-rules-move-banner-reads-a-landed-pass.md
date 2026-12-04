# F12 — the rules-move banner reads a box with no record as moved only if it landed a pass

## .the fork

the agent keeps the last pass's rules digest in its own dir. a box upgraded from an agent that kept no such record has no prior digest to compare. two reads:

- no record → no move (quiet), and the heavy pass after an upgrade goes unnamed once
- no record → a move, where a prior pass landed (`status.json` names a `last_ok`)

## .taken, why

the second. the case-5 commander reads exactly that pass, the first after the upgrade, and must see why it is heavy. a box with no landed pass has no prior rules, so its first pass names no move.

## .rework

clean. one function, `grove_backup_pack_rules_moved`; the test it reads is one line.

## .confidence, why not higher

85%. a box whose only prior pass FAILED has no `last_ok`, so its first pass under this agent names no move even though its marks were made under older rules. a failed pass lands little, so the miss is one unnamed heavy pass at most.

## .where

`grove.backup.operations.sh` (`grove_backup_pack_rules_moved`) · `grove-backup` (the banner under the header) · round trip: `upgrade ·` claims
