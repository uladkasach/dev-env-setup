#!/usr/bin/env bash
######################################################################
# prove.testbound-faults-say-their-cause — each fault the bound can meet stops or
# marks the run with the line that names it, never a silent run and never a lie
#
# .what = runs THIS checkout's preload from a temp dir, with a private slot table
#         (`test-proof-fault*` on the box's real blocks), three faults:
#           1. the user manager refuses the scope (a busctl that says "access
#              denied") → 💥 MalfunctionError, exit 1, and jest never ran
#           2. test.slice is an implicit slice (a manager that reads
#              MemoryMax=infinity) → 💥 MalfunctionError, exit 1, jest never ran
#           3. a worker is killed for ram (the run's own scope capped at 96M, a
#              child that grows past it) → ✋ ConstraintError "killed for ram" at
#              jest's exit, with the kernel's oom_kill count, and no other run
#           3b. the same kill while a second run keeps the other slot → the ✋ names
#              that run as load on the one cap, and the fix waits on it
#
# .why  = the vision promises each line; a fault that read as a test failure, or
#         a run that went on unbound, is the defect the bound exists to stop
#
# ⚠️ .needs = test.slice loaded from its unit (the bind need not be live, since
#         this play brings its own preload)
#
# guarantee:
#   - it touches no crew's slot: its scopes carry the `test-proof-` prefix
#   - the ram cap lands on the fixture's own scope alone, `--runtime`, so it
#     ends with the scope; test.slice and every crew scope keep their caps
#   - it writes no box config: one temp dir, removed by a trap
#
# usage:
#   rhx play.run --play prove.testbound-faults-say-their-cause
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

echo "🌲 prove.testbound-faults-say-their-cause"
echo "   └─ bundle: $BUNDLE"

if [[ ! -f "$BUNDLE/testbound.preload.cjs" || ! -f "$BUNDLE/_.sh" ]]; then
  echo "   💥 MalfunctionError: this checkout lacks the testbound bundle — no claim can be asked"
  exit 1
fi
if [[ "$(timeout -k 2 10 systemctl --user show test.slice -p FragmentPath --value < /dev/null 2>/dev/null)" != "$HOME/.config/systemd/user/test.slice" ]]; then
  echo "   ✋ ConstraintError: test.slice is not loaded from its unit on this box — no slot can be asked"
  echo "      fix: rhx grove.provision --what 1.6.8.testbound --mode apply"
  exit 2
fi
REAL_SYSTEMCTL="$(command -v systemctl)"

# shellcheck source=/dev/null
source "$BUNDLE/_.sh"
TMP_ROOT="$(mktemp -d)"
mkdir -p "$TMP_ROOT/bind" "$TMP_ROOT/repo/node_modules/jest/bin" "$TMP_ROOT/reports" "$TMP_ROOT/refuse" "$TMP_ROOT/implicit"
cp "$BUNDLE/testbound.preload.cjs" "$TMP_ROOT/bind/testbound.preload.cjs"
grove_provision_1_6_8_testbound_blocks | awk '{ printf "test-proof-fault%d %s\n", NR - 1, $1 }' > "$TMP_ROOT/bind/testbound.slots"

# the fixture jest: reports that it ran; may grow a child past its scope's ram cap
cat > "$TMP_ROOT/repo/node_modules/jest/bin/jest.js" <<'JS'
const fs = require('fs');
const path = require('path');
const cp = require('child_process');
const report = { ran: true, slot: process.env.GROVE_TESTBOUND_SLOT || '' };
if (process.env.FIXTURE_KEEP_UNTIL) {
  // keep this run's slot until the play releases it, at most 60s
  const end = Date.now() + 60000;
  while (!fs.existsSync(process.env.FIXTURE_KEEP_UNTIL) && Date.now() < end) cp.execFileSync('sleep', ['0.2']);
}
if (process.env.FIXTURE_OOM === '1') {
  // cap THIS run's own scope, for its life alone, then grow a child past the cap
  cp.execFileSync('systemctl', ['--user', 'set-property', '--runtime', `${report.slot}.scope`, 'MemoryMax=96M', 'MemorySwapMax=0'], { timeout: 10000 });
  const hog = cp.spawnSync(process.execPath, ['-e', 'const b = []; for (;;) b.push(Buffer.alloc(16 * 1024 * 1024, 1));'], { env: { PATH: process.env.PATH }, timeout: 60000 });
  report.hogSignal = hog.signal;
}
fs.writeFileSync(path.join(process.env.FIXTURE_REPORTS, `${process.env.FIXTURE_TAG}.json`), JSON.stringify(report));
process.stdout.write('Tests:       1 passed, 1 total\n');
JS
chmod 755 "$TMP_ROOT/repo/node_modules/jest/bin/jest.js"

