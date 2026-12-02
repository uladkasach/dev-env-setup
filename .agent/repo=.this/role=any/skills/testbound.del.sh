#!/usr/bin/env bash
######################################################################
# .what = opt this seat out of the test bound — place the marker that
#         `1.6.8.testbound` reads; the next apply converges the preload to an
#         inert stub
#
# .why  = the undo of the bound is an election the bundle converges to, never a
#         second writer on the preload (`rule.forbid.two-writers-on-one-artifact`).
#         the marker path is the half nobody recalls, so it is wrapped
#
# 🛑 .it places one file, and it does NOT converge
#   the bundle swaps the preload; this verb names the one command that does. so the
#   installed artifacts have a single path in and out
#   (`rule.require.grove-provision-as-the-only-entrypoint`)
#
# 🛑 .human only on apply
#   the bound fences the crews' jest, so `--mode apply` needs a tty (or
#   `__I_AM_HUMAN=true`, the seam every rhachet meter's tests use). plan stays
#   open; it writes naught
#   ⚠️ the guard stops an unasked apply, not a deliberate one: the marker is a
#   plain file in this seat's own `~/.config`, which the seat can write by hand.
#   the bound is a default the crews keep, never a lock they cannot open
#
# .what it leaves alone, on purpose
#   - every live scope and process: a run already in a slot ends as it began
#   - test.slice, the slot table, the shim, the zshenv.d file: inert without the
#     real preload, and the shim must stay, since old shells may have it hashed
#
# usage:
#   rhx testbound.del                                   # plan
#   rhx testbound.del --mode apply [--why '<reason>']   # place the marker
#
# guarantee:
#   - idempotent: a seat already opted out is a ✔
#   - exit 0 = the marker is placed (or would be, in plan)
#   - exit 1 = malfunction (the marker could not be written)
#   - exit 2 = constraint (bad args, or apply from a caller with no tty)
######################################################################
set -uo pipefail

if [[ " $* " == *" --help "* || " $* " == *" -h "* || " $* " == *" help "* ]]; then
  echo "testbound.del — opt this seat out of the test bound"
  echo ""
  echo "usage:"
  echo "  rhx testbound.del [--mode apply] [--why '<reason>']"
  echo ""
  echo "options:"
  echo "  --mode      plan (default) or apply — apply is HUMAN ONLY (needs a tty)"
  echo "  --why       a note kept in the marker, shown by testbound.get"
  echo ""
  echo "it places ONE file. the bundle converges the preload to an inert stub:"
  echo "  rhx grove.provision --what 1.6.8.testbound --mode apply"
  echo ""
  echo "the inverse: rhx testbound.set --mode apply"
  exit 0
fi

# shellcheck source=./testbound.operations.sh
source "$(dirname "${BASH_SOURCE[0]}")/testbound.operations.sh"

MODE="plan"
WHY=""
while [[ $# -gt 0 ]]; do
  case "$1" in
    --mode) MODE="${2:-}"; shift 2 ;;
    --why) WHY="${2:-}"; shift 2 ;;
    --skill|--repo|--role) shift 2 ;;
    --) shift ;;
    *) echo "✋ ConstraintError: unknown argument '$1'" >&2
       echo "   see: rhx testbound.del --help" >&2; exit 2 ;;
  esac
done
[[ "$MODE" == "plan" || "$MODE" == "apply" ]] || {
  echo "✋ ConstraintError: --mode is plan or apply, not '$MODE'" >&2; exit 2; }

echo "🐢 lets lift the bound..."
echo ""
echo "🐚 testbound.del --mode $MODE"
echo "   ├─ marker: $GROVE_TESTBOUND_OPTOUT"

if [[ "$(testbound_election)" == "out" ]]; then
  echo "   └─ ✔ already opted out — the marker is in place"
  [[ "$(testbound_converge)" == "drift" ]] && testbound_converge_hint
  exit 0
fi

if [[ "$MODE" == "plan" ]]; then
  echo "   └─ 🌙 plan — no file written"
  echo ""
  echo "   apply it: rhx testbound.del --mode apply"
  exit 0
fi

# the guard sits past the no-op: a seat already out needs no human to say so
if ! testbound_is_human; then
  echo "   └─ ✋ ConstraintError: only a human may opt a seat out of the bound" >&2
  echo "      ⇒ the bound fences the crews' jest, so a crew may not lift it" >&2
  echo "      fix: run it yourself, at a terminal on this box" >&2
  exit 2
fi

mkdir -p "${GROVE_TESTBOUND_OPTOUT%/*}" 2>/dev/null \
  && printf '%s\n' "${WHY:-opted out by rhx testbound.del}" > "$GROVE_TESTBOUND_OPTOUT" \
  || {
    echo "   └─ 💥 MalfunctionError: could not write $GROVE_TESTBOUND_OPTOUT" >&2
    echo "      read why: rhx globsafe --pattern '${GROVE_TESTBOUND_OPTOUT%/*}/*' --long" >&2
    exit 1
  }
echo "   ├─ ✔ marker placed — this seat no longer elects the bound"
testbound_converge_hint
echo "   ⇒ a run already in a slot ends as it began; the next run after the apply is free"
exit 0