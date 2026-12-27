#!/usr/bin/env bash
######################################################################
# .what = read a live grove's backup cost: the recent passes, their put
#         bytes and time, and the last pass's heaviest subjects
#
# .why  = the measure before and after a change to 5.27.backup. the skill
#         reads the agent's pass log, so it runs on the grove, from the
#         checkout boot pushed (`howto.audit-a-backup-pass`)
#
# usage:
#   rhx git.grove.send <grove> --reply --play read.grove-backup-cost
#
# guarantee:
#   - read-only: it reads the pass log and writes naught
#   - runs on the camper seat (the agent backs up camper alone); declines,
#     exit 2, on any other
######################################################################

set -u

if [[ "$(id -un)" != "camper" ]]; then
  echo "🌙 read.grove-backup-cost declines: $(id -un) is not the camper seat"
  echo "   run it there: rhx git.grove.send <grove> --reply --play read.grove-backup-cost"
  exit 2
fi

# rhx resolves skills from a linked checkout, so the read runs from the one boot pushed
checkout="$HOME/git/more/dev-env-setup"
cd "$checkout" 2>/dev/null || { echo "💥 MalfunctionError: no checkout at $checkout — boot pushes it there"; echo "   fix: rhx git.grove.push <grove> --from . --into git/more/dev-env-setup --mode apply"; exit 1; }

timeout -k 10 300 rhx git.tree.backup.cost.get --last 8 </dev/null
