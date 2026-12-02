#!/usr/bin/env bash
######################################################################
# .what = opt this seat back into the test bound — remove the marker that
#         `1.6.8.testbound` reads; the next apply converges the real preload
#
# .why  = a family that can opt out and not back in converges one way only.
#         the bound is the default, so this verb only removes an opt-out
#
# 🛑 .it removes one file, and it does NOT converge
#   the bundle writes the preload; this verb names the one command that does
#
# usage:
#   rhx testbound.set                  # plan
#   rhx testbound.set --mode apply     # remove the marker
#
# guarantee:
#   - idempotent: a seat already in is a ✔
#   - open to any caller: it restores the fence, never lifts it
#   - exit 0 = no marker (or none would be, in plan)
#   - exit 1 = malfunction (the marker could not be removed)
#   - exit 2 = constraint (bad args)
######################################################################
set -uo pipefail

if [[ " $* " == *" --help "* || " $* " == *" -h "* || " $* " == *" help "* ]]; then
  echo "testbound.set — opt this seat back into the test bound"
  echo ""
  echo "usage:"
  echo "  rhx testbound.set [--mode apply]"
  echo ""
  echo "options:"
  echo "  --mode      plan (default) or apply"
  echo ""
  echo "it removes ONE file. the bundle converges the real preload:"
  echo "  rhx grove.provision --what 1.6.8.testbound --mode apply"
  exit 0
fi

# shellcheck source=./testbound.operations.sh
source "$(dirname "${BASH_SOURCE[0]}")/testbound.operations.sh"

MODE="plan"
while [[ $# -gt 0 ]]; do
  case "$1" in
    --mode) MODE="${2:-}"; shift 2 ;;
    --skill|--repo|--role) shift 2 ;;
    --) shift ;;
    *) echo "✋ ConstraintError: unknown argument '$1'" >&2
       echo "   see: rhx testbound.set --help" >&2; exit 2 ;;
  esac
done
[[ "$MODE" == "plan" || "$MODE" == "apply" ]] || {
  echo "✋ ConstraintError: --mode is plan or apply, not '$MODE'" >&2; exit 2; }

echo "🐢 lets restore the bound..."
echo ""
echo "🐚 testbound.set --mode $MODE"
echo "   ├─ marker: $GROVE_TESTBOUND_OPTOUT"

if [[ "$(testbound_election)" == "in" ]]; then
  echo "   └─ ✔ already in — no marker on this seat"
  [[ "$(testbound_converge)" == "drift" ]] && testbound_converge_hint
  exit 0
fi

NOTE="$(testbound_optout_note)"
[[ -n "$NOTE" ]] && echo "   ├─ its note: $NOTE"

if [[ "$MODE" == "plan" ]]; then
  echo "   └─ 🌙 plan — no file removed"
  echo ""
  echo "   apply it: rhx testbound.set --mode apply"
  exit 0
fi

rm -f "$GROVE_TESTBOUND_OPTOUT" || {
  echo "   └─ 💥 MalfunctionError: could not remove $GROVE_TESTBOUND_OPTOUT" >&2
  exit 1
}
echo "   ├─ ✔ marker removed — this seat elects the bound again"
testbound_converge_hint
exit 0
