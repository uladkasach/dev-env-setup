#!/usr/bin/env bash
######################################################################
# .what = return one per-box preference to the repo's default — remove its marker
#
# .why  = the counterpart of `grove.prefs.set`; after this, the box follows
#         whatever default the repo declares, now and after each update
#
# 🛑 .it does NOT converge — it names the one command that does
#
# usage:
#   rhx grove.prefs.del --pref desktop.super-tap                 # plan
#   rhx grove.prefs.del --pref desktop.super-tap --mode apply
#   rhx grove.prefs.del help
#
# guarantee:
#   - idempotent: a preference with no marker is a ✔
#   - plan mode removes naught
#   - exit 0 = default in effect · 1 = malfunction · 2 = constraint (bad name)
######################################################################
set -uo pipefail

if [[ " $* " == *" help "* || " $* " == *" --help "* || " $* " == *" -h "* ]]; then
  echo "grove.prefs.del — return one preference on this box to the repo's default"
  echo ""
  echo "usage:"
  echo "  rhx grove.prefs.del --pref <name> [--mode apply]"
  echo ""
  echo "options:"
  echo "  --pref      the preference name   (see: rhx grove.prefs.get)"
  echo "  --mode      plan (default) or apply"
  echo ""
  echo "example:"
  echo "  rhx grove.prefs.del --pref touchpad.scroll --mode apply"
  exit 0
fi

# shellcheck source=./grove.prefs.operations.sh
source "$(dirname "${BASH_SOURCE[0]}")/grove.prefs.operations.sh"

NAME=""; MODE="plan"
while [[ $# -gt 0 ]]; do
  case "$1" in
    --pref) NAME="$2"; shift 2 ;;
    --mode) MODE="$2"; shift 2 ;;
    --skill|--repo|--role) shift 2 ;;
    --) shift ;;
    *) echo "✋ ConstraintError: unknown argument '$1'" >&2
       echo "   see: rhx grove.prefs.del help" >&2; exit 2 ;;
  esac
done

[[ "$MODE" == "plan" || "$MODE" == "apply" ]] \
  || { echo "✋ ConstraintError: invalid --mode '$MODE' (plan|apply)" >&2; exit 2; }
grove_prefs_assert_name "$NAME"

mapfile -t PRIOR < <(grove_pref_markers "$NAME")

echo "🐢 lets reset it..."
echo ""
echo "🎛️ grove.prefs.del --pref $NAME --mode $MODE"
echo "   ├─ default: $(grove_pref_field "$NAME" default)"

if [[ "${#PRIOR[@]}" -eq 0 ]]; then
  echo "   └─ no marker — the default is already in effect ✔"
  exit 0
fi

for p in "${PRIOR[@]}"; do
  echo "   ├─ removes: ${p##*/}"
done

if [[ "$MODE" == "plan" ]]; then
  echo "   └─ 🌙 plan — no file removed"
  echo ""
  echo "   apply it: rhx grove.prefs.del --pref $NAME --mode apply"
  exit 0
fi

for p in "${PRIOR[@]}"; do
  rm -f "$p" || { echo "   └─ 💥 could not remove $p" >&2; exit 1; }
done

echo "   ├─ ✔ marker removed"
grove_prefs_converge_hint "$NAME"
exit 0
