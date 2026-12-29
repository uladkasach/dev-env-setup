#!/usr/bin/env bash
######################################################################
# .what = show every per-box preference: its value here, where that value
#         comes from, and what else it may be set to
#
# .why  = a preference that survives an update lives in a marker outside the
#         repo, so this is the one place a human sees which choices are theirs
#
# usage:
#   rhx grove.prefs.get
#   rhx grove.prefs.get --pref desktop.super-tap
#   rhx grove.prefs.get help
#
# guarantee:
#   - READ-ONLY
#   - exit 0 = every preference read · 2 = a marker is unusable (named, with its fix)
######################################################################
set -uo pipefail

if [[ " $* " == *" help "* || " $* " == *" --help "* || " $* " == *" -h "* ]]; then
  echo "grove.prefs.get — show this box's preferences"
  echo ""
  echo "usage:"
  echo "  rhx grove.prefs.get [--pref <name>]"
  echo ""
  echo "options:"
  echo "  --pref      one preference   (default: all)"
  echo ""
  echo "set one:   rhx grove.prefs.set --pref <name> --to <value> --mode apply"
  echo "unset one: rhx grove.prefs.del --pref <name> --mode apply"
  exit 0
fi

# shellcheck source=./grove.prefs.operations.sh
source "$(dirname "${BASH_SOURCE[0]}")/grove.prefs.operations.sh"

ONLY=""
while [[ $# -gt 0 ]]; do
  case "$1" in
    --pref) ONLY="$2"; shift 2 ;;
    --skill|--repo|--role) shift 2 ;;
    --) shift ;;
    *) echo "✋ ConstraintError: unknown argument '$1'" >&2
       echo "   see: rhx grove.prefs.get help" >&2; exit 2 ;;
  esac
done

[[ -z "$ONLY" ]] || grove_prefs_assert_name "$ONLY"

echo "🐢 heres the wave..."
echo ""
echo "🎛️ grove.prefs.get"
echo "   ├─ markers: $GROVE_PREFS_DIR"

mapfile -t NAMES < <(if [[ -n "$ONLY" ]]; then echo "$ONLY"; else grove_prefs_names; fi)
RC=0
ERRFILE="$(mktemp)" || { echo "💥 MalfunctionError: mktemp failed" >&2; exit 1; }
trap 'rm -f "$ERRFILE"' EXIT
for i in "${!NAMES[@]}"; do
  name="${NAMES[$i]}"
  last=$(( i == ${#NAMES[@]} - 1 ))
  branch="├─"; trunk="│  "
  [[ "$last" -eq 1 ]] && { branch="└─"; trunk="   "; }

  echo "   $branch $name"
  if value="$(grove_pref_get "$name" 2>"$ERRFILE")"; then
    echo "   $trunk├─ value: $value ($(grove_pref_source "$name"))"
  else
    RC=2
    echo "   $trunk├─ ✋ unusable marker"
    sed "s/^ */   $trunk│  /" "$ERRFILE"
  fi
  echo "   $trunk├─ default: $(grove_pref_field "$name" default)"
  echo "   $trunk├─ allowed: $(grove_pref_field "$name" values)"
  echo "   $trunk├─ bundle: $(grove_pref_field "$name" bundle)"
  echo "   $trunk└─ what: $(grove_pref_field "$name" what)"
done

exit "$RC"
