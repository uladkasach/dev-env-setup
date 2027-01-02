# F13 — a `~/.claude` chain that comes back short tallies as failed

## .the fork

`~/.claude` rides as a chain alone; its chain IS the unit. when the chain comes back short (a gap, a refused segment), the tally could read:

- `restored`: some files laid; the ✗ line beneath names the loss
- `failed`: the unit did not come back whole

## .taken, why

`failed`. the rc passes through `restore_outcome_of_rc`, the one vocabulary every other unit uses, and a chain refused at its base laid naught: `1 restored` there was a false report. a tree whose chain comes back short still tallies `restored`, since its tree unit laid whole and the chain is a second object beside it.

## .rework

clean. one line (`[[ "$rc" -eq 0 ]] && rc="$UNIT_LANDED"`); a third outcome word (`short`) would be a wider change to the tally line and every snap.

## .confidence, why not higher

85%. a home chain that laid all but one file now reads `0 restored · 1 failed`, which undersells a near-whole restore. the ✗ line and the named short files carry the detail.

## .where

`grove.backup.restore.sh` (the chain-alone branch of `restore_main`) · trusts-no-unit: `chain · a chain refused at its base tallies as failed` · round trip: `home gap ·` claims
