#!/usr/bin/env bash
######################################################################
# prove.testbound-skills-say-each-verdict — every testbound skill a human
# meets, in each of its variants, by exit code and by the bytes it prints
#
# .what = runs each skill under a temp HOME, asserts its exit code, and snaps
#         its output (`play.snap.operations.sh`):
#           testbound.get       in: absent · converged · drift · unreadable (💥 1)
#                               · out: drift with its note · converged · no preload
#                               · --quiet · --help · a bad arg (✋ 2)
#           testbound.del       plan · plan with a --why · apply with no human declared
#                               (✋ 2) · apply as a human, a note that says help · again,
#                               box not converged · again, converged · plan, already out
#                               · a marker dir not writable (💥 1) · a bad arg (✋ 2) · --help
#           testbound.set       plan · apply · again, converged · again, box not
#                               converged · plan, already in · a marker dir not
#                               writable (💥 1) · a bad arg (✋ 2) · --help
#           the bundle          the preload it declares: the stub under the
#                               marker, the checkout's preload without it
#           testbound.slots.get no table (✋ 2) · slots free · a mute manager (💥 1)
#                               · a live scope with its process · a stray generation
#                               and an overflow · a bad arg (✋ 2) · --help
#           testbound.runs.peak.get  no record (✋ 2) · samples with no jest (peak 0)
#                               · two runs at once (peak 2) · --since + --top
#                               · --since past every file (✋ 2) · a P line of
#                               another width · a writer unreadable, one that faults
#                               on --days, one with no rss_mb column (💥 1 each)
#                               · a bad arg (✋ 2) · --help
#           testbound.runs.watch  --help · no test.slice answers (✋ 2) · no run
#                               within 1s (✋ 2) · the same with a --cwd filter,
#                               said (✋ 2) · one run watched to its end
#           testbound.sessionless.probe  --help · a bad arg (✋ 2) · a host no
#                               key reaches (✋ 2) · in test.slice (✔ 0) · outside it
#                               (💥 1) · no report (💥 1), each from a stub ssh's fixed
#                               report · the remote half run end to end by a stub ssh
#                               that pipes it into `bash -s`, with no bind in its env
#                               (💥 1) · --here in a shell no sshd started (✋ 2)
#           every valued flag with no value, and each numeric flag given a word (✋ 2)
#
# .not here = the transport, a real sshd: a play cannot place a key this box's own sshd
#         accepts without a write to authorized_keys. the live read is recorded in the
#         route's `.temp/sessionless.proof.md`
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
#         the transcript; named args: skill= rc= label=, optional human=yes (the
#         human seam) and stub=<dir> (fronts PATH), then `--` and its args
# .why  = each case names its own seam and stubs as args, so no case's env reaches
#         the next: a case is decided by its own line, never by the order of the play
ask() {
  local skill="" rc_want="" label="" human="" stub_dir="" skills_dir="$SKILLS" out rc
  while [[ $# -gt 0 && "$1" != "--" ]]; do
    case "$1" in
      skill=*) skill="${1#skill=}" ;;
      rc=*) rc_want="${1#rc=}" ;;
      label=*) label="${1#label=}" ;;
      human=*) human="${1#human=}" ;;
      stub=*) stub_dir="${1#stub=}" ;;
      skills=*) skills_dir="${1#skills=}" ;;
    esac
    shift
  done
  shift
  local path_run="${stub_dir:+$stub_dir:}$ASK_PATH"
  local human_env=(-u __I_AM_HUMAN)
  [[ "$human" == yes ]] && human_env=(__I_AM_HUMAN=true)
  out="$(env -u XDG_CONFIG_HOME -u XDG_STATE_HOME "${human_env[@]}" HOME="$FAKE_HOME" PATH="$path_run" timeout -k 2 60 bash "$skills_dir/$skill.sh" "$@" < /dev/null 2>&1)"; rc=$?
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
# root reads straight through mode 000, so this case needs a caller that is not root
if [[ "$(id -u)" -eq 0 ]]; then
  echo "   ✋ ConstraintError: this play reads a mode-000 file as unreadable, and root reads through it"
  echo "      fix: run it as the seat's own user, not as root"
  exit 2
