#!/usr/bin/env bash
######################################################################
# prove.testbound-strays-free-their-slot — a detached leftover of a test run
# can never keep its slot: the next run takes the slot under a fresh scope name
#
# .what = runs THIS checkout's preload from a temp dir, with a private slot table
#         (`test-proof-slot0`, `test-proof-slot1`, on the box's real blocks):
#           1. run L takes a slot, leaves a detached child (`sleep`), and exits
#              → its scope stays, with only the stray inside
#           2. runs A and B start together → each takes a slot, on disjoint
#              cores, and neither waits; one takes the stray's slot under -g1
#           3. the stray is still alive, in its old scope, inside test.slice
#
# .why  = a scope lives while any process lives in it. measured 2026-11-30 on
#         hetzner: a test's SSM tunnel detached, outlived its jest, and kept a
#         slot for 44m+, so crew runs queued and failed. this is that shape
#
# ⚠️ .needs = test.slice loaded from its unit (the bundle's slice; the bind
#         need not be live, since this play brings its own preload)
#
# guarantee:
#   - it touches no crew's slot: its scopes carry the `test-proof-` prefix
#   - it ends only the stray it started, then waits for its scopes to collect
#   - it writes no box config: one temp dir, removed by a trap
#
# usage:
#   rhx play.run --play prove.testbound-strays-free-their-slot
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
STRAY_PID=""
SEALED_PID=""

cleanup() {
  [[ -n "$STRAY_PID" ]] && kill "$STRAY_PID" 2>/dev/null
  [[ -n "$SEALED_PID" ]] && kill "$SEALED_PID" 2>/dev/null
  [[ -n "$TMP_ROOT" && -d "$TMP_ROOT" ]] && rm -rf "$TMP_ROOT"
}
trap cleanup EXIT

claim_pass() { echo "   • $1 ✔"; }
claim_fail() { echo "   💥 MalfunctionError: $1"; shift; local why; for why in "$@"; do echo "      ⇒ $why"; done; FAILED=$((FAILED + 1)); }

echo "🌲 prove.testbound-strays-free-their-slot"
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

# shellcheck source=/dev/null
source "$BUNDLE/_.sh"
TMP_ROOT="$(mktemp -d)"
mkdir -p "$TMP_ROOT/bind" "$TMP_ROOT/repo/node_modules/jest/bin" "$TMP_ROOT/reports"
cp "$BUNDLE/testbound.preload.cjs" "$TMP_ROOT/bind/testbound.preload.cjs"
grove_provision_1_6_8_testbound_blocks | awk '{ printf "test-proof-slot%d %s\n", NR - 1, $1 }' > "$TMP_ROOT/bind/testbound.slots"
mapfile -t SLOT_LINES < "$TMP_ROOT/bind/testbound.slots"
echo "   ├─ slots: ${SLOT_LINES[*]}"

# the fixture jest: reports its scope and cores; may leave a detached child; may stay
cat > "$TMP_ROOT/repo/node_modules/jest/bin/jest.js" <<'JS'
const fs = require('fs');
const path = require('path');
const cp = require('child_process');
const report = {
  cgroup: fs.readFileSync('/proc/self/cgroup', 'utf8').trim(),
  cpus: /Cpus_allowed_list:\s*(\S+)/.exec(fs.readFileSync('/proc/self/status', 'utf8'))[1],
};
if (process.env.FIXTURE_LEAVE === '1') {
  const stray = cp.spawn('sleep', ['600'], { detached: true, stdio: 'ignore' });
  stray.unref();
  report.strayPid = stray.pid;
}
// a sealed stray: it marks itself non-dumpable (prctl PR_SET_DUMPABLE 0, x86_64
//   syscall 157), as `op daemon` does, so its /proc cwd link is unreadable to its own uid
if (process.env.FIXTURE_LEAVE === 'sealed') {
  const stray = cp.spawn('perl', ['-e', 'syscall(157, 4, 0, 0, 0, 0) == 0 or die "prctl: $!"; sleep 600'], { detached: true, stdio: 'ignore' });
  stray.unref();
  report.strayPid = stray.pid;
}
const stayMs = Number(process.env.FIXTURE_STAY_MS || 0);
if (stayMs) Atomics.wait(new Int32Array(new SharedArrayBuffer(4)), 0, 0, stayMs);
fs.writeFileSync(path.join(process.env.FIXTURE_REPORTS, `${process.env.FIXTURE_TAG}.json`), JSON.stringify(report));
JS
chmod 755 "$TMP_ROOT/repo/node_modules/jest/bin/jest.js"

