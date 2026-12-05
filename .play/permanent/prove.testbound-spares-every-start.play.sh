#!/usr/bin/env bash
######################################################################
# prove.testbound-spares-every-start — the testbound preload must never stop
# a seat start: not with the file present, not with the file absent
#
# .what = runs claude, rhx, and a bare node three ways, from THIS checkout's
#         preload (no install needed):
#           present  NODE_OPTIONS names the checkout's preload   → each starts
#           guarded  ~/.zshenv, read by zsh and by bash under a HOME with no
#                    zshenv.d dir, and with an empty one → it names no --require,
#                    errs on neither, and each start succeeds
#           guarded+ the same, under a HOME that has the bundle's zshenv.d file
#                    → it names the --require (the contract is not merely inert)
#         and measures two open questions, as readouts:
#           q10  does claude read NODE_OPTIONS? (a dead --require would stop it)
#           q2   the preload's cost on a cold node start and an rhx start
#
# .why  = a NODE_OPTIONS `--require` of an absent file kills node at start, and
#         every seat starts through rhx, which is node. so a dead preload stops
#         every seat start on the box. this must be true BEFORE any apply to a
#         live grove, so it reads the checkout, never the box's installed copy
#
# ⚠️ .what it does NOT prove
#   - that a jest run is bound: `prove.test-runs-keep-their-bound` (after apply)
#
# guarantee:
#   - it writes no box config: two temp HOMEs, removed by a trap
#   - it prints no secret
#
# usage:
#   rhx play.run --play prove.testbound-spares-every-start
######################################################################
set -uo pipefail

# find src by a FILE IT CONTAINS
REPO="${GROVE_SRC:-}"
if [[ -z "$REPO" ]]; then
  for cand in "$PWD/src" "$HOME/git/more/dev-env-setup/src"; do
    [[ -d "$cand/grove.provision" ]] && { REPO="$cand"; break; }
  done
fi
REPO="${REPO:-$PWD/src}"
PRELOAD="$REPO/grove.provision/1.system/1.6.procs/1.6.8.testbound/testbound.preload.cjs"
ZSHENV="$REPO/grove.provision/2.shell/2.5.zsh/zshenv.sh"
FAILED=0
TMP_ROOT=""

cleanup() { [[ -n "$TMP_ROOT" && -d "$TMP_ROOT" ]] && rm -rf "$TMP_ROOT"; }
trap cleanup EXIT

claim_pass() { echo "   • $1 ✔"; }
claim_fail() { echo "   💥 MalfunctionError: $1"; shift; local why; for why in "$@"; do echo "      ⇒ $why"; done; FAILED=$((FAILED + 1)); }

echo "🌲 prove.testbound-spares-every-start"
echo "   ├─ preload: $PRELOAD"
echo "   └─ zshenv:  $ZSHENV"

if [[ ! -f "$PRELOAD" || ! -f "$ZSHENV" ]]; then
  echo "   💥 MalfunctionError: this checkout lacks the preload or the zshenv — no claim can be asked"
  exit 1
fi

BUNDLE_DIR="$(dirname "$PRELOAD")"
TMP_ROOT="$(mktemp -d)"
mkdir -p "$TMP_ROOT/home-absent" "$TMP_ROOT/home-empty/.local/share/grove/zshenv.d" \
  "$TMP_ROOT/home-present/.local/share/grove/testbound" "$TMP_ROOT/home-present/.local/share/grove/zshenv.d" \
  "$TMP_ROOT/home-stale/.local/share/grove/zshenv.d"
cp "$PRELOAD" "$TMP_ROOT/home-present/.local/share/grove/testbound/testbound.preload.cjs"

# .what = the bundle's own zshenv.d file, rendered under the temp HOME it names;
#         named args: home=<dir>
render_zshenv_d() {
  local home="${1#home=}"
  HOME="$home" GROVE_SRC="$REPO" bash -c \
    "source '$BUNDLE_DIR/_.sh' && grove_provision_1_6_8_testbound_zshenv_text" \
    > "$home/.local/share/grove/zshenv.d/1.6.8.testbound.zsh"
}
render_zshenv_d home="$TMP_ROOT/home-present"
# stale: the zshenv.d file is present, the preload it names is not (a shell born
#   before the preload lands, or after the share dir goes)
render_zshenv_d home="$TMP_ROOT/home-stale"

