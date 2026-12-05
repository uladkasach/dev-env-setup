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
#         then asks the whole verify under a fake HOME whose test.slice is mode 000:
#           a read fault, named so, never a drift with empty values
#         then reads a fake cgroup tree for a second uid's live test.slice [a001],
#         a cgroup root that is no v2 hierarchy [a002], and a systemd under 243 [a003]
#         each case's failure block is masked and compared to `<play>.snap/fault-lines.snap`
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

# each case's failure block is snapped, so a reword is a reviewed diff; a phrase
#   claim proves the phrase, the snap proves the rest of the line still reads right
# shellcheck source=/dev/null
source "$(dirname "${BASH_SOURCE[0]}")/play.testbound.operations.sh"
FAULT_LINES=""
# .what = add the block of $said whose head matches, under a title; named args: title= match=
snap_block() {
  local title="${1#title=}" match="${2#match=}"
  FAULT_LINES+=$'\n'"━━ $title"$'\n'"$(testbound_fault_block_masked tmp="$TMP_ROOT" match="$match" <<<"$said")"$'\n'
}
# .what = the whole verify, under a fake HOME whose test.slice is one fixture copy;
#         sets $said; named args: slice=<fixture file>
# .why  = the verify wraps the drift reader's lines in its own ⇒ and fix; the snap
#         has the block as an operator reads it, never the reader's half alone
ask_verify_with() {
  local slice="${1#slice=}" home name
  name="${slice##*/}"; home="$TMP_ROOT/home-${name%.slice}"
  mkdir -p "$home/.config/systemd/user"
  cp "$slice" "$home/.config/systemd/user/test.slice"
  said="$(env -u XDG_CONFIG_HOME HOME="$home" bash -c '
    source "$1/_.sh"; source "$1/provision.verify.sh"
    grove_provision_1_6_8_testbound_provision_verify' _ "$BUNDLE" 2>&1)"
}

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

# the three drifts as the verify says them, each block snapped whole
ask_verify_with slice="$TMP_ROOT/high.slice"
snap_block title='verify: a MemoryHigh edit' match='test.slice reads MemoryHigh'
ask_verify_with slice="$TMP_ROOT/quota.slice"
snap_block title='verify: an absent CPUQuota' match='test.slice reads CPUQuota'
ask_verify_with slice="$TMP_ROOT/note.slice"
snap_block title='verify: an edit outside the bounds' match='outside its bounds'

# an unreadable test.slice is a read fault, never a drift with empty values
if [[ "$(id -u)" -eq 0 ]]; then
  echo "   ✋ ConstraintError: this play reads a mode-000 file as unreadable, and root reads through it"
  echo "      fix: run it as the seat's own user"
  exit 2
fi
mkdir -p "$TMP_ROOT/home/.config/systemd/user"
cp "$TMP_ROOT/declared.slice" "$TMP_ROOT/home/.config/systemd/user/test.slice"
chmod 000 "$TMP_ROOT/home/.config/systemd/user/test.slice"
said="$(HOME="$TMP_ROOT/home" grove_provision_1_6_8_testbound_provision_verify 2>&1)"
chmod 600 "$TMP_ROOT/home/.config/systemd/user/test.slice"
snap_block title='an unreadable test.slice' match='cannot read it'
[[ "$said" == *"MalfunctionError: test.slice in $TMP_ROOT/home/.config/systemd/user is there, and this seat cannot read it"* \
   && "$said" != *"test.slice reads "* ]] \
  && claim_pass "an unreadable test.slice is named a read fault, with no drift values" \
  || claim_fail "an unreadable test.slice read:" "${said:-naught}"

# [a001] a second uid's live test.slice is named, read from a fake cgroup tree
own_uid="$(id -u)"
other_uid=$((own_uid + 4242))
mkdir -p "$TMP_ROOT/cg/user.slice/user-$own_uid.slice/user@$own_uid.service/test.slice"
mkdir -p "$TMP_ROOT/cg/user.slice/user-$other_uid.slice/user@$other_uid.service/claude.slice"
said="$(grove_provision_1_6_8_testbound_other_uid_slices cgroup_root="$TMP_ROOT/cg")"
[[ -z "$said" ]] \
  && claim_pass "[a001] this uid's own test.slice and another uid's other slice read as no break" \
  || claim_fail "[a001] a tree with no second test.slice read: $said"