# the real node, past the testbound shim: the shim would add the INSTALLED
#   preload, which would take a real slot and leave the checkout's untested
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

# .what = run the fixture jest under the checkout preload, outside any live bind;
#         named args: tag=<report name>; the args after it go to env
run_jest() {
  local tag=""
  while [[ $# -gt 0 ]]; do
    case "$1" in
      tag=*) tag="${1#tag=}" ;;
      *) break ;;
    esac
    shift
  done
  (cd "$TMP_ROOT/repo" && env -u GROVE_TESTBOUND_SLOT "$@" \
    NODE_OPTIONS="--require \"$TMP_ROOT/bind/testbound.preload.cjs\"" \
    FIXTURE_REPORTS="$TMP_ROOT/reports" FIXTURE_TAG="$tag" \
    timeout -k 2 120 "$REAL_NODE" node_modules/jest/bin/jest.js < /dev/null)
}
# .what = read one key of a report; named args: tag=<report name> key=<report key>
field() {
  local tag="" key="" arg
  for arg in "$@"; do
    case "$arg" in
      tag=*) tag="${arg#tag=}" ;;
      key=*) key="${arg#key=}" ;;
    esac
  done
  env -u NODE_OPTIONS "$REAL_NODE" -e "const r = require('$TMP_ROOT/reports/$tag.json'); process.stdout.write(String(r.$key ?? ''));" 2>/dev/null
}
# .what = the test-proof scope a report ran in; named args: tag=<report name>
scope_of() {
  local tag="${1#tag=}"
  field tag="$tag" key=cgroup | grep -o 'test-proof-slot[0-9]*\(-[go][0-9-]*\)\?\.scope' | head -n 1
}

# 1. run L leaves a stray behind
run_jest tag=leave FIXTURE_LEAVE=1 2>"$TMP_ROOT/leave.err"
STRAY_PID="$(field tag=leave key=strayPid)"
leave_scope="$(scope_of tag=leave)"
sleep 1
stray_cg="$(cat "/proc/$STRAY_PID/cgroup" 2>/dev/null)"
if [[ -n "$leave_scope" && -n "$STRAY_PID" && "$stray_cg" == *"/test.slice/$leave_scope"* ]]; then
  claim_pass "a run took $leave_scope, exited, and left a stray (pid $STRAY_PID) in that scope"
else
  claim_fail "the leftover setup did not land" "scope: ${leave_scope:-none} · stray: ${STRAY_PID:-none} · its cgroup: ${stray_cg##*::}" "stderr: $(head -n 2 "$TMP_ROOT/leave.err" | tr '\n' ' ')"
fi

# 2. two runs together: each takes a slot, disjoint, and neither waits
start="$(date +%s)"
run_jest tag=twoA FIXTURE_STAY_MS=8000 2>"$TMP_ROOT/twoA.err" &
pid_a=$!
sleep 1
run_jest tag=twoB FIXTURE_STAY_MS=8000 2>"$TMP_ROOT/twoB.err" &
pid_b=$!
wait "$pid_a" "$pid_b"
secs=$(( $(date +%s) - start ))
scope_a="$(scope_of tag=twoA)"; scope_b="$(scope_of tag=twoB)"
cpus_a="$(field tag=twoA key=cpus)"; cpus_b="$(field tag=twoB key=cpus)"
# a run that found no free slot would say so, and share a slot's cores
waits="$(cat "$TMP_ROOT/twoA.err" "$TMP_ROOT/twoB.err" | grep -c 'every slot has a run')"
if [[ -n "$scope_a" && -n "$scope_b" && "$cpus_a" != "$cpus_b" && "$waits" -eq 0 && "$secs" -lt 15 ]]; then
  claim_pass "two runs beside the stray took $scope_a ($cpus_a) and $scope_b ($cpus_b), and neither waited (${secs}s)"