# a manager that refuses every scope, as a denied bus call reads
printf '#!/bin/sh\necho "Call failed: Access denied" >&2\nexit 1\n' > "$TMP_ROOT/refuse/busctl"
chmod 755 "$TMP_ROOT/refuse/busctl"
# a manager whose test.slice is implicit: it answers MemoryMax=infinity, and all else as itself
printf '#!/bin/sh\ncase "$*" in *"show test.slice -p MemoryMax"*) echo infinity; exit 0 ;; esac\nexec "%s" "$@"\n' "$REAL_SYSTEMCTL" > "$TMP_ROOT/implicit/systemctl"
chmod 755 "$TMP_ROOT/implicit/systemctl"

# the real node, past the testbound shim: the shim would add the INSTALLED preload
SHIM_DIR="$(grove_provision_1_6_8_testbound_share_dir)/bin"
REAL_NODE=""
IFS=: read -r -a path_dirs <<< "$PATH"
for d in "${path_dirs[@]}"; do
  [[ "$d" == "$SHIM_DIR" ]] && continue
  [[ -x "$d/node" && ! -d "$d/node" ]] && { REAL_NODE="$d/node"; break; }
done
if [[ -z "$REAL_NODE" ]]; then
  echo "   💥 MalfunctionError: no node on PATH past the testbound shim"
  exit 1
fi

# .what = run the fixture jest under the checkout preload copy; named args:
#         tag=<report name>; the args after it go to env
run_jest() {
  local tag="${1#tag=}"; shift
  (cd "$TMP_ROOT/repo" && env -u GROVE_TESTBOUND_SLOT "$@" \
    NODE_OPTIONS="--require \"$TMP_ROOT/bind/testbound.preload.cjs\"" \
    FIXTURE_REPORTS="$TMP_ROOT/reports" FIXTURE_TAG="$tag" \
    timeout -k 2 120 "$REAL_NODE" node_modules/jest/bin/jest.js < /dev/null \
    > "$TMP_ROOT/$tag.out" 2> "$TMP_ROOT/$tag.err")
}
# .what = the first lines a run said on stderr, on one line; named args: tag=
said_by() { head -n 4 "$TMP_ROOT/${1#tag=}.err" | tr '\n' ' '; }

# 1. the manager refuses the scope
run_jest tag=refused PATH="$TMP_ROOT/refuse:$PATH"
rc=$?
if [[ "$rc" -eq 1 && ! -f "$TMP_ROOT/reports/refused.json" ]] \
  && grep -q 'MalfunctionError: the user manager refused to start test-proof-fault0.scope' "$TMP_ROOT/refused.err" \
  && grep -q 'it said: Call failed: Access denied' "$TMP_ROOT/refused.err"; then
  claim_pass "a refused scope says 💥 with the manager's own words, exits 1, and jest never ran"
else
  claim_fail "a refused scope did not stop jest with its 💥" "rc $rc · jest ran: $([[ -f "$TMP_ROOT/reports/refused.json" ]] && echo yes || echo no)" "stderr: $(said_by tag=refused)"
fi