# .what = the NODE_OPTIONS a fresh shell would carry after it sources ~/.zshenv;
#         named args: home=<dir> shell=zsh|bash
# .why  = zsh reads it at every start; bash reads it in `grove.provision._.sh`
options_under_home() {
  local home="" shell="" arg
  for arg in "$@"; do
    case "$arg" in
      home=*) home="${arg#home=}" ;;
      shell=*) shell="${arg#shell=}" ;;
    esac
  done
  local flag='-f'; [[ "$shell" == "bash" ]] && flag='--norc'
  # a clean env: this seat's own NODE_OPTIONS (set by a live bind) must not leak in
  env -u NODE_OPTIONS HOME="$home" timeout -k 2 10 "$shell" "$flag" -c "source '$ZSHENV' || exit 9; printf %s \"\${NODE_OPTIONS:-}\"" < /dev/null
}

# .what = does a command start (exit 0) under a given NODE_OPTIONS?
#         named args: options=<NODE_OPTIONS>, then `--` and the command
starts_under() {
  local options=""
  while [[ $# -gt 0 && "$1" != "--" ]]; do
    case "$1" in
      options=*) options="${1#options=}" ;;
    esac
    shift
  done
  shift
  NODE_OPTIONS="$options" timeout -k 2 60 "$@" < /dev/null >/dev/null 2>&1
}

# the zshenv.d contract, in both shells that source ~/.zshenv: no dir, an empty dir, the file
for shell in zsh bash; do
  opts_absent="$(options_under_home home="$TMP_ROOT/home-absent" shell="$shell")"; rc_absent=$?
  if [[ "$rc_absent" -eq 0 && "$opts_absent" != *testbound* ]]; then
    claim_pass "$shell: ~/.zshenv names no --require where no zshenv.d dir exists"
  else
    claim_fail "$shell: ~/.zshenv with no zshenv.d dir read rc=$rc_absent" "NODE_OPTIONS = ${opts_absent:-empty}"
  fi
  opts_empty="$(options_under_home home="$TMP_ROOT/home-empty" shell="$shell")"; rc_empty=$?
  if [[ "$rc_empty" -eq 0 && "$opts_empty" != *testbound* ]]; then
    claim_pass "$shell: ~/.zshenv sources an empty zshenv.d with no error"
  else
    claim_fail "$shell: ~/.zshenv over an empty zshenv.d read rc=$rc_empty" "a glob that matches no file aborts zsh; the loop must not" "NODE_OPTIONS = ${opts_empty:-empty}"
  fi
  opts_present="$(options_under_home home="$TMP_ROOT/home-present" shell="$shell")"
  if [[ "$opts_present" == *"$TMP_ROOT/home-present/.local/share/grove/testbound/testbound.preload.cjs"* ]]; then
    claim_pass "$shell: ~/.zshenv names the preload once the bundle's zshenv.d file is present"
  else
    claim_fail "$shell: ~/.zshenv names no preload with the bundle's zshenv.d file present" "NODE_OPTIONS = ${opts_present:-empty}" "the contract is inert both ways, so it proves naught"
  fi
  opts_stale="$(options_under_home home="$TMP_ROOT/home-stale" shell="$shell")"; rc_stale=$?
  if [[ "$rc_stale" -eq 0 && "$opts_stale" != *testbound* ]]; then
    claim_pass "$shell: ~/.zshenv names no --require where the zshenv.d file is present and the preload is absent"
  else
    claim_fail "$shell: ~/.zshenv names a preload that is absent (rc=$rc_stale)" "NODE_OPTIONS = ${opts_stale:-empty}" "a --require of an absent file kills every node at start"
  fi
done
opts_absent="$(options_under_home home="$TMP_ROOT/home-absent" shell=zsh)"
opts_stale="$(options_under_home home="$TMP_ROOT/home-stale" shell=zsh)"

# each start, present and guarded-absent
present_options="--require \"$PRELOAD\""
for label in claude rhx node; do
  cmd=()
  case "$label" in
    claude) cmd=(claude --version) ;;
    rhx)    cmd=(rhx --help) ;;
    node)   cmd=(node -e 0) ;;
  esac
  if ! command -v "${cmd[0]}" >/dev/null 2>&1; then
    claim_fail "$label is absent from PATH, so its start cannot be asked" "fix: run from a camp seat with $label installed"
    continue
  fi
  if starts_under options="$present_options" -- "${cmd[@]}"; then
    claim_pass "$label starts with the preload present"
  else
    claim_fail "$label does not start with the preload present" "NODE_OPTIONS = $present_options"
  fi
  if starts_under options="$opts_absent" -- "${cmd[@]}"; then
    claim_pass "$label starts with the preload file absent"
  else
    claim_fail "$label does not start with the preload file absent" "NODE_OPTIONS = ${opts_absent:-empty}"
  fi
  if starts_under options="$opts_stale" -- "${cmd[@]}"; then
    claim_pass "$label starts with the zshenv.d file present and its preload absent"
  else
    claim_fail "$label does not start with the zshenv.d file present and its preload absent" "NODE_OPTIONS = ${opts_stale:-empty}"
  fi
