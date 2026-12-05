#!/usr/bin/env bash
######################################################################
# prove.testbound-reloads-a-stale-manager — when every file is right but the
# user manager still has an older test.slice loaded, the upsert reloads it
#
# .what = on a box the bundle has converged:
#           1. the unit file's mtime moves, its bytes do not → the manager says
#              NeedDaemonReload=yes, and the bundle reads the slice as not loaded
#           2. the upsert, asked once → it reloads the manager, and says so
#           3. after it: NeedDaemonReload=no, FragmentPath names the bundle's unit
#           4. the upsert, asked again → every artifact matches, no reload
#
# .why  = the converge read covers a file that drifts; only a stale manager with
#         the right file reaches the reload repair, and no other play reaches it
#
# .the write — a discrimination probe on the live grove: a `touch` of the
#   bundle's own unit (no byte changes), then the upsert's own daemon-reload,
#   which every apply runs. the trap reloads the manager if the upsert did not,
#   so the box never stays stale. no crew process moves: a reload touches no scope
#
# ⚠️ .needs = test.slice loaded from its unit, converged
#   (rhx grove.provision --what 1.6.8.testbound --mode apply)
#
# usage:
#   rhx play.run --play prove.testbound-reloads-a-stale-manager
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
STALE_MADE=0

# .what = one field of test.slice, as the manager has it loaded; named args: field=
get_one_slice_field() {
  timeout -k 2 10 systemctl --user show test.slice -p "${1#field=}" --value < /dev/null 2>/dev/null
}

# .what = put the manager back to current if the play left it stale, and say whether it took
# .why  = an abort before step 3 must still report the restore, never leave it silent
cleanup() {
  local after
  [[ "$STALE_MADE" -eq 1 ]] || return 0
  [[ "$(get_one_slice_field field=NeedDaemonReload)" == yes ]] \
    && timeout -k 2 20 systemctl --user daemon-reload < /dev/null 2>/dev/null
  after="$(get_one_slice_field field=NeedDaemonReload)"
  if [[ "$after" == no ]]; then
    echo "   └─ restore: the manager is current (NeedDaemonReload=no) ✔"
    return 0
  fi
  echo "   💥 MalfunctionError: restore: the manager still reads NeedDaemonReload=${after:-unread}"
  echo "      fix: systemctl --user daemon-reload"
}
trap cleanup EXIT

claim_pass() { echo "   • $1 ✔"; }
claim_fail() { echo "   💥 MalfunctionError: $1"; shift; local why; for why in "$@"; do echo "      ⇒ $why"; done; FAILED=$((FAILED + 1)); }

echo "🌲 prove.testbound-reloads-a-stale-manager"
echo "   └─ bundle: $BUNDLE"

if [[ ! -f "$BUNDLE/_.sh" || ! -f "$BUNDLE/provision.upsert.sh" ]]; then
  echo "   💥 MalfunctionError: this checkout lacks the testbound bundle — no claim can be asked"
  exit 1
fi

# the bundle's readers name its assets under GROVE_SRC: this checkout
export GROVE_SRC="$REPO"
# shellcheck source=/dev/null
source "$BUNDLE/_.sh"
# shellcheck source=/dev/null
source "$BUNDLE/provision.upsert.sh"
UNIT_FILE="$(grove_provision_1_6_8_testbound_unit_dir)/test.slice"

if [[ "$(get_one_slice_field field=FragmentPath)" != "$UNIT_FILE" ]] || ! grove_provision_1_6_8_testbound_is_converged; then
  echo "   ✋ ConstraintError: this box is not converged to this checkout's testbound — the probe needs a converged start"
  echo "      fix: rhx grove.provision --what 1.6.8.testbound --mode apply"
  exit 2
fi

# 1. the manager goes stale; the file's bytes stay
touch "$UNIT_FILE"; STALE_MADE=1
stale="$(get_one_slice_field field=NeedDaemonReload)"
if [[ "$stale" == yes ]] && ! grove_provision_1_6_8_testbound_is_slice_loaded; then
  claim_pass "a touched unit leaves the manager stale (NeedDaemonReload=yes), and the bundle reads the slice as not loaded"
else
  claim_fail "the probe did not make the manager stale" "NeedDaemonReload = ${stale:-unread}"
fi

# .what = an upsert's lines, each value that differs per box masked, and the box's own
#         in-flight crew runs cut, since they differ per run; reads stdin
upsert_lines_masked() {
  awk '/^   🌙 .*jest runs? started/ { cut = 1; next } cut && /^      / { next } { cut = 0; print }' \
    | sed -E -e "s#$HOME#<home>#g" -e 's/cores [0-9,-]+/cores <cpus>/g' -e 's/= [0-9]+-[0-9]+/= <cpus>/g' \
      -e 's/top ([0-9]+) of [0-9]+ cores/top \1 of <n> cores/' -e 's/CPUQuota=[0-9]+%/CPUQuota=<pct>/' \
      -e 's/user@[0-9]+/user@<uid>/g'
}
RELOAD_LINES=""

# 2. the upsert repairs it
said="$(grove_provision_1_6_8_testbound_provision_upsert 2>&1)"; rc=$?
RELOAD_LINES+=$'\n'"━━ upsert, the manager stale · rc $rc"$'\n'"$(upsert_lines_masked <<<"$said")"$'\n'
if [[ "$rc" -eq 0 && "$said" == *"the user manager reloaded test.slice"* ]]; then
  claim_pass "the upsert reloaded the manager (rc 0) and said so"
else
  claim_fail "the upsert did not reload a stale manager (rc $rc)" "it said: $(head -n 3 <<< "$said" | tr '\n' ' ')"
fi

# 3. the manager now has the bundle's unit loaded, current
stale="$(get_one_slice_field field=NeedDaemonReload)"; fragment="$(get_one_slice_field field=FragmentPath)"
if [[ "$stale" == no && "$fragment" == "$UNIT_FILE" ]]; then
  claim_pass "after it, NeedDaemonReload=no and FragmentPath names $UNIT_FILE"
else
  claim_fail "after the upsert the manager is not current" "NeedDaemonReload = ${stale:-unread} · FragmentPath = ${fragment:-unread}"
fi

# 4. a second ask converges with no reload
said="$(grove_provision_1_6_8_testbound_provision_upsert 2>&1)"; rc=$?
RELOAD_LINES+=$'\n'"━━ upsert again, converged · rc $rc"$'\n'"$(upsert_lines_masked <<<"$said")"
if [[ "$rc" -eq 0 && "$said" == *"every testbound artifact matches"* && "$said" != *"reloaded"* ]]; then
  claim_pass "a second upsert reads every artifact as matched, and reloads naught"
else
  claim_fail "a second upsert did not read converged (rc $rc)" "it said: $(head -n 3 <<< "$said" | tr '\n' ' ')"
fi

# the lines an operator reads at each ask, snapped: a reword is a reviewed diff
# shellcheck source=/dev/null
source "$(dirname "${BASH_SOURCE[0]}")/play.snap.operations.sh"
play_snap_verify dir="$(dirname "${BASH_SOURCE[0]}")/prove.testbound-reloads-a-stale-manager.snap" \
  name=upsert-lines actual="$RELOAD_LINES" || FAILED=$((FAILED + 1))

[[ "$FAILED" -eq 0 ]] && { echo "🌲 every claim passed"; exit 0; }
echo "💥 MalfunctionError: $FAILED claim(s) failed — each is named above"
exit 1
