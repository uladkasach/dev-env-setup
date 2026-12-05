#!/usr/bin/env bash
######################################################################
# prove.testbound-provision-says-each-line — every line the bundle prints to an
# operator matches its snapshot
#
# .what = runs the bundle's two halves from THIS checkout under a fake HOME:
#           the verify on a box with no bound → the claims a plan prints
#           the upsert from that same box     → the apply lines, in order
#           the verify after it               → the claims it then passes
#         then, with the opt-out marker placed on that same HOME:
#           the verify                        → the real preload read as drift
#           the upsert                        → the opt-out line, the inert stub
#           the verify after it               → the stub read as the opt-out asks
#         then the upsert on a fresh HOME, with a fake pgrep that names one, then two,
#         real processes the play starts → the in-flight lines, singular and plural
#         each run's lines are masked for the temp dir, the box's cores, and
#         the uid, then compared to `<play>.snap/provision-lines.snap`
#
# .why  = the plan and apply lines are what an operator reads to know the bound
#         landed; a reword must be a reviewed diff, never a silent drift
#
# guarantee:
#   - it writes no box config: each run uses a fake HOME in a temp dir, removed
#     by a trap. the upsert asks the real user manager for one `daemon-reload`,
#     which re-reads the box's own units and changes none
#   - a fake `pgrep` that finds no jest run keeps the in-flight lines out, since
#     the box's live crew runs differ per run
#
# usage:
#   rhx play.run --play prove.testbound-provision-says-each-line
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

echo "🌲 prove.testbound-provision-says-each-line"
echo "   └─ bundle: $BUNDLE"

if [[ ! -f "$BUNDLE/_.sh" || ! -f "$BUNDLE/provision.upsert.sh" || ! -f "$BUNDLE/provision.verify.sh" ]]; then
  echo "   💥 MalfunctionError: this checkout lacks the testbound bundle — no claim can be asked"
  exit 1
fi

TMP_ROOT="$(mktemp -d)"
mkdir -p "$TMP_ROOT/home" "$TMP_ROOT/no-runs"
printf '#!/bin/sh\nexit 1\n' > "$TMP_ROOT/no-runs/pgrep"
chmod 755 "$TMP_ROOT/no-runs/pgrep"

# .what = run one bundle procedure from this checkout under the fake HOME, with
#         stdout and stderr in one stream; named args: call=
ask_bundle() {
  local call="${1#call=}"
  # XDG_CONFIG_HOME is dropped, so the opt-out marker path follows the fake HOME
  env -u XDG_CONFIG_HOME HOME="$TMP_ROOT/home" GROVE_SRC="$REPO" PATH="$TMP_ROOT/no-runs:$PATH" bash -c '
    source "$GROVE_SRC/'"$BUNDLE_REL"'/_.sh"
    source "$GROVE_SRC/'"$BUNDLE_REL"'/provision.upsert.sh"
    source "$GROVE_SRC/'"$BUNDLE_REL"'/provision.verify.sh"
    '"$call" 2>&1
}

# .what = the lines with each value that differs per box or per run masked; reads stdin
mask_lines() {
  sed -E \
    -e "s#$TMP_ROOT#<tmp>#g" \
    -e 's/cores [0-9,-]+/cores <cpus>/g' -e 's/= [0-9]+-[0-9]+/= <cpus>/g' \
    -e 's/top ([0-9]+) of [0-9]+ cores/top \1 of <n> cores/' \
    -e 's/CPUQuota=[0-9]+%/CPUQuota=<pct>/; s/CPUQuota=, /CPUQuota=<pct>, /' \
    -e 's/user@[0-9]+/user@<uid>/g' \
    -e 's/systemd [0-9]+ takes/systemd <n> takes/'
}

rc_plan=0; said_plan="$(ask_bundle call='grove_provision_1_6_8_testbound_provision_verify')" || rc_plan=$?
rc_apply=0; said_apply="$(ask_bundle call='grove_provision_1_6_8_testbound_provision_upsert')" || rc_apply=$?
rc_after=0; said_after="$(ask_bundle call='grove_provision_1_6_8_testbound_provision_verify')" || rc_after=$?