done

# the gates that run before any slot is asked: a fake jest bin and a jest-named
#   file. neither reaches the manager, so this writes no unit on the box
mkdir -p "$TMP_ROOT/repo/node_modules/jest/bin"
echo "process.stdout.write('ran\n');" > "$TMP_ROOT/repo/node_modules/jest/bin/jest.js"
echo "process.stdout.write('ran\n');" > "$TMP_ROOT/repo/jest.config.helper.js"
for gate in "node_modules/jest/bin/jest.js --listTests|a jest bin with --listTests" \
            "jest.config.helper.js|a jest-named file that is not jest's bin"; do
  argv="${gate%%|*}"; label="${gate##*|}"
  # shellcheck disable=SC2086
  out="$(cd "$TMP_ROOT/repo" && NODE_OPTIONS="$present_options" timeout -k 2 30 node $argv < /dev/null 2>&1)" && rc=0 || rc=$?
  if [[ "$rc" -eq 0 && "$out" == "ran" ]]; then
    claim_pass "$label passes the preload's gates and asks for no slot"
  else
    claim_fail "$label did not pass the gates cleanly (rc=$rc)" "it said: $(printf '%s' "$out" | head -n 2 | tr '\n' ' ')"
  fi
done

# a real run with no slot table beside the preload: the half-done apply. it stops
#   in getAllSlots with ✋ exit 2, before any slot is asked — so no unit is written
mkdir -p "$TMP_ROOT/lone"
cp "$PRELOAD" "$TMP_ROOT/lone/testbound.preload.cjs"
lone_options="--require \"$TMP_ROOT/lone/testbound.preload.cjs\""

# [i001] a marker the process cannot prove — outside test.slice, pinned to no slot, as
#   a stray a test left behind would pass on — is dropped: the run reaches the slot
#   table, never rides unbound. with no table here, that reach is the ✋ exit 2
out="$(cd "$TMP_ROOT/repo" && GROVE_TESTBOUND_SLOT=test-slot0 NODE_OPTIONS="$lone_options" timeout -k 2 30 node node_modules/jest/bin/jest.js < /dev/null 2>&1)" && rc=0 || rc=$?
if [[ "$rc" -eq 2 && "$out" == *"is absent, so this jest run has no slot to take"* && "$out" != *ran* ]]; then
  claim_pass "a marker outside test.slice and off every slot's cores is dropped: the run asks for a slot of its own"