fi
chmod 000 "$PRELOAD_AT"
ask skill=testbound.get rc=1 label='get: a preload cmp cannot read' --
chmod 644 "$PRELOAD_AT"
place_preload as=checkout
ask skill=testbound.get rc=0 label='get --quiet: in' -- --quiet
ask skill=testbound.get rc=0 label='get --help' -- --help
# a checkout with no preload asset: get finds its bundle by its own path, so a copy of the
#   family in a temp tree with the asset cut cannot render the text; that reads as a
#   checkout gap, never as a drift of the installed file
GAP_TREE="$TMP_ROOT/gaptree"
GAP_SKILLS="$GAP_TREE/.agent/repo=.this/role=any/skills"
GAP_BUNDLE="$GAP_TREE/src/${BUNDLE#"$HERE"/src/}"
mkdir -p "$GAP_SKILLS" "$GAP_BUNDLE"
cp "$SKILLS/testbound.get.sh" "$SKILLS/testbound.operations.sh" "$GAP_SKILLS/"
cp "$BUNDLE/_.sh" "$GAP_BUNDLE/"
ask skill=testbound.get skills="$GAP_SKILLS" rc=1 label='get: a checkout that cannot render the preload' --
ask skill=testbound.del rc=0 label='del: plan' --
# the plan's apply hint keeps the --why it was given, quote and all, so a copy of it keeps the note
ask skill=testbound.del rc=0 label='del: plan with a --why' -- --why "it's a laptop seat"
del_hint_want="apply it, as a human: __I_AM_HUMAN=true rhx testbound.del --mode apply --why 'it'\\''s a laptop seat'"
if [[ "$TRANSCRIPT" == *"$del_hint_want"* ]]; then
  claim_pass "del: the plan's apply hint carries the --why, quote escaped"
else
  claim_fail "del: the plan's apply hint dropped or mangled the --why" "want: $del_hint_want"
fi
ask skill=testbound.del rc=2 label='del --mode apply, no human declared' -- --mode apply
# a note with the word help in it is a note, never a call for help: the marker lands
ask skill=testbound.del rc=0 human=yes label='del --mode apply, as a human, a note that says help' -- --mode apply --why 'a laptop seat; help is at hand'
if [[ "$(head -n 1 "$FAKE_HOME/.config/grove/testbound.optout" 2>/dev/null)" == 'a laptop seat; help is at hand' ]]; then
  claim_pass "del: a --why with the word help in it places the marker, with that note"
else
  claim_fail "del: a --why with the word help in it did not place the marker with its note" \
    "marker: $(head -n 1 "$FAKE_HOME/.config/grove/testbound.optout" 2>&1)"
fi
ask skill=testbound.del rc=0 label='del --mode apply again: already out, box not converged' -- --mode apply
ask skill=testbound.del rc=0 label='del: plan, already out' --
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

# the box converged to the opt-out: the bundle's own stub installed, byte for byte
env -u XDG_CONFIG_HOME HOME="$FAKE_HOME" GROVE_SRC="$HERE/src" \
  bash -c "source '$BUNDLE/_.sh' && grove_provision_1_6_8_testbound_preload_text" > "$PRELOAD_AT"
ask skill=testbound.get rc=0 label='get: out, converged (the bundle'"'"'s stub installed)' --
ask skill=testbound.del rc=0 label='del --mode apply again: already out, converged' -- --mode apply
rm -f "$PRELOAD_AT"
ask skill=testbound.get rc=0 label='get: out, no preload installed' --
# back to the checkout's preload, as the set cases below expect
place_preload as=checkout

ask skill=testbound.set rc=0 label='set: plan' --
ask skill=testbound.set rc=0 label='set --mode apply' -- --mode apply
ask skill=testbound.set rc=0 label='set --mode apply again: already in, converged' -- --mode apply
place_preload as=stub
ask skill=testbound.set rc=0 label='set --mode apply again: already in, box not converged' -- --mode apply
ask skill=testbound.set rc=0 label='set: plan, already in' --
ask skill=testbound.set rc=0 label='set --help' -- --help

# the marker's dir is not writable: each write verb says 💥, names the file, and exits 1
# root writes straight through mode 555; the play refused root above
MARKER_DIR="$FAKE_HOME/.config/grove"
mkdir -p "$MARKER_DIR"; chmod 555 "$MARKER_DIR"
ask skill=testbound.del rc=1 human=yes label='del --mode apply, the marker dir is not writable' -- --mode apply
chmod 755 "$MARKER_DIR"; printf 'a laptop seat\n' > "$MARKER_DIR/testbound.optout"; chmod 555 "$MARKER_DIR"
ask skill=testbound.set rc=1 label='set --mode apply, the marker dir is not writable' -- --mode apply
chmod 755 "$MARKER_DIR"; rm -f "$MARKER_DIR/testbound.optout"