[[ "$rc_plan" -ne 0 && "$said_plan" == *"✋ ConstraintError: test.slice is absent"* ]] \
  && claim_pass "the verify on a box with no bound names each absent artifact (rc $rc_plan)" \
  || claim_fail "the verify on a box with no bound read rc $rc_plan" "${said_plan:-naught}"
[[ "$rc_apply" -eq 0 ]] \
  && claim_pass "the upsert lands every artifact (rc 0)" \
  || claim_fail "the upsert read rc $rc_apply" "${said_apply:-naught}"
# the fake HOME's unit is never the one the real manager loaded, so the slice claim
#   stays ✋ after the apply; every file claim passes
[[ "$said_after" == *"testbound.preload.cjs matches this checkout ✔"* && "$said_after" == *"the zshenv.d file matches this checkout ✔"* ]] \
  && claim_pass "after the upsert, every file claim passes" \
  || claim_fail "after the upsert, a file claim still fails" "${said_after:-naught}"

# the opt-out arm, on the same fake HOME: a human places the marker, so the real
#   preload is now drift; the apply converges it to the inert stub; the verify agrees
mkdir -p "$TMP_ROOT/home/.config/grove"
printf 'a laptop seat\n' > "$TMP_ROOT/home/.config/grove/testbound.optout"
rc_out_drift=0; said_out_drift="$(ask_bundle call='grove_provision_1_6_8_testbound_provision_verify')" || rc_out_drift=$?
rc_out_apply=0; said_out_apply="$(ask_bundle call='grove_provision_1_6_8_testbound_provision_upsert')" || rc_out_apply=$?
rc_out_after=0; said_out_after="$(ask_bundle call='grove_provision_1_6_8_testbound_provision_verify')" || rc_out_after=$?

[[ "$rc_out_drift" -ne 0 && "$said_out_drift" == *"✋ ConstraintError: this seat opted out, and testbound.preload.cjs is not the inert stub"* ]] \
  && claim_pass "with the marker placed, the verify names the real preload as drift (rc $rc_out_drift)" \
  || claim_fail "with the marker placed, the verify read rc $rc_out_drift" "${said_out_drift:-naught}"
[[ "$rc_out_apply" -eq 0 && "$said_out_apply" == *"🌙 testbound: this seat opted out"* && "$said_out_apply" == *"testbound.preload.cjs written as the inert stub ✔"* ]] \
  && claim_pass "the upsert under the marker says the opt-out and writes the inert stub (rc 0)" \
  || claim_fail "the upsert under the marker read rc $rc_out_apply" "${said_out_apply:-naught}"
[[ "$said_out_after" == *"testbound.preload.cjs is the inert stub, as this seat's opt-out asks ✔"* ]] \
  && claim_pass "after it, the verify reads the inert stub as the opt-out asks" \
  || claim_fail "after it, the verify did not read the inert stub" "${said_out_after:-naught}"