mkdir -p "$TMP_ROOT/cg/user.slice/user-$other_uid.slice/user@$other_uid.service/test.slice"
said="$(grove_provision_1_6_8_testbound_other_uid_slices cgroup_root="$TMP_ROOT/cg")"
[[ "$said" == "$other_uid" ]] \
  && claim_pass "[a001] a second uid's live test.slice is named by its uid" \
  || claim_fail "[a001] a second uid's test.slice read: ${said:-naught}"

# the verify fails on it, and names the uid and the assumption
grove_provision_1_6_8_testbound_other_uid_slices() { printf '%s\n' "$other_uid"; }
said="$(grove_provision_1_6_8_testbound_provision_verify 2>&1)"
snap_block title='[a001] a second uid has a live test.slice' match='also has a live test.slice'
[[ "$said" == *"ConstraintError: uid $other_uid also has a live test.slice"* && "$said" == *"read why: rhx grepsafe --pattern a001 "* ]] \
  && claim_pass "[a001] the verify names the second uid and the assumption it breaks" \
  || claim_fail "[a001] the verify with a second uid read:" "${said:-naught}"

# [a002] the cgroup root's kind: this box's own, and a plain dir that is no cgroup2fs
said="$(grove_provision_1_6_8_testbound_cgroup_fs_kind)"
[[ "$said" == "cgroup2fs" ]] \
  && claim_pass "[a002] this box's cgroup root reads cgroup2fs" \
  || claim_fail "[a002] this box's cgroup root read: ${said:-naught}"
said="$(grove_provision_1_6_8_testbound_cgroup_fs_kind cgroup_root="$TMP_ROOT/cg")"
[[ -n "$said" && "$said" != "cgroup2fs" ]] \
  && claim_pass "[a002] a dir that is no cgroup v2 mount reads as its own kind ($said)" \
  || claim_fail "[a002] a plain dir read as: ${said:-naught}"
grove_provision_1_6_8_testbound_other_uid_slices() { :; }
grove_provision_1_6_8_testbound_cgroup_fs_kind() { echo "tmpfs"; }
said="$(grove_provision_1_6_8_testbound_provision_verify 2>&1)"
snap_block title='[a002] the cgroup root is not v2' match='cgroup root is'
[[ "$said" == *"ConstraintError: the cgroup root is tmpfs, not a unified v2 hierarchy"* && "$said" == *"read why: rhx grepsafe --pattern a002 "* ]] \
  && claim_pass "[a002] the verify names a cgroup root that is not v2, and the assumption it breaks" \
  || claim_fail "[a002] the verify on a v1 box read:" "${said:-naught}"

# [a003] the systemd version: this box's own, and one older than 243
said="$(grove_provision_1_6_8_testbound_systemd_version)"
[[ "$said" =~ ^[0-9]+$ && "$said" -ge 243 ]] \
  && claim_pass "[a003] this box's systemd reads $said, 243 or later" \
  || claim_fail "[a003] this box's systemd read: ${said:-naught}"
grove_provision_1_6_8_testbound_cgroup_fs_kind() { echo "cgroup2fs"; }
grove_provision_1_6_8_testbound_systemd_version() { echo "237"; }
said="$(grove_provision_1_6_8_testbound_provision_verify 2>&1)"
snap_block title='[a003] systemd older than 243' match='older than 243'
[[ "$said" == *"ConstraintError: systemd 237 is older than 243"* && "$said" == *"read why: rhx grepsafe --pattern a003 "* ]] \
  && claim_pass "[a003] the verify names a systemd older than 243, and the assumption it breaks" \
  || claim_fail "[a003] the verify on systemd 237 read:" "${said:-naught}"

# the failure blocks a reader meets, snapped: a reword is a reviewed diff
# shellcheck source=/dev/null
source "$(dirname "${BASH_SOURCE[0]}")/play.snap.operations.sh"
play_snap_verify dir="$(dirname "${BASH_SOURCE[0]}")/prove.testbound-verify-names-slice-drift.snap" \
  name=fault-lines actual="${FAULT_LINES%$'\n'}" || FAILED=$((FAILED + 1))

[[ "$FAILED" -eq 0 ]] && { echo "🌲 every claim passed"; exit 0; }
echo "💥 MalfunctionError: $FAILED claim(s) failed — each is named above"
exit 1
