#!/usr/bin/env bash
######################################################################
# .what = `git.tree.freeze set --idle --until-free`: longest idle first, and it stops once that much disk is free
#
# .why a director names the room a grove should have, and tunes no wait by hand: a crew that refuses is made up for by
#   the next one, no more go than it takes, and the same line again does naught
#
# guarantee:
#   - no network, no credential: the bucket is a dir, the tmux server is the play's own, and the disk is a number
######################################################################
set -u

HERE="$(cd "$(dirname "${BASH_SOURCE[0]}")/../.." && pwd)"
BUNDLE="$HERE/src/grove.provision/5.devtools/5.27.backup"
export GROVE_ENV_SERVER=cloud@aws.ec2
fixture="$(mktemp -d)"
ME="$(id -un)"
trap 'cd "$HERE"; crews_down; chmod -R u+rwX "$fixture" 2>/dev/null; rm -rf "$fixture"' EXIT

failed=0
claim() { # <name> <got> <want>
  if [[ "$2" == "$3" ]]; then echo "   • $1 ✔"; return; fi
  echo "   💥 MalfunctionError: $1 · got '$2', want '$3'" >&2; failed=1
  [[ ! -f "$fixture/out" ]] || tail -n 30 "$fixture/out" | sed 's/^/        /' >&2
}

echo "🌲 prove.git-tree-freeze-until-free"

# shellcheck source=/dev/null
source "$HERE/.play/permanent/play.grove.operations.sh"
# shellcheck source=/dev/null
source "$HERE/.play/permanent/play.crew.operations.sh"
# shellcheck source=/dev/null
source "$HERE/.agent/repo=.this/role=any/skills/git.tree.freeze.sh"
# shellcheck source=/dev/null
source "$BUNDLE/grove.backup.frozen.acts.sh"
# shellcheck source=/dev/null
source "$BUNDLE/grove.backup.frozen.back.sh"
# shellcheck source=/dev/null
source "$HERE/.play/permanent/play.snap.operations.sh"
crew_seams_set
set +o pipefail
CREW_END_WAIT_SECS=5

snap() { play_snap_verify dir="$HERE/.play/permanent/prove.git-tree-freeze-until-free.snap" name="$1" actual="$(crew_masked <"$fixture/out")" || failed=1; }
# the disk has 1 GB less this many kb free, so a sweep until 1gb has just that much to go
LACKS_KB=0
freeze_disk_free() { echo $(( 1048576 - LACKS_KB )); }
freeze() { ( set -o pipefail; freeze_main "$@" ) >"$fixture/out" 2>&1; }
sweep() { freeze set --idle 2d --into deep --until-free 1gb "$@"; }
live() { local t; for t in "$@"; do [[ -d "$(tree_of "gadget.$t")" ]] && printf '%s ' "$t"; done; }

day=86400 n=0
idle_up() { # <tree> <days idle> <mb of files> [<status>]
  n=$((n + 1))
  crew_make "gadget.$1"
  [[ -z "${4:-}" ]] || clone_up "gadget.$1" mechanic "$(printf '%08d-1c1b-4c5e-9f51-0123456789ab' "$n")" "$4"
  mkdir -p "$(tree_of "gadget.$1")/.temp"
  head -c $(( $3 * 1048576 )) /dev/zero | tr '\0' 'x' >"$(tree_of "gadget.$1")/.temp/fat.txt"
  crew_sat "gadget.$1" $(( $2 * day ))
}
# the longest idle is the largest, so smallest first would name another order
idle_up first 9 6; idle_up turn 7 6 busy; idle_up second 5 3; idle_up third 3 2; idle_up fourth 3 9
# an hour longer than the third: two of one age go by name, unless a second passes between the two
crew_sat gadget.fourth $(( 3 * day + 3600 ))
all=(first turn second third fourth)

LACKS_KB=$(( 8 * 1024 ))
# two at a time: the third crew makes it enough, in the second part, so the fifth is asked naught
FREEZE_SWEEP_PART=2
eval "ask_as_ever$(declare -f freeze_sweep_ask | sed '1s/^freeze_sweep_ask//')"
freeze_sweep_ask() { echo "$CREW_NAME" >>"$fixture/asked"; ask_as_ever; }
sweep; claim "the plan names those it takes, and no one more; the one that refuses is made up for" "$? · $(live "${all[@]}")" "0 · first turn second third fourth "; snap plan
claim "the plan asks no crew past the part that makes it enough" "$(sort "$fixture/asked" | paste -sd' ')" "gadget.first gadget.fourth gadget.second gadget.turn"
sweep --mode apply; claim "the apply takes the same ones, and leaves the rest up" "$? · $(live "${all[@]}")" "0 · turn third fourth "; snap apply
LACKS_KB=0
sweep --mode apply; claim "the same line again, with the room there: naught" "$? · $(live "${all[@]}")" "0 · turn third fourth "; snap again
LACKS_KB=$(( 500 * 1024 ))
sweep; claim "all of them are too few: it says how short, and what was refused counts" "$?" 2; snap short

said=""
word() { local name="$1"; shift; freeze "$@"; claim "$name" "$? · $(live "${all[@]}")" "2 · turn third fourth "; said+="## $name"$'\n'"$(crew_masked <"$fixture/out")"$'\n\n'; }
word "no size" set --idle 2d --into deep --until-free lots --mode apply
word "into warm" set --idle 2d --into warm --until-free 1gb --mode apply
word "with --name" set --name gadget.third --into deep --until-free 1gb --mode apply
play_snap_verify dir="$HERE/.play/permanent/prove.git-tree-freeze-until-free.snap" name=words actual="$said" || failed=1

[[ "$failed" -ne 0 ]] && { echo "💥 MalfunctionError: a claim failed" >&2; exit 1; }
echo "🌲 all claims passed ✔"