# a valued flag given last, with no value, stops named; ask's 60s bound reads a spin as rc 124
ask skill=testbound.set rc=2 label='set: --mode with no value' -- --mode
ask skill=testbound.del rc=2 label='del: --mode with no value' -- --mode
ask skill=testbound.del rc=2 label='del: --why with no value' -- --mode apply --why
ask skill=testbound.runs.peak.get rc=2 label='peak.get: --top with no value' -- --top
ask skill=testbound.runs.peak.get rc=2 label='peak.get: --since with no value' -- --since
ask skill=testbound.runs.peak.get rc=2 label='peak.get: --dir with no value' -- --dir
ask skill=testbound.runs.watch rc=2 label='watch: --within with no value' -- --within
ask skill=testbound.runs.watch rc=2 label='watch: --scope with no value' -- --scope
ask skill=testbound.runs.watch rc=2 label='watch: --cwd with no value' -- --cwd
ask skill=testbound.sessionless.probe rc=2 label='sessionless.probe: --host with no value' -- --host
# a bad value or a bad arg names its fix, never a bare symptom
ask skill=testbound.set rc=2 label='set: --mode neither plan nor apply' -- --mode banana
ask skill=testbound.del rc=2 label='del: --mode neither plan nor apply' -- --mode banana
ask skill=testbound.runs.watch rc=2 label='watch: --within not a number' -- --within abc
ask skill=testbound.runs.peak.get rc=2 label='peak.get: --top not a number' -- --top abc
ask skill=testbound.get rc=2 label='get: a bad arg' -- --nope
ask skill=testbound.set rc=2 label='set: a bad arg' -- --nope
ask skill=testbound.slots.get rc=2 label='slots.get: a bad arg' -- --nope
ask skill=testbound.runs.watch rc=2 label='watch: a bad arg' -- --nope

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
# a watch with no table cannot tell a crew scope apart: a half-done apply, said, never "no run"
ask skill=testbound.runs.watch rc=2 label='watch: no slot table' -- --within 1
mkdir -p "$FAKE_HOME/.local/share/grove/testbound"
printf 'test-proof-snap0 28-31\ntest-proof-snap1 32-35\n' > "$FAKE_HOME/.local/share/grove/testbound/testbound.slots"
ask skill=testbound.slots.get rc=0 label='slots.get: both slots free' --
ask skill=testbound.slots.get rc=1 stub="$TMP_ROOT/mute" label='slots.get: the manager does not answer' --
# a live scope on slot 0, with one process in it: the tree a human reads mid-run
timeout -k 2 60 systemd-run --user --scope --quiet --collect --slice=test.slice --unit=test-proof-snap0 \
  sleep 30 < /dev/null > /dev/null 2>&1 &
SNAP_SCOPE_PID=$!
# .what = wait until a user scope reads active, 5s at most; named args: unit=
await_scope_active() {
  local unit="${1#unit=}"
  for _ in $(seq 1 50); do
    [[ "$(timeout -k 2 10 systemctl --user is-active "$unit" < /dev/null 2>/dev/null)" == active ]] && return 0
    sleep 0.1
  done
  return 1
}
await_scope_active unit=test-proof-snap0.scope
ask skill=testbound.slots.get rc=0 label='slots.get: slot 0 has a live scope' --
kill "$SNAP_SCOPE_PID" 2>/dev/null; wait "$SNAP_SCOPE_PID" 2>/dev/null
# a slot whose cores also carry a stray generation (-g1) and an overflow (-o<pid>): each its own unit
timeout -k 2 60 systemd-run --user --scope --quiet --collect --slice=test.slice --unit=test-proof-snap1-g1 \
  sleep 30 < /dev/null > /dev/null 2>&1 &
SNAP_GEN_PID=$!
timeout -k 2 60 systemd-run --user --scope --quiet --collect --slice=test.slice --unit=test-proof-snap1-o4242 \
  sleep 30 < /dev/null > /dev/null 2>&1 &
SNAP_OVER_PID=$!
await_scope_active unit=test-proof-snap1-g1.scope
await_scope_active unit=test-proof-snap1-o4242.scope
ask skill=testbound.slots.get rc=0 label='slots.get: slot 1 has a stray generation and an overflow' --
kill "$SNAP_GEN_PID" "$SNAP_OVER_PID" 2>/dev/null; wait "$SNAP_GEN_PID" "$SNAP_OVER_PID" 2>/dev/null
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
# a run in band: a jest bin, no worker records
mkdir -p "$TMP_ROOT/inband/log"
printf 'B\t1764460800\nP\t1764460800\t60\t500\t100\t3.0\t0\t500\t0\ttest-slot0.scope\tnode\tnode /r/c/node_modules/jest/bin/jest.js --runInBand\nB\t1764460860\n' \
  > "$TMP_ROOT/inband/log/2025-11-30.tsv"