else
  claim_fail "two runs beside the stray did not both take a slot at once" \
    "A: ${scope_a:-none} ${cpus_a:-} · B: ${scope_b:-none} ${cpus_b:-} · waits: $waits · ${secs}s" \
    "stderr: $(cat "$TMP_ROOT/twoA.err" "$TMP_ROOT/twoB.err" | head -n 3 | tr '\n' ' ')"
fi
if [[ "$scope_a" == *-g1.scope || "$scope_b" == *-g1.scope ]]; then
  claim_pass "the stray's slot was retaken under its next name (-g1)"
else
  claim_fail "no run took the stray's slot under -g1" "A: ${scope_a:-none} · B: ${scope_b:-none}"
fi

# 3. the stray stays alive, in its old scope, still capped by test.slice
stray_cg="$(cat "/proc/$STRAY_PID/cgroup" 2>/dev/null)"
if [[ "$stray_cg" == *"/test.slice/$leave_scope"* ]]; then
  claim_pass "the stray lives on in $leave_scope, inside test.slice — kept, still capped"
else
  claim_fail "the stray moved or died" "its cgroup: ${stray_cg##*::}"
fi

# end the stray this play made; its scope then empties and collects
kill "$STRAY_PID" 2>/dev/null; STRAY_PID=""
sleep 2
left="$(timeout -k 2 10 systemctl --user list-units --all --plain --no-legend 'test-proof-*' < /dev/null 2>/dev/null | wc -l)"
if [[ "$left" -eq 0 ]]; then
  claim_pass "every test-proof scope collected once its last process ended"
else
  claim_fail "$left test-proof scope(s) remain after the stray ended" "$(timeout -k 2 10 systemctl --user list-units --all --plain --no-legend 'test-proof-*' < /dev/null 2>/dev/null | head -n 3 | tr '\n' ' ')"
fi

# 4. a sealed stray (its cwd link unreadable, as `op daemon`'s is) is still a stray:
#    measured 2026-12-01, an `op daemon` left in test-slot0 made the preload throw
#    EACCES at its cwd read, and every skill suite on the box printed no tally
run_jest tag=sealed FIXTURE_LEAVE=sealed 2>"$TMP_ROOT/sealed.err"
SEALED_PID="$(field tag=sealed key=strayPid)"
sealed_scope="$(scope_of tag=sealed)"
sleep 1
sealed_unreadable=0
if [[ -n "$SEALED_PID" && -d "/proc/$SEALED_PID" ]] && ! readlink "/proc/$SEALED_PID/cwd" >/dev/null 2>&1; then
  sealed_unreadable=1
fi
if [[ -n "$sealed_scope" && "$sealed_unreadable" -eq 1 ]]; then
  claim_pass "a run took $sealed_scope and left a sealed stray (pid $SEALED_PID) whose cwd link this uid cannot read"
else
  claim_fail "the sealed stray setup did not land" "scope: ${sealed_scope:-none} · stray: ${SEALED_PID:-none} · cwd unreadable: $sealed_unreadable" "stderr: $(head -n 2 "$TMP_ROOT/sealed.err" | tr '\n' ' ')"
fi
run_jest tag=beside 2>"$TMP_ROOT/beside.err"; beside_rc=$?
beside_scope="$(scope_of tag=beside)"
if [[ "$beside_rc" -eq 0 && -n "$beside_scope" ]] && ! grep -q 'EACCES' "$TMP_ROOT/beside.err"; then
  claim_pass "a run beside the sealed stray took $beside_scope and ran (rc 0)"
else
  claim_fail "a run beside the sealed stray did not run" "rc $beside_rc · scope: ${beside_scope:-none}" "stderr: $(grep -m 2 -E 'EACCES|Error' "$TMP_ROOT/beside.err" | tr '\n' ' ')"
fi
kill "$SEALED_PID" 2>/dev/null; SEALED_PID=""
sleep 2

[[ "$FAILED" -eq 0 ]] && { echo "🌲 every claim passed"; exit 0; }
echo "💥 MalfunctionError: $FAILED claim(s) failed — each is named above"
exit 1
