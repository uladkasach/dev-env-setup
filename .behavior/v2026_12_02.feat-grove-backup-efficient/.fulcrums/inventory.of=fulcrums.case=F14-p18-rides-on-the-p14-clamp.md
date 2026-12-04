# F14 — p18 (a first chain whose base put fails) rides on the p14 clamp

## .the fork

p18 is a critipath: a chain's first base fails to land, so no mark is written and the next pass lays the base again. it could earn its own claim, or rest on p14's (a later segment's put fails, the mark is not moved).

## .taken, why

rest on p14. both pass through one branch of `grove_backup_chain_once`: on a failed put it clears the stage and returns before any mark write, for seg 0 and seg N alike. the `failed put ·` claims prove that branch moves no mark.

## .rework

clean. one more claim block, on a fresh chain dir with `STUB_PUT_LIMIT=0`.

## .confidence, why not higher

88%. the branch is shared today; a later edit that writes a base's mark before its put would break p18 alone, and no claim would see it.

## .where

`grove.backup.operations.sh` (`grove_backup_chain_once`, the put and the mark) · round trip: `failed put ·` claims