else
  claim_fail "a marker with no proof let the run skip its bound (rc=$rc)" \
    "a stray that carries the marker would hand every shell it starts an unbound jest" \
    "it said: $(printf '%s' "$out" | head -n 2 | tr '\n' ' ')"
fi
out="$(cd "$TMP_ROOT/repo" && NODE_OPTIONS="--require \"$TMP_ROOT/lone/testbound.preload.cjs\"" timeout -k 2 30 node node_modules/jest/bin/jest.js < /dev/null 2>&1)" && rc=0 || rc=$?
out_table_absent="$out"
if [[ "$rc" -eq 2 && "$out" == *"is absent, so this jest run has no slot to take"* && "$out" != *ran* ]]; then
  claim_pass "a jest run with no slot table stops with ✋ exit 2, before jest starts"
else
  claim_fail "a jest run with no slot table read rc=$rc" "it said: $(printf '%s' "$out" | head -n 2 | tr '\n' ' ')"
fi

# the same, with a table present but empty: it must stop loud, never run with no slot
: > "$TMP_ROOT/lone/testbound.slots"
out="$(cd "$TMP_ROOT/repo" && NODE_OPTIONS="--require \"$TMP_ROOT/lone/testbound.preload.cjs\"" timeout -k 2 30 node node_modules/jest/bin/jest.js < /dev/null 2>&1)" && rc=0 || rc=$?
out_table_empty="$out"
if [[ "$rc" -eq 2 && "$out" == *"names no slot, so this jest run has no slot to take"* && "$out" != *ran* ]]; then
  claim_pass "a jest run with an empty slot table stops with ✋ exit 2, before jest starts"
else
  claim_fail "a jest run with an empty slot table read rc=$rc" "it said: $(printf '%s' "$out" | head -n 2 | tr '\n' ' ')"
fi

# a nested jest under a -pinned run — pinned to the very cores of the slot its marker
#   names — proves the marker by its pin, so it rides and asks for no slot
echo "test-slot0 0" > "$TMP_ROOT/lone/testbound.slots"
out="$(cd "$TMP_ROOT/repo" && GROVE_TESTBOUND_SLOT=test-slot0-pinned NODE_OPTIONS="$lone_options" timeout -k 2 30 taskset -c 0 node node_modules/jest/bin/jest.js < /dev/null 2>&1)" && rc=0 || rc=$?
if [[ "$rc" -eq 0 && "$out" == "ran" ]]; then
  claim_pass "a nested jest pinned to its marker's slot cores rides that slot and asks for none"
else
  claim_fail "a nested jest with a proven marker did not ride (rc=$rc)" "it said: $(printf '%s' "$out" | head -n 2 | tr '\n' ' ')"
fi

# the two slot-table refusals a crew reads, snapped: a reword is a reviewed diff
# shellcheck source=/dev/null
source "$(dirname "${BASH_SOURCE[0]}")/play.testbound.operations.sh"
# one blank line before each ━━ title: the space every testbound snap shares
PRELOAD_LINES="$(
  echo ""
  echo "━━ the slot table is absent"
  testbound_preload_lines_masked tmp="$TMP_ROOT" <<<"$out_table_absent"
  echo ""
  echo "━━ the slot table names no slot"
  testbound_preload_lines_masked tmp="$TMP_ROOT" <<<"$out_table_empty"
)"
# shellcheck source=/dev/null
source "$(dirname "${BASH_SOURCE[0]}")/play.snap.operations.sh"
play_snap_verify dir="$(dirname "${BASH_SOURCE[0]}")/prove.testbound-spares-every-start.snap" \
  name=preload-lines actual="$PRELOAD_LINES" || FAILED=$((FAILED + 1))