# the in-flight arm: jest runs this seat started before the apply, outside test.slice.
#   a fake pgrep names real sleep processes the play starts in its own dir, so the
#   lines read a real cgroup and cwd; it counts no workers, as a --runInBand run has none
mkdir -p "$TMP_ROOT/inflight"
(cd "$TMP_ROOT/inflight" && exec sleep 60) < /dev/null > /dev/null 2>&1 &
INFLIGHT_A=$!
(cd "$TMP_ROOT/inflight" && exec sleep 60) < /dev/null > /dev/null 2>&1 &
INFLIGHT_B=$!
# .what = a fake pgrep dir that names the given pids as jest runs; named args: dir= pids=
place_fake_pgrep() {
  local dir="${1#dir=}" pids="${2#pids=}"
  mkdir -p "$dir"
  printf '#!/bin/sh\n# a worker count (-c): none\ncase " $* " in *" -c "*) echo 0; exit 1 ;; esac\nprintf "%%s\\n" %s\n' "$pids" > "$dir/pgrep"
  chmod 755 "$dir/pgrep"
}
# .what = the upsert on a fresh HOME, with a given pgrep dir first on PATH; named args: home= pgrep=
ask_upsert_inflight() {
  local home="${1#home=}" pgrep_dir="${2#pgrep=}"
  env -u XDG_CONFIG_HOME HOME="$home" GROVE_SRC="$REPO" PATH="$pgrep_dir:$PATH" bash -c '
    source "$GROVE_SRC/'"$BUNDLE_REL"'/_.sh"
    source "$GROVE_SRC/'"$BUNDLE_REL"'/provision.upsert.sh"
    grove_provision_1_6_8_testbound_provision_upsert' 2>&1
}
place_fake_pgrep dir="$TMP_ROOT/pgrep-one" pids="$INFLIGHT_A"
place_fake_pgrep dir="$TMP_ROOT/pgrep-two" pids="$INFLIGHT_A $INFLIGHT_B"
said_inflight_one="$(ask_upsert_inflight home="$TMP_ROOT/home-one" pgrep="$TMP_ROOT/pgrep-one")"
said_inflight_two="$(ask_upsert_inflight home="$TMP_ROOT/home-two" pgrep="$TMP_ROOT/pgrep-two")"
kill "$INFLIGHT_A" "$INFLIGHT_B" 2>/dev/null; wait "$INFLIGHT_A" "$INFLIGHT_B" 2>/dev/null
[[ "$said_inflight_one" == *"🌙 1 jest run started before this apply stays unbound until it ends"* ]] \
  && claim_pass "one run that began outside test.slice is named, in the singular" \
  || claim_fail "one prior run read:" "${said_inflight_one:-naught}"
[[ "$said_inflight_two" == *"🌙 2 jest runs started before this apply stay unbound until they end"* ]] \
  && claim_pass "two runs that began outside test.slice are named, in the plural" \
  || claim_fail "two prior runs read:" "${said_inflight_two:-naught}"
# .what = the in-flight block alone, its pids masked; reads stdin
inflight_block() { awk '/^   🌙 .*jest run/ { on = 1 } on { print }' | mask_lines | sed -E 's/pid [0-9]+/pid <n>/g'; }

# one blank line before each ━━ title: the space every testbound snap shares
PROVISION_LINES="$(
  echo ""
  echo "━━ the fixture: every block runs against <tmp>/home, a HOME this box's user manager"
  echo "   never loads. so the upsert's reload line is ✔ (the manager reloaded), and each verify"
  echo "   still reads ✋ on the load line: the live manager loaded its own unit, never this one."
  echo "   a live box's green verify is snapped by prove.test-runs-keep-their-bound (verify-green)"
  echo ""
  echo "━━ verify, a box with no bound · rc $rc_plan"
  mask_lines <<<"$said_plan"
  echo ""
  echo "━━ upsert · rc $rc_apply"
  mask_lines <<<"$said_apply"
  echo ""
  echo "━━ verify, after the upsert (the load line ✋ is the fixture HOME, above) · rc $rc_after"
  mask_lines <<<"$said_after"
  echo ""
  echo "━━ verify, the seat opted out and the real preload still installed · rc $rc_out_drift"
  mask_lines <<<"$said_out_drift"
  echo ""
  echo "━━ upsert, the seat opted out · rc $rc_out_apply"
  mask_lines <<<"$said_out_apply"
  echo ""
  echo "━━ verify, the seat opted out, after the upsert (the load line ✋ is the fixture HOME, above) · rc $rc_out_after"
  mask_lines <<<"$said_out_after"
  echo ""
  echo "━━ upsert, one jest run began before it (its last lines)"
  inflight_block <<<"$said_inflight_one"
  echo ""
  echo "━━ upsert, two jest runs began before it (its last lines)"
  inflight_block <<<"$said_inflight_two"
)"
# shellcheck source=/dev/null
source "$(dirname "${BASH_SOURCE[0]}")/play.snap.operations.sh"
play_snap_verify dir="$(dirname "${BASH_SOURCE[0]}")/prove.testbound-provision-says-each-line.snap" \
  name=provision-lines actual="$PROVISION_LINES" || FAILED=$((FAILED + 1))

[[ "$FAILED" -eq 0 ]] && { echo "🌲 every claim passed"; exit 0; }
echo "💥 MalfunctionError: $FAILED claim(s) failed — each is named above"
exit 1
