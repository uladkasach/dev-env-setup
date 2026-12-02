#!/usr/bin/env bash
######################################################################
# prove.testbound-skills-say-each-verdict — every testbound skill a human
# meets, in each of its variants, by exit code and by the bytes it prints
#
# .what = runs each skill under a temp HOME, asserts its exit code, and snaps
#         its output (`play.snap.operations.sh`):
#           testbound.get       in: absent · converged · drift · unreadable (💥 1)
#                               · out: drift with its note · --quiet · --help
#           testbound.del       plan · apply with no tty (✋ 2) · apply as a human
#                               · again, box not converged · a bad arg (✋ 2) · --help
#           testbound.set       plan · apply · again, converged · again, box not
#                               converged · --help
#           the bundle          the preload it declares: the stub under the
#                               marker, the checkout's preload without it
#           testbound.slots.get no table (✋ 2) · slots free · a mute manager (💥 1)
#                               · a live scope with its process · --help
#           testbound.runs.peak.get  no record (✋ 2) · samples with no jest (peak 0)
#                               · two runs at once (peak 2) · --since + --top
#                               · --since past every file (✋ 2) · a P line of
#                               another width · a bad arg (✋ 2) · --help
#           testbound.runs.watch  --help · no test.slice answers (✋ 2) · no run
#                               within 1s (✋ 2) · one run watched to its end
#           testbound.sessionless.probe  --help · a bad arg (✋ 2) · a host no
#                               key reaches (✋ 2)
#
# .not here = the probe's `--here` and its ssh runs. each reads the caller's own
#         process line up to an sshd, so its bytes and its verdict depend on the
#         shell the play is run from; the live read is recorded in the route's
#         `.temp/sessionless.proof.md`
#
# .why  = a word assert proves a phrase is there, never that the rest of the
#         line still reads right (`rule.require.contract-snapshot-exhaustiveness`)
#
# guarantee:
#   - it writes no box config: one temp HOME, removed by a trap. the slot table
#     names `test-proof-snap*`, so no crew slot is read as its own
#
# usage:
#   rhx play.run --play prove.testbound-skills-say-each-verdict
#   rhx play.run --play prove.testbound-skills-say-each-verdict --resnap
######################################################################
set -uo pipefail

HERE="$(cd -- "$(dirname "${BASH_SOURCE[0]}")/../.." && pwd)"
SKILLS="$HERE/.agent/repo=.this/role=any/skills"
BUNDLE="$HERE/src/grove.provision/1.system/1.6.procs/1.6.8.testbound"
FAILED=0
TMP_ROOT=""
TRANSCRIPT=""

cleanup() { [[ -n "$TMP_ROOT" && -d "$TMP_ROOT" ]] && rm -rf "$TMP_ROOT"; }
trap cleanup EXIT

claim_pass() { echo "   • $1 ✔"; }
claim_fail() { echo "   💥 MalfunctionError: $1"; shift; local why; for why in "$@"; do echo "      ⇒ $why"; done; FAILED=$((FAILED + 1)); }

echo "🌲 prove.testbound-skills-say-each-verdict"
echo "   └─ skills: $SKILLS"

TMP_ROOT="$(mktemp -d)"
FAKE_HOME="$TMP_ROOT/home"
mkdir -p "$FAKE_HOME"
# the PATH a skill runs under; a case may front it with a stub dir
ASK_PATH="$PATH"

# .what = run one skill under the temp HOME, assert its exit, add its output to
#         the transcript; named args: skill= rc= label=, then `--` and its args
ask() {
  local skill="" rc_want="" label="" out rc
  while [[ $# -gt 0 && "$1" != "--" ]]; do
    case "$1" in
      skill=*) skill="${1#skill=}" ;;
      rc=*) rc_want="${1#rc=}" ;;
      label=*) label="${1#label=}" ;;
    esac
    shift
  done
  shift
  out="$(env -u XDG_CONFIG_HOME -u XDG_STATE_HOME HOME="$FAKE_HOME" PATH="$ASK_PATH" timeout -k 2 60 bash "$SKILLS/$skill.sh" "$@" < /dev/null 2>&1)"; rc=$?
  # mask what differs per run: the temp root, this uid
  out="${out//$TMP_ROOT/<tmp>}"
  out="${out//\/user\/$(id -u)\//\/user\/<uid>\/}"
  out="${out//user-$(id -u)/user-<uid>}"
  out="${out//user@$(id -u)/user@<uid>}"
  TRANSCRIPT+=$'\n'"━━ $label · rc $rc"$'\n'"$out"$'\n'
  if [[ "$rc" -eq "$rc_want" ]]; then
    claim_pass "$label → rc $rc"
  else
    claim_fail "$label read rc $rc, not $rc_want" "it said: $(printf '%s' "$out" | head -n 3 | tr '\n' ' ')"
  fi
}

