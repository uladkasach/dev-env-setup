#!/usr/bin/env bash
######################################################################
# prove.testbound-writes-land-whole — the upsert writes each artifact by rename,
# so no node on the box can ever load half a preload or half a shim
#
# .what = asks the upsert's own writer, in a temp dir:
#           a write     → the bytes and the mode land, and no temp is left
#           a rewrite   → the inode changes (a rename, not an in-place write)
#           a refusal   → an unwritable dir returns 1, says so, leaves no temp
#
# .why  = every node loads the preload and every shell's node is the shim. an
#         in-place write opens a window where a start reads a truncated file and
#         dies — the very failure F2's bound guards
#
# guarantee:
#   - it writes no box config: one temp dir, removed by a trap
#
# usage:
#   rhx play.run --play prove.testbound-writes-land-whole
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

cleanup() { [[ -n "$TMP_ROOT" && -d "$TMP_ROOT" ]] && { chmod -R u+w "$TMP_ROOT"; rm -rf "$TMP_ROOT"; }; }
trap cleanup EXIT

claim_pass() { echo "   • $1 ✔"; }
claim_fail() { echo "   💥 MalfunctionError: $1"; shift; local why; for why in "$@"; do echo "      ⇒ $why"; done; FAILED=$((FAILED + 1)); }

echo "🌲 prove.testbound-writes-land-whole"
echo "   └─ bundle: $BUNDLE"

if [[ ! -f "$BUNDLE/_.sh" || ! -f "$BUNDLE/provision.upsert.sh" ]]; then
  echo "   💥 MalfunctionError: this checkout lacks the testbound bundle — no claim can be asked"
  exit 1
fi

# shellcheck source=/dev/null
source "$BUNDLE/_.sh"
# shellcheck source=/dev/null
source "$BUNDLE/provision.upsert.sh"

TMP_ROOT="$(mktemp -d)"
mkdir -p "$TMP_ROOT/ok" "$TMP_ROOT/shut"
target="$TMP_ROOT/ok/node"

# a write: bytes, mode, no temp
printf 'first\n' | grove_provision_1_6_8_testbound_file_set target="$target" mode=755
mode="$(stat -c %a "$target" 2>/dev/null)"
temps="$(find "$TMP_ROOT/ok" -name 'node.*' | wc -l)"
if [[ "$(cat "$target")" == "first" && "$mode" == "755" && "$temps" -eq 0 ]]; then
  claim_pass "a write lands its bytes and mode 755, and leaves no temp"
else
  claim_fail "a write read mode ${mode:-none}, $temps temp(s) left" "bytes: $(head -c 40 "$target" 2>/dev/null)"
fi

# a rewrite: a new inode, so a reader that has the old file open keeps whole bytes
inode_before="$(stat -c %i "$target")"
printf 'second\n' | grove_provision_1_6_8_testbound_file_set target="$target" mode=755
inode_after="$(stat -c %i "$target")"
if [[ "$(cat "$target")" == "second" && "$inode_before" != "$inode_after" ]]; then
  claim_pass "a rewrite lands by rename: inode $inode_before → $inode_after"
else
  claim_fail "a rewrite kept inode $inode_before" "an in-place write can be read half-done"
fi

# a refusal: loud, rc 1, no temp
# ⚠️ root writes through mode 555, so the claim needs a caller who is not root
if [[ "$(id -u)" -eq 0 ]]; then
  echo "   💥 MalfunctionError: this play runs as root, which writes through mode 555 — the refusal claim cannot be asked"
  echo "      fix: run it as the seat's own user"
  exit 1
fi
chmod 555 "$TMP_ROOT/shut"
out="$(printf 'x\n' | grove_provision_1_6_8_testbound_file_set target="$TMP_ROOT/shut/node" mode=755 2>&1)" && rc=0 || rc=$?
temps="$(find "$TMP_ROOT/shut" -name 'node*' | wc -l)"
if [[ "$rc" -ne 0 && "$out" == *"could not write"* && "$temps" -eq 0 ]]; then
  claim_pass "an unwritable dir fails loud (rc=$rc) and leaves no file"
else
  claim_fail "an unwritable dir read rc=$rc, $temps file(s) left" "it said: $(printf '%s' "$out" | head -n 1)"
fi

[[ "$FAILED" -eq 0 ]] && { echo "🌲 every claim passed"; exit 0; }
echo "💥 $FAILED claim(s) failed — each is named above"
exit 1