ask skill=testbound.runs.peak.get rc=0 label='peak.get: one run in band, no worker records' -- --dir "$TMP_ROOT/inband"
printf 'P\t1764460860\t60\t400\t100\t3.0\n' >> "$TMP_ROOT/busy/log/2025-11-30.tsv"
ask skill=testbound.runs.peak.get rc=0 label='peak.get: a P line of another width' -- --dir "$TMP_ROOT/busy"
ask skill=testbound.runs.peak.get rc=2 label='peak.get: a bad arg' -- --nope
ask skill=testbound.runs.peak.get rc=0 label='peak.get --help' -- --help

# the writer's faults: peak.get finds machine_usage_record by its own path, so a copy of
#   the skill in a temp tree meets the writer that tree has — or none
PEAK_TREE="$TMP_ROOT/peaktree"
PEAK_SKILLS="$PEAK_TREE/.agent/repo=.this/role=any/skills"
mkdir -p "$PEAK_SKILLS" "$PEAK_TREE/src/machine"
cp "$SKILLS/testbound.runs.peak.get.sh" "$PEAK_SKILLS/"
ask skill=testbound.runs.peak.get skills="$PEAK_SKILLS" rc=1 label='peak.get: the record writer is unreadable' -- --dir "$TMP_ROOT/busy"
# .what = place a fake writer in the temp tree; named args: fault=days|column|columns|read
place_fake_writer() {
  local fault="${1#fault=}" columns_p='kind\tts\tpid\tppid\targs\trss_mb\twhere'
  [[ "$fault" == column ]] && columns_p='kind\tts\tpid\tppid\targs\twhere'
  cat > "$PEAK_TREE/src/machine/machine_usage_record" <<WRITER
case "\$1" in
  --columns) [[ "$fault" == columns ]] && exit 1; [[ "\$2" == B ]] && printf 'kind\\tts\\n' || printf '$columns_p\\n' ;;
  --record-dir) printf '%s\\n' "$TMP_ROOT/busy" ;;
  --days) [[ "$fault" == days ]] && exit 1; printf '2025-11-30\\n' ;;
  --read) [[ "$fault" == read ]] && exit 1; printf 'B\\t1764460800\\n' ;;
esac
WRITER
}
place_fake_writer fault=days
ask skill=testbound.runs.peak.get skills="$PEAK_SKILLS" rc=1 label='peak.get: the writer faults on --days' -- --dir "$TMP_ROOT/busy"
place_fake_writer fault=column
ask skill=testbound.runs.peak.get skills="$PEAK_SKILLS" rc=1 label='peak.get: the writer declares no rss_mb column' -- --dir "$TMP_ROOT/busy"
place_fake_writer fault=columns
ask skill=testbound.runs.peak.get skills="$PEAK_SKILLS" rc=1 label='peak.get: the writer does not answer --columns' -- --dir "$TMP_ROOT/busy"
place_fake_writer fault=read
ask skill=testbound.runs.peak.get skills="$PEAK_SKILLS" rc=1 label='peak.get: the writer faults on --read' -- --dir "$TMP_ROOT/busy"
# a read fault says its 💥, never a silent `set -e` exit with no line
if [[ "$TRANSCRIPT" == *"━━ peak.get: the writer faults on --read · rc 1"$'\n'"💥 MalfunctionError: the usage record under "*" could not be read"* ]]; then
  claim_pass "peak.get: a writer that faults on --read is said as 💥, never a silent exit"
else
  claim_fail "peak.get: a writer that faults on --read exited with no 💥 line"
fi

# the watch: its help, no slice, its bound when no run arrives, and one run watched
ask skill=testbound.runs.watch rc=0 label='watch --help' -- --help
ask skill=testbound.runs.watch rc=2 stub="$TMP_ROOT/mute" label='watch: no test.slice answers' --
ask skill=testbound.runs.watch rc=2 label='watch: no run within 1s' -- --within 1
# a filter that matches no run reads as the filter, never as an idle box
ask skill=testbound.runs.watch rc=2 label='watch: no run within 1s, with a --cwd filter' -- --within 1 --cwd "$TMP_ROOT/nowhere"
if [[ "$TRANSCRIPT" == *"no crew jest run with cwd <tmp>/nowhere entered test.slice"* ]]; then
  claim_pass "watch: a filtered timeout names its filter"
else
  claim_fail "watch: a filtered timeout did not name its filter" "want: no crew jest run with cwd <tmp>/nowhere entered test.slice"