# 2. test.slice is implicit
run_jest tag=implicit PATH="$TMP_ROOT/implicit:$PATH"
rc=$?
if [[ "$rc" -eq 1 && ! -f "$TMP_ROOT/reports/implicit.json" ]] \
  && grep -q 'MalfunctionError: test.slice carries no memory cap (MemoryMax = infinity)' "$TMP_ROOT/implicit.err"; then
  claim_pass "an implicit test.slice says 💥 with its MemoryMax, exits 1, and jest never ran"
else
  claim_fail "an implicit test.slice did not stop jest with its 💥" "rc $rc · jest ran: $([[ -f "$TMP_ROOT/reports/implicit.json" ]] && echo yes || echo no)" "stderr: $(said_by tag=implicit)"
fi

# 3. a worker killed for ram
run_jest tag=oom FIXTURE_OOM=1
rc=$?
if [[ -f "$TMP_ROOT/reports/oom.json" ]] \
  && grep -q 'ConstraintError: a jest worker in test-proof-fault[0-9]* was killed for ram, not for a test fault' "$TMP_ROOT/oom.err" \
  && grep -q 'the kernel reaped [0-9]* worker' "$TMP_ROOT/oom.err" \
  && grep -q 'no other jest run is live now; a run that ended first may have shared the load' "$TMP_ROOT/oom.err"; then
  claim_pass "a worker killed for ram says ✋ at jest's exit, with the kernel's count, and that no other run is live now (rc $rc)"
else
  claim_fail "a worker killed for ram went unsaid, or misread its company" "rc $rc · report: $(cat "$TMP_ROOT/reports/oom.json" 2>/dev/null)" "stderr: $(said_by tag=oom)"
fi

# 3b. a worker killed for ram while another run shares the cap: the line names the other run
run_jest tag=keeper FIXTURE_KEEP_UNTIL="$TMP_ROOT/release" &
keeper_pid=$!
for _ in $(seq 1 75); do
  grep -q 'testbound: test-proof-fault' "$TMP_ROOT/keeper.err" 2>/dev/null && break
  sleep 0.2
done
run_jest tag=oomshared FIXTURE_OOM=1
rc=$?
touch "$TMP_ROOT/release"
wait "$keeper_pid"
if grep -q 'killed for ram, not for a test fault' "$TMP_ROOT/oomshared.err" \
  && grep -q '1 other jest run shares this cap, so its load counts too' "$TMP_ROOT/oomshared.err" \
  && grep -q 're-run once the other run ends' "$TMP_ROOT/oomshared.err"; then
  claim_pass "a worker killed for ram beside another run names that run as load on the cap (rc $rc)"
else
  claim_fail "a ram kill beside another run did not name it" "rc $rc · keeper said: $(said_by tag=keeper)" "stderr: $(said_by tag=oomshared)"
fi

# 4. the lines a crew reads, snapped: a reword is a reviewed diff, never a silent drift
# shellcheck source=/dev/null
source "$(dirname "${BASH_SOURCE[0]}")/play.testbound.operations.sh"
PRELOAD_LINES="$(
  for case_line in 'refused|the manager refuses the scope' 'implicit|test.slice is implicit' 'oom|a worker killed for ram' 'oomshared|a worker killed for ram beside another run'; do
    echo ""   # one blank line before each ━━ title: the space every testbound snap shares
    echo "━━ ${case_line#*|}"
    testbound_preload_lines_masked tmp="$TMP_ROOT" < "$TMP_ROOT/${case_line%%|*}.err"
  done
)"
# shellcheck source=/dev/null
source "$(dirname "${BASH_SOURCE[0]}")/play.snap.operations.sh"
play_snap_verify dir="$(dirname "${BASH_SOURCE[0]}")/prove.testbound-faults-say-their-cause.snap" \
  name=preload-lines actual="$PRELOAD_LINES" || FAILED=$((FAILED + 1))

[[ "$FAILED" -eq 0 ]] && { echo "🌲 every claim passed"; exit 0; }
echo "💥 MalfunctionError: $FAILED claim(s) failed — each is named above"
exit 1