# .what = place a preload under the temp HOME, as an apply would; named args:
#         as=checkout (the real preload) | as=stub (the opt-out stub's first line)
PRELOAD_AT="$FAKE_HOME/.local/share/grove/testbound/testbound.preload.cjs"
place_preload() {
  mkdir -p "$(dirname "$PRELOAD_AT")"
  case "${1#as=}" in
    checkout) cat "$BUNDLE/testbound.preload.cjs" > "$PRELOAD_AT" ;;
    stub) printf "'use strict';\n// testbound: inert\n" > "$PRELOAD_AT" ;;
  esac
}

# the family over the election, and the box's converge to it
ask skill=testbound.get rc=0 label='get: no marker, no preload' --
place_preload as=checkout
ask skill=testbound.get rc=0 label='get: in, converged' --
place_preload as=stub
ask skill=testbound.get rc=0 label='get: in, drift (a stub left from an opt-out)' --
chmod 000 "$PRELOAD_AT"
ask skill=testbound.get rc=1 label='get: a preload cmp cannot read' --
chmod 644 "$PRELOAD_AT"
place_preload as=checkout
ask skill=testbound.get rc=0 label='get --quiet: in' -- --quiet
ask skill=testbound.get rc=0 label='get --help' -- --help
ask skill=testbound.del rc=0 label='del: plan' --
ask skill=testbound.del rc=2 label='del --mode apply, no tty' -- --mode apply
__I_AM_HUMAN=true ask skill=testbound.del rc=0 label='del --mode apply, as a human' -- --mode apply --why 'a laptop seat'
ask skill=testbound.del rc=0 label='del --mode apply again: already out, box not converged' -- --mode apply
ask skill=testbound.del rc=2 label='del: a bad arg' -- --nope
ask skill=testbound.del rc=0 label='del --help' -- --help
ask skill=testbound.get rc=0 label='get: out, drift, note shown' --
ask skill=testbound.get rc=0 label='get --quiet: out' -- --quiet

# the bundle's declared preload follows the election, through its one reader
stub="$(env -u XDG_CONFIG_HOME HOME="$FAKE_HOME" GROVE_SRC="$HERE/src" bash -c "source '$BUNDLE/_.sh' && grove_provision_1_6_8_testbound_preload_text")"
if [[ "$stub" == *"testbound: inert"* && "$stub" != *"busctl"* ]]; then
  claim_pass "with the marker in place, the bundle declares the inert stub"
else
  claim_fail "with the marker in place, the bundle declares the real preload" "first line: $(head -n 1 <<< "$stub")"
fi

ask skill=testbound.set rc=0 label='set: plan' --
ask skill=testbound.set rc=0 label='set --mode apply' -- --mode apply
ask skill=testbound.set rc=0 label='set --mode apply again: already in, converged' -- --mode apply
place_preload as=stub
ask skill=testbound.set rc=0 label='set --mode apply again: already in, box not converged' -- --mode apply
ask skill=testbound.set rc=0 label='set --help' -- --help

real="$(env -u XDG_CONFIG_HOME HOME="$FAKE_HOME" GROVE_SRC="$HERE/src" bash -c "source '$BUNDLE/_.sh' && grove_provision_1_6_8_testbound_preload_text")"
if cmp -s <(printf '%s\n' "$real") <(cat "$BUNDLE/testbound.preload.cjs"); then
  claim_pass "with no marker, the bundle declares the checkout's preload, byte for byte"
else
  claim_fail "with no marker, the bundle declares bytes other than the checkout's preload"