fi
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

# one in-band run, seen once: its cmdline sets --runInBand, it starts no worker, and it
#   exits the moment the watch has said its args, so the watch reads it at most once.
#   a signal, never a timer: the fixture polls the watch's own output for that line
mkdir -p "$TMP_ROOT/inbandwatch/node_modules/jest/bin"
cat > "$TMP_ROOT/inbandwatch/node_modules/jest/bin/jest.js" <<'JS'
const fs = require('fs');
const said = process.env.WATCH_SAID;
const until = Date.now() + 30000;
const poll = () => {
  const text = fs.existsSync(said) ? fs.readFileSync(said, 'utf8') : '';
  if (text.includes('default worker count:') || Date.now() > until) process.exit(0);
  setTimeout(poll, 50);
};
poll();
JS
# .what = watch one fixture run that exits once the watch has said its args, and add it
#         to the transcript; named args: dir= unit= label=, then `--` and the run's jest
#         args. sets SEEN_ONCE_OUT and SEEN_ONCE_RC
watch_one_run_seen_once() {
  local dir="${1#dir=}" unit="${2#unit=}" label="${3#label=}"; shift 4
  local said="$TMP_ROOT/$unit.said" watch_pid
  : > "$said"
  env -u XDG_CONFIG_HOME -u XDG_STATE_HOME -u __I_AM_HUMAN HOME="$FAKE_HOME" PATH="$ASK_PATH" \
    timeout -k 2 60 bash "$SKILLS/testbound.runs.watch.sh" --within 20 --scope "$unit" < /dev/null > "$said" 2>&1 &
  watch_pid=$!
  sleep 2
  (cd "$dir" && env -u NODE_OPTIONS GROVE_TESTBOUND_SLOT="$unit" WATCH_SAID="$said" \
    timeout -k 2 60 systemd-run --user --scope --quiet --collect \
    --slice=test.slice --unit="$unit" node node_modules/jest/bin/jest.js "$@" < /dev/null > /dev/null 2>&1)
  wait "$watch_pid"; SEEN_ONCE_RC=$?
  SEEN_ONCE_OUT="$(cat "$said")"
  SEEN_ONCE_OUT="${SEEN_ONCE_OUT//$TMP_ROOT/<tmp>}"
  SEEN_ONCE_OUT="${SEEN_ONCE_OUT//\/user\/$(id -u)\//\/user\/<uid>\/}"
  SEEN_ONCE_OUT="${SEEN_ONCE_OUT//user-$(id -u)/user-<uid>}"
  SEEN_ONCE_OUT="${SEEN_ONCE_OUT//user@$(id -u)/user@<uid>}"
  SEEN_ONCE_OUT="${SEEN_ONCE_OUT//$unit/${unit%-$$}-<n>}"
  TRANSCRIPT+=$'\n'"━━ $label · rc $SEEN_ONCE_RC"$'\n'"$SEEN_ONCE_OUT"$'\n'
}

watch_one_run_seen_once dir="$TMP_ROOT/inbandwatch" unit="test-proof-snapinband-$$" label='watch: one in-band run, seen once' -- --runInBand
if [[ "$SEEN_ONCE_RC" -eq 0 \
  && "$SEEN_ONCE_OUT" == *"default worker count: no — its cmdline sets --runInBand"* \
  && "$SEEN_ONCE_OUT" == *"worker cores: none seen"* \
  && "$SEEN_ONCE_OUT" == *"(read only at its start; a pin set after it is not seen)"* ]]; then
  claim_pass "watch: an in-band run seen once names its flag, no worker, and a pin read only at its start"
else
  claim_fail "watch: an in-band run seen once read rc $SEEN_ONCE_RC" "it said: $(tr '\n' ' ' <<< "$SEEN_ONCE_OUT" | head -c 400)"
fi

# a config that names maxWorkers, the crew default (a percent): once as jest.config.* in
#   the run's cwd, once as the file a -c flag names, so both reads of the config run
mkdir -p "$TMP_ROOT/cfgwatch/node_modules/jest/bin" "$TMP_ROOT/cfgflagwatch/node_modules/jest/bin"
cp "$TMP_ROOT/inbandwatch/node_modules/jest/bin/jest.js" "$TMP_ROOT/cfgwatch/node_modules/jest/bin/jest.js"
cp "$TMP_ROOT/inbandwatch/node_modules/jest/bin/jest.js" "$TMP_ROOT/cfgflagwatch/node_modules/jest/bin/jest.js"
printf "module.exports = { maxWorkers: '50%%' };\n" > "$TMP_ROOT/cfgwatch/jest.config.js"
printf "export default { maxWorkers: '50%%' };\n" > "$TMP_ROOT/cfgflagwatch/jest.unit.config.ts"
watch_one_run_seen_once dir="$TMP_ROOT/cfgwatch" unit="test-proof-snapcfg-$$" label='watch: a run whose jest.config names maxWorkers' --
if [[ "$SEEN_ONCE_RC" -eq 0 && "$SEEN_ONCE_OUT" == *"default worker count: no — jest.config.js names maxWorkers"* ]]; then
  claim_pass "watch: a run whose jest.config.js names maxWorkers reads 'no — jest.config.js names maxWorkers'"