# q10 — a readout, no verdict: does claude read NODE_OPTIONS at all?
echo "   🔭 q10: claude under a --require of a file that does not exist"
dead_options="--require \"$TMP_ROOT/absent/testbound.preload.cjs\""
if command -v claude >/dev/null 2>&1; then
  out="$(NODE_OPTIONS="$dead_options" timeout -k 2 60 claude --version < /dev/null 2>&1)" && rc=0 || rc=$?
  if [[ "$out" == *"Cannot find module"* ]]; then
    echo "      ├─ rc=$rc · it said Cannot find module — claude READS NODE_OPTIONS"
  elif [[ "$rc" -eq 0 ]]; then
    echo "      ├─ rc=0 — claude ignores NODE_OPTIONS; the preload never runs in a seat's own process"
  else
    echo "      ├─ rc=$rc · $(printf '%s' "$out" | head -n 1)"
  fi
  out="$(NODE_OPTIONS="$dead_options" timeout -k 2 60 rhx --help < /dev/null 2>&1)" && rc=0 || rc=$?
  echo "      ├─ rhx under the same: rc=$rc$([[ "$out" == *"Cannot find module"* ]] && echo ' · Cannot find module — the guard is owed')"
fi

# the control: a bare node MUST die under the dead --require, or the probe above
#   cannot see the defect it asks about, and its rc=0 readouts prove naught
out="$(NODE_OPTIONS="$dead_options" timeout -k 2 60 node -e 0 < /dev/null 2>&1)" && rc=0 || rc=$?
if [[ "$rc" -ne 0 && "$out" == *"Cannot find module"* ]]; then
  claim_pass "the dead --require probe bites: a bare node dies under it (rc=$rc)"
else
  claim_fail "a bare node survives the dead --require probe (rc=$rc)" "the probe cannot see a dead preload, so the q10 readouts above prove naught"
fi

# q2 — a readout, no verdict: the cost of the preload on a start
# .what = mean wall ms of N runs of a command under a NODE_OPTIONS;
#         named args: options=<NODE_OPTIONS> n=<count>, then `--` and the command
mean_ms() {
  local options="" n="" start end i
  while [[ $# -gt 0 && "$1" != "--" ]]; do
    case "$1" in
      options=*) options="${1#options=}" ;;
      n=*) n="${1#n=}" ;;
    esac
    shift
  done
  shift
  start="$(date +%s%N)"
  for ((i = 0; i < n; i++)); do NODE_OPTIONS="$options" timeout -k 2 60 "$@" < /dev/null >/dev/null 2>&1; done
  end="$(date +%s%N)"
  echo $(( (end - start) / n / 1000000 ))
}
# .what = mean wall ms of 20 zsh starts that source ~/.zshenv; named args: home=<dir>
zsh_mean_ms() {
  local home="${1#home=}" start end i
  start="$(date +%s%N)"
  for ((i = 0; i < 20; i++)); do
    env HOME="$home" timeout -k 2 10 zsh -f -c "source '$ZSHENV'" < /dev/null >/dev/null 2>&1
  done
  end="$(date +%s%N)"
  echo $(( (end - start) / 20 / 1000000 ))
}
echo "   🔭 q2: the preload's cost per start"
node_bare="$(mean_ms options='' n=20 -- node -e 0)"
node_pre="$(mean_ms options="$present_options" n=20 -- node -e 0)"
echo "      ├─ node -e 0     · bare ${node_bare}ms · with the preload ${node_pre}ms (mean of 20)"
rhx_bare="$(mean_ms options='' n=5 -- rhx --help)"
rhx_pre="$(mean_ms options="$present_options" n=5 -- rhx --help)"
echo "      ├─ rhx --help · bare ${rhx_bare}ms · with the preload ${rhx_pre}ms (mean of 5)"
# the zshenv.d loop forks a `find` on a box that has the dir: its cost on a zsh start
zsh_none="$(zsh_mean_ms home="$TMP_ROOT/home-absent")"
zsh_dir="$(zsh_mean_ms home="$TMP_ROOT/home-present")"
echo "      └─ zsh + ~/.zshenv · no zshenv.d ${zsh_none}ms · with zshenv.d ${zsh_dir}ms (mean of 20)"

if [[ "$FAILED" -eq 0 ]]; then
  echo "🌲 every claim passed"
  exit 0
fi
echo "💥 MalfunctionError: $FAILED claim(s) failed — each is named above"
exit 1
