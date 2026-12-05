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
#   the bound fences the crews' jest, so `--mode apply` needs the caller to
#   declare itself a human: `__I_AM_HUMAN=true`. a tty is no proof (a duct is a
#   tmux pane, and rhx hands every skill a piped stdin), so the guard never reads
#   one (`rule.forbid.tty-as-a-proxy-for-a-human`). plan stays open; it writes naught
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
#   rhx testbound.del                                                        # plan
#   __I_AM_HUMAN=true rhx testbound.del --mode apply [--why '<reason>']      # place the marker
#
#   --mode   plan (default) or apply; apply is a human's act, by declaration
#   --why    a note kept in the marker, shown by testbound.get
#   the inverse: rhx testbound.set --mode apply; the family: rhx testbound.get --help
#
# guarantee:
#   - idempotent: a seat already out is a ✔
#   - exit 0 = the marker is placed (or would be, in plan)
#   - exit 1 = malfunction (the marker could not be written)
#   - exit 2 = constraint (bad args, or apply from a caller that did not declare itself human)
######################################################################
set -uo pipefail

MODE="plan"
WHY=""
while [[ $# -gt 0 ]]; do
  case "$1" in
    # a valued flag with no value stops here: a `shift 2` with one arg left shifts naught, so the loop would spin
    --mode) [[ $# -ge 2 ]] || { echo "✋ ConstraintError: --mode needs a value" >&2
              echo "   fix: rhx testbound.del --mode plan --why '<reason>'   # it names the apply, as a human" >&2; exit 2; }
            MODE="$2"; shift 2 ;;
    --why) [[ $# -ge 2 ]] || { echo "✋ ConstraintError: --why needs a value" >&2
             echo "   fix: rhx testbound.del --why '<reason>'   # a plan; it names the apply, as a human" >&2; exit 2; }
           WHY="$2"; shift 2 ;;
    --skill|--repo|--role) shift "$(( $# >= 2 ? 2 : 1 ))" ;;
    --) shift ;;
    # the header block alone: from the first rule line to the second
    -h|--help) awk '/^#{10,}/ { n++; next } n == 1 { sub(/^# ?/, ""); print } n >= 2 { exit }' "${BASH_SOURCE[0]}"; exit 0 ;;
    *) echo "✋ ConstraintError: unknown argument '$1'" >&2
       echo "   see: rhx testbound.del --help" >&2; exit 2 ;;
  esac
done
[[ "$MODE" == "plan" || "$MODE" == "apply" ]] || {
  echo "✋ ConstraintError: --mode is plan or apply, not '$MODE'" >&2
  echo "   fix: rhx testbound.del --mode plan|apply --why '<reason>'" >&2; exit 2; }

# shellcheck source=./testbound.operations.sh
source "$(dirname "${BASH_SOURCE[0]}")/testbound.operations.sh"

echo "🐢 lets lift the bound..."
echo ""
echo "🐚 testbound.del --mode $MODE"
echo "   ├─ marker: $GROVE_TESTBOUND_OPTOUT"

if [[ "$(testbound_election)" == "out" ]]; then
  echo "   └─ ✔ already out — the marker is in place"
  [[ "$(testbound_converge)" == "drift" ]] && testbound_converge_hint
  exit 0
fi

if [[ "$MODE" == "plan" ]]; then
  echo "   └─ 🌙 plan — no file written"
  echo ""
  # the hint carries the --why given, so a copy of it keeps the note the marker will show
  why_arg=""
  [[ -n "$WHY" ]] && why_arg=" --why '${WHY//\'/\'\\\'\'}'"
  echo "   apply it, as a human: __I_AM_HUMAN=true rhx testbound.del --mode apply${why_arg}"
  exit 0
fi

# the guard sits past the no-op: a seat already out needs no human to say so
if ! testbound_is_human; then
  echo "   └─ ✋ ConstraintError: only a human may opt a seat out of the bound" >&2
  echo "      ⇒ the bound fences the crews' jest, so a crew may not lift it" >&2
  echo "      ⇒ a human declares itself; a tty is no proof, so none is read" >&2
  echo "      fix, as a human: __I_AM_HUMAN=true rhx testbound.del --mode apply --why '<reason>'" >&2
  exit 2
fi

# the shell's own redirect error is dropped: the 💥 below names the path, and a raw
#   line would carry this skill's absolute path into the tree
{ mkdir -p "${GROVE_TESTBOUND_OPTOUT%/*}" \
  && printf '%s\n' "${WHY:-opted out by rhx testbound.del}" > "$GROVE_TESTBOUND_OPTOUT"; } 2>/dev/null \
  || {
    echo "   └─ 💥 MalfunctionError: could not write $GROVE_TESTBOUND_OPTOUT" >&2
    echo "      read why: rhx globsafe --pattern '${GROVE_TESTBOUND_OPTOUT%/*}/*' --long" >&2
    exit 1
  }
echo "   └─ ✔ marker placed — this seat no longer elects the bound"
testbound_converge_hint
echo "   ⇒ a run already in a slot ends as it began; the next run after the apply is free"
exit 0