else
  claim_fail "watch: a run whose jest.config.js names maxWorkers read rc $SEEN_ONCE_RC" "it said: $(tr '\n' ' ' <<< "$SEEN_ONCE_OUT" | head -c 400)"
fi
watch_one_run_seen_once dir="$TMP_ROOT/cfgflagwatch" unit="test-proof-snapcfgflag-$$" label='watch: a run whose -c config names maxWorkers' -- -c ./jest.unit.config.ts
if [[ "$SEEN_ONCE_RC" -eq 0 && "$SEEN_ONCE_OUT" == *"default worker count: no — jest.unit.config.ts names maxWorkers"* ]]; then
  claim_pass "watch: a run whose -c file names maxWorkers reads 'no — jest.unit.config.ts names maxWorkers'"
else
  claim_fail "watch: a run whose -c file names maxWorkers read rc $SEEN_ONCE_RC" "it said: $(tr '\n' ' ' <<< "$SEEN_ONCE_OUT" | head -c 400)"
fi

# the watch's cpu share, case by case: a pin never read names no cores to divide by
SHARE_CASES=(
  'cpu_s=8.0 wall=4 ncores=4|200% of one cpu · 50% of its 4 pinned cores'
  'cpu_s=2.0 wall=2 ncores=0|100% of one cpu · its pin unread'
  'cpu_s=0.0 wall=0 ncores=4|n/a (ended within its first second)'
  'cpu_s=0.0 wall=0 ncores=0|n/a (ended within its first second)'
)
for share_case in "${SHARE_CASES[@]}"; do
  share_args="${share_case%%|*}"; share_want="${share_case#*|}"
  # shellcheck disable=SC2086
  share_got="$(HOME="$FAKE_HOME" bash -c "source '$SKILLS/testbound.operations.sh' && testbound_cpu_share $share_args" 2>&1)"
  if [[ "$share_got" == "$share_want" ]]; then
    claim_pass "share of ($share_args) reads: $share_got"
  else
    claim_fail "share of ($share_args) read: ${share_got:-empty}" "wanted: $share_want"
  fi
done

# the sessionless probe: its help, a bad arg, and a host no key reaches (.invalid never resolves)
ask skill=testbound.sessionless.probe rc=0 label='sessionless.probe --help' -- --help
ask skill=testbound.sessionless.probe rc=2 label='sessionless.probe: a bad arg' -- --nope
ask skill=testbound.sessionless.probe rc=2 label='sessionless.probe: no key reaches the host' -- --host testbound-probe.invalid

