#!/usr/bin/env bash
######################################################################
# prove.testbound-refuses-a-preload-node-cannot-parse — every node on the box
# loads the preload, so one that node cannot parse never lands
#
# .what = asks the upsert's parse gate three ways, from a copy of this checkout:
#           the tracked preload           → parses (rc 0)
#           the same preload, one bad line → the whole upsert refuses, 💥 exit 1,
#                                            names node's error, and writes no file
#           a PATH with no node           → rc 2, unchecked: no node can load it yet
#           a temp write that fails, or a node that crashes on --check → rc 3, no
#                                            verdict read; the upsert says so, never
#                                            a parse fault, and writes no file
#         then a clean upsert under a fake HOME: the manager reloads the slice before
#         the preload lands
#
# .why  = a syntax slip in the preload would stop every node start on every seat,
#         not only jest; the gate turns that into one refused apply
#
# guarantee:
#   - it writes no box config: each upsert runs under a fake HOME in a temp dir,
#     removed by a trap. the clean upsert asks the real user manager for one
#     `daemon-reload`, which re-reads the box's own units and changes none
#
# usage:
#   rhx play.run --play prove.testbound-refuses-a-preload-node-cannot-parse
######################################################################
set -uo pipefail

REPO="${GROVE_SRC:-}"
if [[ -z "$REPO" ]]; then
  for cand in "$PWD/src" "$HOME/git/more/dev-env-setup/src"; do
    [[ -d "$cand/grove.provision" ]] && { REPO="$cand"; break; }
  done
fi
REPO="${REPO:-$PWD/src}"
BUNDLE_REL="grove.provision/1.system/1.6.procs/1.6.8.testbound"
BUNDLE="$REPO/$BUNDLE_REL"
FAILED=0
TMP_ROOT=""

cleanup() { [[ -n "$TMP_ROOT" && -d "$TMP_ROOT" ]] && rm -rf "$TMP_ROOT"; }
trap cleanup EXIT

claim_pass() { echo "   • $1 ✔"; }
claim_fail() { echo "   💥 MalfunctionError: $1"; shift; local why; for why in "$@"; do echo "      ⇒ $why"; done; FAILED=$((FAILED + 1)); }

echo "🌲 prove.testbound-refuses-a-preload-node-cannot-parse"
echo "   └─ bundle: $BUNDLE"

if [[ ! -f "$BUNDLE/_.sh" || ! -f "$BUNDLE/provision.upsert.sh" || ! -f "$BUNDLE/testbound.preload.cjs" ]]; then
  echo "   💥 MalfunctionError: this checkout lacks the testbound bundle — no claim can be asked"
  exit 1
fi

TMP_ROOT="$(mktemp -d)"

# a copy of the bundle whose preload carries one line node cannot parse
mkdir -p "$TMP_ROOT/src/$BUNDLE_REL" "$TMP_ROOT/home"
cp "$BUNDLE/_.sh" "$BUNDLE/provision.upsert.sh" "$BUNDLE/testbound.preload.cjs" "$TMP_ROOT/src/$BUNDLE_REL/"
printf 'const = ;\n' >> "$TMP_ROOT/src/$BUNDLE_REL/testbound.preload.cjs"

# .what = run one bundle procedure from a given src tree, under a given HOME and PATH;
#         named args: src= home= path= call=
ask_bundle() {
  local src="" home="" path="$PATH" call="" arg
  for arg in "$@"; do
    case "$arg" in
      src=*) src="${arg#src=}" ;;
      home=*) home="${arg#home=}" ;;
      path=*) path="${arg#path=}" ;;
      call=*) call="${arg#call=}" ;;
    esac
  done
  HOME="$home" GROVE_SRC="$src" PATH="$path" bash -c '
    source "$GROVE_SRC/'"$BUNDLE_REL"'/_.sh"
    source "$GROVE_SRC/'"$BUNDLE_REL"'/provision.upsert.sh"
    '"$call"
}

# 1. the tracked preload parses
rc=0
ask_bundle src="$REPO" home="$TMP_ROOT/home" \
  call='grove_provision_1_6_8_testbound_preload_text | grove_provision_1_6_8_testbound_preload_parses' > /dev/null || rc=$?
[[ "$rc" -eq 0 ]] \
  && claim_pass "the tracked preload parses" \
  || claim_fail "the tracked preload did not parse (rc $rc)"

# 2. a preload node cannot parse: the whole upsert refuses, and writes naught
rc=0
said="$(ask_bundle src="$TMP_ROOT/src" home="$TMP_ROOT/home" call='grove_provision_1_6_8_testbound_provision_upsert' 2>&1)" || rc=$?
[[ "$rc" -eq 1 ]] \
  && claim_pass "the upsert refuses a preload node cannot parse, exit 1" \
  || claim_fail "the upsert did not refuse (rc $rc)" "${said:-naught}"
[[ "$said" == *"💥 MalfunctionError: node cannot parse the preload this checkout renders"* && "$said" == *"SyntaxError"* ]] \
  && claim_pass "the refusal names the fault and node's SyntaxError" \
  || claim_fail "the refusal read:" "${said:-naught}"