fi

# a manager that never answers: every systemctl call fails, as a mute bus reads
mkdir -p "$TMP_ROOT/mute"
printf '#!/bin/sh\nexit 1\n' > "$TMP_ROOT/mute/systemctl"
chmod 755 "$TMP_ROOT/mute/systemctl"

# the slots
ask skill=testbound.slots.get rc=2 label='slots.get: no slot table' --
mkdir -p "$FAKE_HOME/.local/share/grove/testbound"
printf 'test-proof-snap0 28-31\ntest-proof-snap1 32-35\n' > "$FAKE_HOME/.local/share/grove/testbound/testbound.slots"
ask skill=testbound.slots.get rc=0 label='slots.get: both slots free' --
ASK_PATH="$TMP_ROOT/mute:$PATH" ask skill=testbound.slots.get rc=1 label='slots.get: the manager does not answer' --
# a live scope on slot 0, with one process in it: the tree a human reads mid-run
timeout -k 2 60 systemd-run --user --scope --quiet --collect --slice=test.slice --unit=test-proof-snap0 \
  sleep 30 < /dev/null > /dev/null 2>&1 &
SNAP_SCOPE_PID=$!
for _ in $(seq 1 50); do
  [[ "$(timeout -k 2 10 systemctl --user is-active test-proof-snap0.scope 2>/dev/null)" == active ]] && break
  sleep 0.1
done
ask skill=testbound.slots.get rc=0 label='slots.get: slot 0 has a live scope' --
kill "$SNAP_SCOPE_PID" 2>/dev/null; wait "$SNAP_SCOPE_PID" 2>/dev/null
ask skill=testbound.slots.get rc=0 label='slots.get --help' -- --help

# the peak, over fixture usage records
ask skill=testbound.runs.peak.get rc=2 label='peak.get: no record' --
mkdir -p "$TMP_ROOT/quiet/log" "$TMP_ROOT/busy/log"
printf 'B\t1764460800\nP\t1764460800\t60\t100\t1\t2.0\t0\t400\t0\tclaude.slice\tnode\tnode /usr/bin/claude\nB\t1764460860\n' \
  > "$TMP_ROOT/quiet/log/2025-11-30.tsv"
{
  printf 'B\t1764460800\n'
  printf 'P\t1764460800\t60\t200\t100\t3.0\t0\t500\t0\ttest-slot0.scope\tnode\tnode /r/a/node_modules/jest/bin/jest.js\n'
  printf 'P\t1764460800\t60\t201\t200\t9.0\t0\t900\t0\ttest-slot0.scope\tnode\tnode /r/a/node_modules/jest-worker/build/workers/processChild.js\n'
  printf 'P\t1764460800\t60\t300\t100\t3.0\t0\t500\t0\ttest-slot1.scope\tnode\tnode /r/b/node_modules/.bin/jest --ci\n'
  printf 'B\t1764460860\n'
  printf 'P\t1764460860\t60\t200\t100\t3.0\t0\t500\t0\ttest-slot0.scope\tnode\tnode /r/a/node_modules/jest/bin/jest.js\n'
} > "$TMP_ROOT/busy/log/2025-11-30.tsv"
ask skill=testbound.runs.peak.get rc=0 label='peak.get: samples, no jest' -- --dir "$TMP_ROOT/quiet"
ask skill=testbound.runs.peak.get rc=0 label='peak.get: two runs at once' -- --dir "$TMP_ROOT/busy"
ask skill=testbound.runs.peak.get rc=0 label='peak.get --since the record day --top 1' -- --dir "$TMP_ROOT/busy" --since 2025-11-30 --top 1
ask skill=testbound.runs.peak.get rc=2 label='peak.get --since past every day-file' -- --dir "$TMP_ROOT/busy" --since 2025-12-01
printf 'P\t1764460860\t60\t400\t100\t3.0\n' >> "$TMP_ROOT/busy/log/2025-11-30.tsv"
ask skill=testbound.runs.peak.get rc=0 label='peak.get: a P line of another width' -- --dir "$TMP_ROOT/busy"
ask skill=testbound.runs.peak.get rc=2 label='peak.get: a bad arg' -- --nope
ask skill=testbound.runs.peak.get rc=0 label='peak.get --help' -- --help