# the probe's three verdicts, read from a fixed report: a stub ssh answers the key check
#   and returns the tagged lines the remote half prints, so the bytes a caller reads are
#   the renderer's alone, never the shell this play runs from
# .what = a stub ssh dir that returns a fixed remote report; named args: dir= report=
place_stub_ssh() {
  local dir="${1#dir=}" report="${2#report=}"
  mkdir -p "$dir"
  printf '%s\n' "$report" > "$dir/report"
  cat > "$dir/ssh" <<STUB
#!/bin/sh
# the key check: \`ssh … <host> true\`
for arg in "\$@"; do last="\$arg"; done
[ "\$last" = true ] && exit 0
cat > /dev/null
cat "$dir/report"
STUB
  chmod 755 "$dir/ssh"
}
probe_shell=$'SSHD_HOPS\t2\nSSHD_LINE\tbash ← bash ← sshd-session\nSSH_CONN\tset\nSSH_XDG\t\nSSH_SESSION\t'
place_stub_ssh dir="$TMP_ROOT/ssh-green" report="$probe_shell"$'\nREPORT\t{"cgroup":"0::/user.slice/user-4242.slice/user@4242.service/test.slice/test-slot0.scope","cpus":"28-31","parallelism":4,"slot":"test-slot0","preload":"yes"}\nRC\t0'
place_stub_ssh dir="$TMP_ROOT/ssh-red" report="$probe_shell"$'\nREPORT\t{"cgroup":"0::/user.slice/user-4242.slice/session-7.scope","cpus":"0-35","parallelism":36,"slot":"","preload":"no"}\nRC\t0'
place_stub_ssh dir="$TMP_ROOT/ssh-mute" report="$probe_shell"$'\nzsh:1: command not found: node\nRC\t127'
ask skill=testbound.sessionless.probe rc=0 stub="$TMP_ROOT/ssh-green" label='sessionless.probe: jest started in test.slice' --
ask skill=testbound.sessionless.probe rc=1 stub="$TMP_ROOT/ssh-red" label='sessionless.probe: jest started outside test.slice' --
ask skill=testbound.sessionless.probe rc=1 stub="$TMP_ROOT/ssh-mute" label='sessionless.probe: jest did not report' --
# the key check passes, then the run's ssh drops: no report came back, so no verdict
mkdir -p "$TMP_ROOT/ssh-drop"
cat > "$TMP_ROOT/ssh-drop/ssh" <<'STUB'
#!/bin/sh
# the key check: `ssh … <host> true`
for arg in "$@"; do last="$arg"; done
[ "$last" = true ] && exit 0
cat > /dev/null
echo "Connection to localhost closed by remote host." >&2
exit 255
STUB
chmod 755 "$TMP_ROOT/ssh-drop/ssh"
ask skill=testbound.sessionless.probe rc=1 stub="$TMP_ROOT/ssh-drop" label='sessionless.probe: the run ssh drops after the key check' --
if [[ "$TRANSCRIPT" == *"the run via ssh to localhost failed or ran past 120s"*"Connection to localhost closed by remote host."* ]]; then
  claim_pass "sessionless.probe: a dropped run ssh says no report came back, with the ssh's last words"
else
  claim_fail "sessionless.probe: a dropped run ssh did not say its cause" "want: the run via ssh to localhost failed or ran past 120s"
fi

# the remote half itself, run end to end: a stub ssh pipes the probe's own remote half into
#   `bash -s` on this box, so its process walk, its fixture dir, its env drop, its zsh,
#   its fixture jest, and its RC line all run. the run's env carries no NODE_OPTIONS and
#   no node shim, so the fixture jest starts unbound on every box, never in a live slot:
#   the verdict is `outside test.slice`, rc 1, the same wherever the play runs
mkdir -p "$TMP_ROOT/ssh-real"
cat > "$TMP_ROOT/ssh-real/ssh" <<'STUB'
#!/bin/sh
# the key check: `ssh … <host> true`
for arg in "$@"; do last="$arg"; done
[ "$last" = true ] && exit 0
exec bash -s
STUB
chmod 755 "$TMP_ROOT/ssh-real/ssh"
shim_dir="$HOME/.local/share/grove/testbound/bin"
path_noshim="$(tr ':' '\n' <<< "$ASK_PATH" | awk -v s="$shim_dir" '$0 != s' | paste -sd:)"
real_out="$(env -u XDG_CONFIG_HOME -u XDG_STATE_HOME -u NODE_OPTIONS -u __I_AM_HUMAN HOME="$FAKE_HOME" PATH="$TMP_ROOT/ssh-real:$path_noshim" \
  timeout -k 2 120 bash "$SKILLS/testbound.sessionless.probe.sh" < /dev/null 2>&1)"; real_rc=$?
