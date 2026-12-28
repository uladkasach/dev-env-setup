#!/usr/bin/env bash
######################################################################
# .what = choose a value for one per-box preference — place the marker its
#         owner bundle reads
#
# .why  = the marker lives outside the repo, so a repo update can move the
#         default and this box keeps the value its human chose
#
# 🛑 .it chooses, and does NOT converge — it names the one command that does
#
# usage:
#   rhx grove.prefs.set --pref desktop.super-tap --to workspace-overview          # plan
#   rhx grove.prefs.set --pref desktop.super-tap --to workspace-overview --mode apply
#   rhx grove.prefs.set help
#
# options:
#   --pref      the preference name   (see: rhx grove.prefs.get)
#   --to        one of its allowed values
#   --why       the note the marker carries   (default: a dated line)
#   --mode      plan (default) or apply
#
# guarantee:
#   - idempotent: a box already set to that value is a ✔
#   - one marker per preference: a prior marker for the same name is replaced
#   - plan mode writes naught
#   - exit 0 = set · 1 = malfunction · 2 = constraint (bad name or value)
######################################################################
set -uo pipefail

if [[ " $* " == *" help "* || " $* " == *" --help "* || " $* " == *" -h "* ]]; then
  echo "grove.prefs.set — choose a value for one preference on this box"
  echo ""
  echo "usage:"
  echo "  rhx grove.prefs.set --pref <name> --to <value> [--why <note>] [--mode apply]"
  echo ""
  echo "options:"
  echo "  --pref      the preference name   (see: rhx grove.prefs.get)"
  echo "  --to        one of its allowed values"
  echo "  --why       the note the marker carries   (default: a dated line)"
  echo "  --mode      plan (default) or apply"
  echo ""
  echo "example:"
  echo "  rhx grove.prefs.set --pref desktop.super-tap --to workspace-overview --mode apply"
  exit 0
fi

# shellcheck source=./grove.prefs.operations.sh
source "$(dirname "${BASH_SOURCE[0]}")/grove.prefs.operations.sh"

NAME=""; VALUE=""; WHY=""; MODE="plan"
while [[ $# -gt 0 ]]; do
  case "$1" in
    --pref) NAME="$2";  shift 2 ;;
    --to)   VALUE="$2"; shift 2 ;;
    --why)  WHY="$2";   shift 2 ;;
    --mode) MODE="$2";  shift 2 ;;
    --skill|--repo|--role) shift 2 ;;
    --) shift ;;
    *) echo "✋ ConstraintError: unknown argument '$1'" >&2
       echo "   see: rhx grove.prefs.set help" >&2; exit 2 ;;
  esac
done

[[ "$MODE" == "plan" || "$MODE" == "apply" ]] \
  || { echo "✋ ConstraintError: invalid --mode '$MODE' (plan|apply)" >&2; exit 2; }
grove_prefs_assert_name "$NAME"
if ! grove_pref_allows "$NAME" "$VALUE"; then
  echo "✋ ConstraintError: '${VALUE:-<none>}' is no value of $NAME" >&2
  echo "   allowed: $(grove_pref_field "$NAME" values)" >&2
  echo "   e.g.: rhx grove.prefs.set --pref $NAME --to $(grove_pref_field "$NAME" default) --mode apply" >&2
  exit 2
fi

[[ -n "$WHY" ]] || WHY="chosen $(date +%Y-%m-%d)"
MARKER="$GROVE_PREFS_DIR/$NAME=$VALUE"
mapfile -t PRIOR < <(grove_pref_markers "$NAME")

echo "🐢 lets set it..."
echo ""
echo "🎛️ grove.prefs.set --pref $NAME --to $VALUE --mode $MODE"
echo "   ├─ marker: $MARKER"
echo "   ├─ default: $(grove_pref_field "$NAME" default)"

if [[ "${#PRIOR[@]}" -eq 1 && "${PRIOR[0]}" == "$MARKER" ]]; then
  [[ "$MODE" == "apply" ]] && { grove_prefs_handoff_link_upsert || exit 1; }
  echo "   └─ already set ✔"
  exit 0
fi

for p in "${PRIOR[@]}"; do
  echo "   ├─ replaces: ${p##*/}"
done

if [[ "$MODE" == "plan" ]]; then
  echo "   └─ 🌙 plan — no file written"
  echo ""
  echo "   apply it: rhx grove.prefs.set --pref $NAME --to $VALUE --mode apply"
  exit 0
fi

mkdir -p "$GROVE_PREFS_DIR" || { echo "   └─ 💥 could not create $GROVE_PREFS_DIR" >&2; exit 1; }
printf '%s\n' "$WHY" > "$MARKER" || { echo "   └─ 💥 could not write $MARKER" >&2; exit 1; }
for p in "${PRIOR[@]}"; do
  [[ "$p" == "$MARKER" ]] || rm -f "$p" || { echo "   └─ 💥 could not remove $p" >&2; exit 1; }
done

echo "   ├─ ✔ marker placed"
grove_prefs_handoff_link_upsert || exit 1
grove_prefs_converge_hint "$NAME"
exit 0