# the watch: its help, no slice, its bound when no run arrives, and one run watched
ask skill=testbound.runs.watch rc=0 label='watch --help' -- --help
ASK_PATH="$TMP_ROOT/mute:$PATH" ask skill=testbound.runs.watch rc=2 label='watch: no test.slice answers' --
ask skill=testbound.runs.watch rc=2 label='watch: no run within 1s' -- --within 1
# one fixture run, in a scope the watch reads as a crew's: a jest bin and one worker
mkdir -p "$TMP_ROOT/watched/node_modules/jest/bin" "$TMP_ROOT/watched/node_modules/jest-worker/build/workers"
printf 'setTimeout(() => {}, 4000);\n' > "$TMP_ROOT/watched/node_modules/jest-worker/build/workers/processChild.js"
cat > "$TMP_ROOT/watched/node_modules/jest/bin/jest.js" <<'JS'
const cp = require('child_process');
const path = require('path');
cp.spawnSync(process.execPath, [path.join(__dirname, '../../jest-worker/build/workers/processChild.js')], { stdio: 'ignore' });
JS
ask_watch_bg() {
  sleep 2
  # GROVE_TESTBOUND_SLOT: an installed preload sees a run already bound, so it takes no crew slot
  (cd "$TMP_ROOT/watched" && env -u NODE_OPTIONS GROVE_TESTBOUND_SLOT="test-proof-snapwatch-$$" \
    timeout -k 2 60 systemd-run --user --scope --quiet --collect \
    --slice=test.slice --unit="test-proof-snapwatch-$$" node node_modules/jest/bin/jest.js < /dev/null > /dev/null 2>&1)
}
ask_watch_bg &
WATCHED_PID=$!
ask skill=testbound.runs.watch rc=0 label='watch: one run, watched to its end' -- --within 20 --scope "test-proof-snapwatch-$$"
wait "$WATCHED_PID" 2>/dev/null

# the sessionless probe: its help, a bad arg, and a host no key reaches (.invalid never resolves)
ask skill=testbound.sessionless.probe rc=0 label='sessionless.probe --help' -- --help
ask skill=testbound.sessionless.probe rc=2 label='sessionless.probe: a bad arg' -- --nope
ask skill=testbound.sessionless.probe rc=2 label='sessionless.probe: no key reaches the host' -- --host testbound-probe.invalid

# what differs per run: the box's live run count, pids, cores, seconds, and bytes
TRANSCRIPT="$(sed -E \
  -e 's/runs alive at start, skipped: [0-9]+/runs alive at start, skipped: <n>/' \
  -e "s/test-proof-snapwatch-$$/test-proof-snapwatch-<n>/g" \
  -e 's/(pid|ppid) [0-9]+/\1 <n>/g' \
  -e 's/(pin|cpus|their cores:|pin, last seen:) [0-9,-]+/\1 <cpus>/g' \
  -e 's/door: XDG_RUNTIME_DIR [a-z]+ · sshd ancestor [a-z0-9]+ hop/door: XDG_RUNTIME_DIR <set|unset> · sshd ancestor <n> hop/' \
  -e 's/age [0-9]+s/age <n>s/; s/cpu (n\/a|[0-9]+% of one cpu) on average/cpu <share> on average/; s/ram [0-9]+M/ram <n>M/' \
  -e 's/cpu: [0-9.]+s over [0-9]+s · .*/cpu: <n>s over <n>s · <share>/' \
  -e 's/ram peak of its scope: [0-9]+M/ram peak of its scope: <n>M/' \
  <<< "$TRANSCRIPT")"

# shellcheck source=/dev/null
source "$HERE/.play/permanent/play.snap.operations.sh"
play_snap_verify dir="$HERE/.play/permanent/prove.testbound-skills-say-each-verdict.snap" name=transcript actual="$TRANSCRIPT" \
  || FAILED=$((FAILED + 1))

[[ "$FAILED" -eq 0 ]] && { echo "🌲 every claim passed"; exit 0; }
echo "💥 $FAILED claim(s) failed — each is named above"
exit 1