# mask what this box and this run decide: the process line, the cgroup and its scope, the cpus, jest's read
real_masked="$(sed -E \
  -e 's/(├─ )(no sshd ancestor|sshd ancestor [0-9]+ hops? up)$/\1<sshd ancestor, n hops up, or none>/' \
  -e 's/(├─ process line: ).*/\1<the line>/' \
  -e 's/(├─ SSH_CONNECTION: ).*/\1<set|none>/' \
  -e 's/(├─ XDG_RUNTIME_DIR as ssh gave it: ).*/\1<dir|none>/' \
  -e 's/(├─ login session id: ).*/\1<id|none>/' \
  -e 's/(├─ scope: ).*/\1<scope>/' \
  -e 's/(├─ cgroup: ).*/\1<cgroup>/' \
  -e 's/(├─ cores: ).*/\1<cpus> · jest reads <n>, so <n> workers/' <<< "${real_out//$TMP_ROOT/<tmp>}")"
TRANSCRIPT+=$'\n'"━━ sessionless.probe: the remote half run end to end, with no bind in its env · rc $real_rc"$'\n'"$real_masked"$'\n'
if [[ "$real_rc" -eq 1 && "$real_out" == *"jest started outside test.slice"* && "$real_out" == *"preload named in NODE_OPTIONS: no"* && "$real_out" == *"└─ rc: 0"* ]]; then
  claim_pass "sessionless.probe: the remote half ran end to end — its fixture jest reported, rc 0, outside test.slice → rc 1"
else
  claim_fail "sessionless.probe: the remote half run end to end read rc $real_rc" "it said: $(head -n 12 <<< "$real_out" | tr '\n' ' ')"
fi

# --here from a shell no sshd started: run under the user manager, whose process line
#   holds no sshd on any box, so the refusal is the same wherever the play runs
here_out="$(timeout -k 2 60 systemd-run --user --pipe --quiet --wait --collect \
  env -u XDG_CONFIG_HOME HOME="$FAKE_HOME" bash "$SKILLS/testbound.sessionless.probe.sh" --here < /dev/null 2>&1)"; here_rc=$?
TRANSCRIPT+=$'\n'"━━ sessionless.probe --here, in a shell no sshd started · rc $here_rc"$'\n'"${here_out//$TMP_ROOT/<tmp>}"$'\n'
if [[ "$here_rc" -eq 2 && "$here_out" == *"--here runs in a shell no sshd started"* ]]; then
  claim_pass "sessionless.probe --here, in a shell no sshd started → rc 2"
else
  claim_fail "sessionless.probe --here, in a shell no sshd started read rc $here_rc, not 2" "it said: $(head -n 3 <<< "$here_out" | tr '\n' ' ')"
fi

# every refusal in the transcript names its next move, so a human never meets a bare symptom
refusals_bare="$(printf '%s\n' "$TRANSCRIPT" | awk '
  /^━━ / { if (open && !fixed) print label; label = $0; open = ($0 ~ / · rc 2$/); fixed = 0; next }
  /^ *(└─ |├─ )?(fix[^:]*|see|read why): / { fixed = 1 }
  END { if (open && !fixed) print label }')"
if [[ -z "$refusals_bare" ]]; then
  claim_pass "every rc 2 case in the transcript names its next move (a fix:, see:, or read why: line)"
else
  claim_fail "an rc 2 case names no next move" "$(printf '%s' "$refusals_bare" | tr '\n' ';')"
fi

# .what = the transcript with each value that differs per run masked; named args: transcript=
# .why  = each expression names one variance the snapshot tolerates, and only that one
say_transcript_masked() {
  local transcript="${1#transcript=}"
  # shellcheck disable=SC2016
  sed -E \
    `# the box's live jest runs, when the watch began` \
    -e 's/runs alive at start, skipped: [0-9]+/runs alive at start, skipped: <n>/' \
    `# this play's own fixture scope carries its pid` \
    -e "s/test-proof-snapwatch-$$/test-proof-snapwatch-<n>/g" \
    `# process ids` \
    -e 's/(pid|ppid) [0-9]+/\1 <n>/g' \
    `# the cores a slot or run was pinned to` \
    -e 's/(pin|cpus|worker cores:|pin, last seen:) [0-9,-]+/\1 <cpus>/g' \
    `# how this shell reached the box` \
    -e 's/door: XDG_RUNTIME_DIR [a-z]+ · (no sshd ancestor|sshd ancestor [0-9]+ hops? up)/door: XDG_RUNTIME_DIR <set|unset> · <sshd ancestor, n hops up, or none>/' \
    `# a live scope's age, cpu, and ram` \
    -e 's/age [0-9]+s/age <n>s/; s/cpu (n\/a|[0-9]+% of one cpu) on average/cpu <share> on average/; s/ram [0-9]+M/ram <n>M/' \
    `# the watched run's cpu seconds and share` \
    -e 's/cpu: [0-9.]+s over [0-9]+s · .*/cpu: <n>s over <n>s · <share>/' \
    `# the watched run's ram peak` \
    -e 's/ram peak of its scope: [0-9]+M/ram peak of its scope: <n>M/' \
    <<< "$transcript"
}
TRANSCRIPT="$(say_transcript_masked transcript="$TRANSCRIPT")"

# shellcheck source=/dev/null
source "$HERE/.play/permanent/play.snap.operations.sh"
play_snap_verify dir="$HERE/.play/permanent/prove.testbound-skills-say-each-verdict.snap" name=transcript actual="$TRANSCRIPT" \
  || FAILED=$((FAILED + 1))

[[ "$FAILED" -eq 0 ]] && { echo "🌲 every claim passed"; exit 0; }
echo "💥 MalfunctionError: $FAILED claim(s) failed — each is named above"
exit 1