# the refusal block as an operator reads it, snapped: a reword is a reviewed diff
# shellcheck source=/dev/null
source "$(dirname "${BASH_SOURCE[0]}")/play.testbound.operations.sh"
# node's own report differs per node version and per preload edit (a temp path, a line
#   number, its frames), so of node's lines only its SyntaxError verdict is snapped
FAULT_LINES="$(echo ""; echo "━━ the upsert, a preload node cannot parse · rc $rc"
  testbound_fault_block_masked tmp="$TMP_ROOT" match='node cannot parse' <<<"$said" \
    | grep -E '^   💥 |^      (⇒|fix:|read why:)|^         SyntaxError:' | sed 's#<tmp>/src#<src>#g')"
written="$(find "$TMP_ROOT/home" -type f | head -n 5)"
[[ -z "$written" ]] \
  && claim_pass "the refused upsert wrote no file" \
  || claim_fail "the refused upsert wrote:" "$written"

# 3. no node on PATH: unchecked, never a refusal
mkdir -p "$TMP_ROOT/bin-no-node"
for tool in bash tr awk paste mktemp cat rm env; do
  ln -s "$(command -v "$tool")" "$TMP_ROOT/bin-no-node/$tool"
done
rc=0
ask_bundle src="$REPO" home="$TMP_ROOT/home" path="$TMP_ROOT/bin-no-node" \
  call='grove_provision_1_6_8_testbound_preload_text | grove_provision_1_6_8_testbound_preload_parses' > /dev/null || rc=$?
[[ "$rc" -eq 2 ]] \
  && claim_pass "a box with no node reads the parse as unchecked (rc 2)" \
  || claim_fail "a box with no node read rc $rc, want 2"

# 3b. no verdict read: a temp write that fails, or a node that crashes, is never called a
#     syntax fault. the gate says rc 3, and the upsert names the read it could not make
rc=0
TMPDIR="$TMP_ROOT/no-such-tmp" ask_bundle src="$REPO" home="$TMP_ROOT/home" \
  call='grove_provision_1_6_8_testbound_preload_text | grove_provision_1_6_8_testbound_preload_parses' > /dev/null || rc=$?
[[ "$rc" -eq 3 ]] \
  && claim_pass "a temp write that fails reads as no verdict (rc 3), never a syntax fault" \
  || claim_fail "a temp write that fails read rc $rc, want 3"
mkdir -p "$TMP_ROOT/bin-crash"
printf '#!/bin/sh\necho "Segmentation fault" >&2\nexit 139\n' > "$TMP_ROOT/bin-crash/node"
chmod 755 "$TMP_ROOT/bin-crash/node"
rc=0
said="$(ask_bundle src="$REPO" home="$TMP_ROOT/home" path="$TMP_ROOT/bin-crash:$PATH" call='grove_provision_1_6_8_testbound_provision_upsert' 2>&1)" || rc=$?
[[ "$rc" -eq 1 && "$said" == *"the preload's parse could not be read"* && "$said" == *"node --check exited 139"* && "$said" != *"node cannot parse"* ]] \
  && claim_pass "a node that crashes on --check stops the upsert as no verdict read, never as a parse fault" \
  || claim_fail "a node that crashes on --check read rc $rc" "${said:-naught}"
crash_block="$(testbound_fault_block_masked tmp="$TMP_ROOT" match='could not be read' <<<"$said")"
FAULT_LINES+=$'\n\n'"━━ the upsert, a node that crashes on --check · rc $rc"$'\n'"${crash_block//$REPO/<src>}"
written="$(find "$TMP_ROOT/home" -type f | head -n 5)"
[[ -z "$written" ]] \
  && claim_pass "the upsert that read no verdict wrote no file" \
  || claim_fail "the upsert that read no verdict wrote:" "$written"

# 4. a preload that parses lands after the manager reloads the slice, so a run that
#    finds the preload never meets an implicit, uncapped test.slice
rc=0
said="$(ask_bundle src="$REPO" home="$TMP_ROOT/home-clean" call='grove_provision_1_6_8_testbound_provision_upsert' 2>&1)" || rc=$?
reload_at="$(grep -n 'the user manager reloaded test.slice' <<<"$said" | cut -d: -f1)"
preload_at="$(grep -n 'testbound.preload.cjs written' <<<"$said" | cut -d: -f1)"
[[ "$rc" -eq 0 && -n "$reload_at" && -n "$preload_at" && "$reload_at" -lt "$preload_at" ]] \
  && claim_pass "the manager reloads test.slice (line $reload_at) before the preload lands (line $preload_at)" \
  || claim_fail "the reload did not come before the preload (rc $rc)" "${said:-naught}"

# shellcheck source=/dev/null
source "$(dirname "${BASH_SOURCE[0]}")/play.snap.operations.sh"
play_snap_verify dir="$(dirname "${BASH_SOURCE[0]}")/prove.testbound-refuses-a-preload-node-cannot-parse.snap" \
  name=fault-lines actual="$FAULT_LINES" || FAILED=$((FAILED + 1))

[[ "$FAILED" -eq 0 ]] && { echo "🌲 every claim passed"; exit 0; }
echo "💥 MalfunctionError: $FAILED claim(s) failed — each is named above"
exit 1
