#!/usr/bin/env bash
######################################################################
# prove.testbound-verify-names-slice-drift — a hand-edited test.slice is named
# by the key that drifted and both of its values, never a bare "drifts"
#
# .what = renders the declared slice from THIS checkout, writes three fixture
#         copies to a temp dir, and asks the verify's drift reader of each:
#           MemoryHigh=8G   → names MemoryHigh, 8G, and the declared 12G
#           CPUQuota absent → names CPUQuota=unset
#           a comment edit  → no bound drifted, so the generic line
#
# .why  = the verify after a hand edit owes the reader the key to fix; this
#         claim needs no box write, so it runs before any apply
#
# guarantee:
#   - it writes no box config: one temp dir, removed by a trap
#
# usage:
#   rhx play.run --play prove.testbound-verify-names-slice-drift
######################################################################
set -uo pipefail

REPO="${GROVE_SRC:-}"
if [[ -z "$REPO" ]]; then
  for cand in "$PWD/src" "$HOME/git/more/dev-env-setup/src"; do
    [[ -d "$cand/grove.provision" ]] && { REPO="$cand"; break; }
  done
fi
REPO="${REPO:-$PWD/src}"
BUNDLE="$REPO/grove.provision/1.system/1.6.procs/1.6.8.testbound"
FAILED=0
TMP_ROOT=""

cleanup() { [[ -n "$TMP_ROOT" && -d "$TMP_ROOT" ]] && rm -rf "$TMP_ROOT"; }
trap cleanup EXIT

claim_pass() { echo "   • $1 ✔"; }
claim_fail() { echo "   💥 MalfunctionError: $1"; shift; local why; for why in "$@"; do echo "      ⇒ $why"; done; FAILED=$((FAILED + 1)); }

echo "🌲 prove.testbound-verify-names-slice-drift"
echo "   └─ bundle: $BUNDLE"

if [[ ! -f "$BUNDLE/_.sh" || ! -f "$BUNDLE/provision.verify.sh" ]]; then
  echo "   💥 MalfunctionError: this checkout lacks the testbound bundle — no claim can be asked"
  exit 1
fi

# shellcheck source=/dev/null
source "$BUNDLE/_.sh"
# shellcheck source=/dev/null
source "$BUNDLE/provision.verify.sh"

TMP_ROOT="$(mktemp -d)"
grove_provision_1_6_8_testbound_slice_text > "$TMP_ROOT/declared.slice"
sed 's/^MemoryHigh=.*/MemoryHigh=8G/' "$TMP_ROOT/declared.slice" > "$TMP_ROOT/high.slice"
grep -v '^CPUQuota=' "$TMP_ROOT/declared.slice" > "$TMP_ROOT/quota.slice"
{ cat "$TMP_ROOT/declared.slice"; echo "# a hand note"; } > "$TMP_ROOT/note.slice"

said="$(grove_provision_1_6_8_testbound_slice_drift_says live_file="$TMP_ROOT/high.slice")"
[[ "$said" == *"test.slice reads MemoryHigh=8G, and this bundle declares $GROVE_TESTBOUND_MEMORY_HIGH"* && "$said" != *CPUQuota* ]] \
  && claim_pass "a MemoryHigh edit is named by its key and both values" \
  || claim_fail "a MemoryHigh edit read: ${said:-naught}"

said="$(grove_provision_1_6_8_testbound_slice_drift_says live_file="$TMP_ROOT/quota.slice")"
[[ "$said" == *"CPUQuota=unset"* ]] \
  && claim_pass "an absent CPUQuota is named as unset" \
  || claim_fail "an absent CPUQuota read: ${said:-naught}"

said="$(grove_provision_1_6_8_testbound_slice_drift_says live_file="$TMP_ROOT/note.slice")"
[[ "$said" == *"drifts from this checkout outside its bounds"* ]] \
  && claim_pass "an edit outside the bounds gets the generic drift line" \
  || claim_fail "an edit outside the bounds read: ${said:-naught}"

[[ "$FAILED" -eq 0 ]] && { echo "🌲 every claim passed"; exit 0; }
echo "💥 $FAILED claim(s) failed — each is named above"
exit 1
