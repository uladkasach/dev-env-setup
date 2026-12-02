#!/usr/bin/env bash
######################################################################
# .what = report this seat's test-bound election and whether the box is
#         converged to it, as two lines
#
# .why  = the election is a file, and a file is invisible. "is jest bound on this
#         box?" had no verb. and the marker alone is half the answer: a seat can
#         opt out and not be converged yet, which looks the same on disk and
#         behaves the opposite way. the two drift by one apply, so each gets a line
#
# usage:
#   rhx testbound.get
#   rhx testbound.get --quiet     # `in` or `out` alone, for a caller to branch on
#
# guarantee:
#   - read-only, always
#   - exit 0 = the read completed, whatever it found; exit 1 = an installed
#     preload it could not read; exit 2 = bad args
######################################################################
set -uo pipefail

if [[ " $* " == *" --help "* || " $* " == *" -h "* || " $* " == *" help "* ]]; then
  echo "testbound.get — is jest bound on this seat, and is the box converged to it?"
  echo ""
  echo "usage:"
  echo "  rhx testbound.get [--quiet]"
  echo ""
  echo "options:"
  echo "  --quiet     print 'in' (bound) or 'out' (opted out) alone"
  echo ""
  echo "the family:"
  echo "  rhx testbound.del --mode apply   # opt this seat out (human only)"
  echo "  rhx testbound.set --mode apply   # opt this seat back in"
  echo "  rhx testbound.slots.get          # who is in each slot right now"
  exit 0
fi

# shellcheck source=./testbound.operations.sh
source "$(dirname "${BASH_SOURCE[0]}")/testbound.operations.sh"

QUIET=0
while [[ $# -gt 0 ]]; do
  case "$1" in
    --quiet) QUIET=1; shift ;;
    # rhachet passes these into every skill it runs
    --skill|--repo|--role) shift 2 ;;
    --) shift ;;
    *) echo "✋ ConstraintError: unknown argument '$1'" >&2
       echo "   see: rhx testbound.get --help" >&2; exit 2 ;;
  esac
done

ELECTION="$(testbound_election)"
if [[ "$QUIET" -eq 1 ]]; then
  printf '%s\n' "$ELECTION"
  exit 0
fi

CONVERGE="$(testbound_converge)"

echo "🐢 lets read the bound..."
echo ""
echo "🐚 testbound.get"
if [[ "$ELECTION" == "in" ]]; then
  echo "   ├─ election: in — each jest run takes a slot of test.slice"
  echo "   │  └─ an opt-out would be at: $GROVE_TESTBOUND_OPTOUT"
else
  echo "   ├─ election: out — this seat placed $GROVE_TESTBOUND_OPTOUT"
  NOTE="$(testbound_optout_note)"
  [[ -n "$NOTE" ]] && echo "   │  └─ note: $NOTE"
fi

case "$CONVERGE" in
  converged)
    echo "   └─ converge: ✔ the installed preload matches the election"
    ;;
  absent)
    echo "   └─ converge: 🌙 no preload is installed on this box"
    echo "      ⇒ the bundle declines off a cloud grove; on a grove, the apply is owed:"
    echo "        rhx grove.provision --what 1.6.8.testbound --mode apply"
    ;;
  unread)
    echo "   └─ converge: 💥 the installed preload is there, and cmp cannot read it"
    echo "      ⇒ an apply would meet the same file; read its mode and owner first"
    echo "      read why: stat $(grove_provision_1_6_8_testbound_share_dir)/testbound.preload.cjs"
    exit 1
    ;;
  *)
    echo "   └─ converge: ✋ the installed preload does not match the election"
    echo "      ⇒ the next jest run acts on the prior election until the apply"
    echo "      fix: rhx grove.provision --what 1.6.8.testbound --mode apply"
    ;;
esac
exit 0
