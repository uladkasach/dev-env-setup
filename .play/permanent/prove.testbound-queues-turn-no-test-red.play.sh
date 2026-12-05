#!/usr/bin/env bash
######################################################################
# prove.testbound-queues-turn-no-test-red — a jest run never waits on, and never
# fails for, a busy slot: past every slot, it starts at once and passes
#
# .what = runs THIS checkout's preload from a temp dir, with private slot tables
#         (`test-proof-slot*` on the box's real blocks, and `test-proof-solo`):
#           1. runs A and B stay a while → each takes a slot
#           2. runs C and D start beside them → neither waits, both exit 0,
#              each in an overflow scope (-o<pid>) inside test.slice, pinned to a
#              slot's cores, and C and D land on different slots
#           3. a one-slot table whose 20 scope names are all left to strays →
#              the next run still starts at once and exits 0, in an overflow scope
#           5. a run with no XDG_RUNTIME_DIR (a shell with no login session) →
#              it starts, and keeps its bound: the bus sits at its fixed path
#           6. a run whose user manager never answers → it starts (rc 0), pinned
#              to a slot's cores, outside test.slice, with a line that says why
#           6c. a red run under a mute manager → at exit, a line that a ram kill
#              can read as a test fault, since no scope counts one
#           6b. a manager whose bus hangs → the same, within seconds: the poll
#              shares one 5s deadline across its tries
#           7. a node with no os.availableParallelism (< 18.14) → jest's read is
#              the size of its pin, not every box cpu
#           4. every test-proof scope collects once its processes end
#           8. the overflow line names each run already on the shared slot
#           10. a timeout-bound suite passes alone and goes red on a shared slot
#              beside a cpu-bound run: the cost of no wait, on record, and the
#              overflow line says a timeout there may be load
#           9. the preload's lines for a free slot, an overflow, and a mute
#              manager match their snapshot, each per-run value masked
#
# .why  = before the bound, a crew test run always started. the bound must keep
#         that: a wait can outlast the caller's own timeout (a claude Bash call
#         stops at 2m by default), and a refusal is a red test that no code broke.
#         the usage record read 5 jest runs at once at the peak, over 2 slots
#
# ⚠️ .needs = test.slice loaded from its unit (the bind need not be live, since
#         this play brings its own preload)
#
# guarantee:
#   - it touches no crew's slot: its scopes carry the `test-proof-` prefix
#   - it ends only the processes it started, then waits for its scopes to collect
#   - it writes no box config: one temp dir, removed by a trap
#
# usage:
#   rhx play.run --play prove.testbound-queues-turn-no-test-red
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
STRAY_PIDS=()
BG_PIDS=()

cleanup() {
  local pid
  for pid in "${BG_PIDS[@]}" "${STRAY_PIDS[@]}"; do kill "$pid" 2>/dev/null; done
  [[ -n "$TMP_ROOT" && -d "$TMP_ROOT" ]] && rm -rf "$TMP_ROOT"
}
trap cleanup EXIT

claim_pass() { echo "   • $1 ✔"; }
claim_fail() { echo "   💥 MalfunctionError: $1"; shift; local why; for why in "$@"; do echo "      ⇒ $why"; done; FAILED=$((FAILED + 1)); }

echo "🌲 prove.testbound-queues-turn-no-test-red"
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
mkdir -p "$TMP_ROOT/bind" "$TMP_ROOT/solo" "$TMP_ROOT/repo/node_modules/jest/bin" "$TMP_ROOT/reports"
cp "$BUNDLE/testbound.preload.cjs" "$TMP_ROOT/bind/testbound.preload.cjs"
cp "$BUNDLE/testbound.preload.cjs" "$TMP_ROOT/solo/testbound.preload.cjs"
grove_provision_1_6_8_testbound_blocks | awk '{ printf "test-proof-slot%d %s\n", NR - 1, $1 }' > "$TMP_ROOT/bind/testbound.slots"
grove_provision_1_6_8_testbound_blocks | awk 'NR == 1 { printf "test-proof-solo %s\n", $1 }' > "$TMP_ROOT/solo/testbound.slots"
mapfile -t SLOT_LINES < "$TMP_ROOT/bind/testbound.slots"
echo "   ├─ slots: ${SLOT_LINES[*]}"

# the fixture jest: reports its scope and cores; may leave a detached child; may stay
cat > "$TMP_ROOT/repo/node_modules/jest/bin/jest.js" <<'JS'
const fs = require('fs');
const path = require('path');
const cp = require('child_process');
const os = require('os');
const report = {
  pid: process.pid,
  cgroup: fs.readFileSync('/proc/self/cgroup', 'utf8').trim(),
  cpus: /Cpus_allowed_list:\s*(\S+)/.exec(fs.readFileSync('/proc/self/status', 'utf8'))[1],
  // jest's own read: availableParallelism where node has it, else every box cpu
  parallelism: typeof os.availableParallelism === 'function' ? os.availableParallelism() : os.cpus().length,
};
if (process.env.FIXTURE_LEAVE === '1') {
  const stray = cp.spawn('sleep', ['600'], { detached: true, stdio: 'ignore' });
  stray.unref();
  report.strayPid = stray.pid;
}
const stayMs = Number(process.env.FIXTURE_STAY_MS || 0);
if (stayMs) Atomics.wait(new Int32Array(new SharedArrayBuffer(4)), 0, 0, stayMs);
// where the run sits at its end: a manager that moved it in late shows here
report.cgroupEnd = fs.readFileSync('/proc/self/cgroup', 'utf8').trim();
// a cpu-bound suite: 3 workers' worth of work, timed; past a deadline it goes red,
//   as a jest test past its own timeout would
const burn = Number(process.env.FIXTURE_BURN || 0);
const deadlineMs = Number(process.env.FIXTURE_DEADLINE_MS || 0);
if (burn) {
  const t0 = Date.now();
  const code = `let x = 0; for (let i = 0; i < ${burn}; i++) x += Math.sqrt(i);`;
  cp.spawnSync('sh', ['-c', 'for i in 1 2 3; do "$0" -e "$1" & done; wait', process.execPath, code], {
    env: { PATH: process.env.PATH },
    stdio: 'ignore',
  });
  report.burnMs = Date.now() - t0;
}
fs.writeFileSync(path.join(process.env.FIXTURE_REPORTS, `${process.env.FIXTURE_TAG}.json`), JSON.stringify(report));
if (process.env.FIXTURE_FAIL === '1') {
  process.stdout.write('Tests:       1 failed, 1 total\n');
  process.exit(1);
}
if (deadlineMs && report.burnMs > deadlineMs) {
  process.stdout.write(`thrown: Exceeded timeout of ${deadlineMs} ms for a test\nTests:       1 failed, 1 total\n`);
  process.exit(1);
}
process.stdout.write('Tests:       1 passed, 1 total\n');
JS
chmod 755 "$TMP_ROOT/repo/node_modules/jest/bin/jest.js"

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

# .what = run the fixture jest under a checkout preload copy, outside any live bind;
#         named args: bind=<preload dir> tag=<report name> [pre=<a file required first>]
#         [argpre=<a file node's own argv requires, `-r <file>`>] [cpus=<a taskset -c list>];
#         the args after them go to env
run_jest() {
  local bind="" tag="" pre="" argpre=() pin=()
  while [[ $# -gt 0 ]]; do
    case "$1" in
      bind=*) bind="${1#bind=}" ;;
      tag=*) tag="${1#tag=}" ;;
      pre=*) pre="--require \"${1#pre=}\" " ;;
      argpre=*) argpre=(-r "${1#argpre=}") ;;
      cpus=*) pin=(taskset -c "${1#cpus=}") ;;
      *) break ;;
    esac
    shift
  done
  (cd "$TMP_ROOT/repo" && env -u GROVE_TESTBOUND_SLOT "$@" \
    NODE_OPTIONS="$pre--require \"$TMP_ROOT/$bind/testbound.preload.cjs\"" \
    FIXTURE_REPORTS="$TMP_ROOT/reports" FIXTURE_TAG="$tag" \
    "${pin[@]}" timeout -k 2 120 "$REAL_NODE" "${argpre[@]}" node_modules/jest/bin/jest.js < /dev/null)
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
# .what = the core count of a cpu list such as 0-3,8-11
cpu_list_count() {
  awk -v l="$1" 'BEGIN { n = split(l, p, ","); c = 0; for (i = 1; i <= n; i++) { m = split(p[i], r, "-"); c += (m == 2 ? r[2] - r[1] + 1 : 1) } print c }'
}
# .what = the test-proof scope a report ran in; named args: tag=<report name>
scope_of() {
  local tag="${1#tag=}"
  field tag="$tag" key=cgroup | grep -o 'test-proof-[a-z]*[0-9]*\(-[go][0-9-]*\)\?\.scope' | head -n 1
}

# 1 + 2. two runs stay; two more start beside them
run_jest bind=bind tag=stayA FIXTURE_STAY_MS=12000 >"$TMP_ROOT/stayA.out" 2>"$TMP_ROOT/stayA.err" &
BG_PIDS+=("$!")
sleep 1
run_jest bind=bind tag=stayB FIXTURE_STAY_MS=12000 >"$TMP_ROOT/stayB.out" 2>"$TMP_ROOT/stayB.err" &
BG_PIDS+=("$!")
sleep 2
run_jest bind=bind tag=runC FIXTURE_STAY_MS=4000 >"$TMP_ROOT/runC.out" 2>"$TMP_ROOT/runC.err" &
pid_c=$!
BG_PIDS+=("$pid_c")
sleep 1
d_start="$(date +%s)"
run_jest bind=bind tag=runD >"$TMP_ROOT/runD.out" 2>"$TMP_ROOT/runD.err"
rc_d=$?
d_secs=$(( $(date +%s) - d_start ))
wait "$pid_c"; rc_c=$?
for pid in "${BG_PIDS[@]}"; do wait "$pid" 2>/dev/null; done
BG_PIDS=()

scope_a="$(scope_of tag=stayA)"; scope_b="$(scope_of tag=stayB)"
if [[ "$scope_a" =~ ^test-proof-slot[0-9]+\.scope$ && "$scope_b" =~ ^test-proof-slot[0-9]+\.scope$ && "$scope_a" != "$scope_b" ]]; then
  claim_pass "two runs took both slots: $scope_a and $scope_b"
else
  claim_fail "two runs did not take both slots" "A: ${scope_a:-none} · B: ${scope_b:-none}"
fi

scope_c="$(scope_of tag=runC)"; scope_d="$(scope_of tag=runD)"
cg_c="$(field tag=runC key=cgroup)"; cg_d="$(field tag=runD key=cgroup)"
passed="$(cat "$TMP_ROOT/runC.out" "$TMP_ROOT/runD.out" | grep -c '1 passed')"
if [[ "$rc_c" -eq 0 && "$rc_d" -eq 0 && "$passed" -eq 2 && "$d_secs" -lt 5 ]]; then
  claim_pass "a third and a fourth run beside two busy slots started at once and passed (rc $rc_c · $rc_d, fourth in ${d_secs}s)"
else
  claim_fail "a run beside two busy slots waited or failed" \
    "third rc $rc_c · fourth rc $rc_d in ${d_secs}s · passed $passed of 2" \
    "stderr: $(cat "$TMP_ROOT/runC.err" "$TMP_ROOT/runD.err" | head -n 3 | tr '\n' ' ')"
fi
if [[ "$scope_c" == *-o* && "$scope_d" == *-o* && "$cg_c" == *"/test.slice/"* && "$cg_d" == *"/test.slice/"* ]]; then
  claim_pass "each ran in an overflow scope inside test.slice: $scope_c and $scope_d"
else
  claim_fail "an overflow run left test.slice or took no overflow scope" "third: ${cg_c##*::} · fourth: ${cg_d##*::}"
fi
cpus_c="$(field tag=runC key=cpus)"; cpus_d="$(field tag=runD key=cpus)"
slot_cpus=" $(awk '{ printf "%s ", $2 }' "$TMP_ROOT/bind/testbound.slots")"
if [[ "$slot_cpus" == *" $cpus_c "* && "$slot_cpus" == *" $cpus_d "* && "$cpus_c" != "$cpus_d" ]]; then
  claim_pass "each was pinned to a slot's cores, and they spread: $cpus_c and $cpus_d"
else
  claim_fail "an overflow run was not pinned to a slot's cores, or both piled on one" "third: ${cpus_c:-none} · fourth: ${cpus_d:-none} · slots:$slot_cpus"
fi

# 3. a slot whose every scope name is left to strays still runs the next jest
for i in $(seq 1 20); do
  run_jest bind=solo tag="leave$i" FIXTURE_LEAVE=1 >/dev/null 2>"$TMP_ROOT/leave$i.err"
  stray="$(field tag="leave$i" key=strayPid)"
  [[ -n "$stray" ]] && STRAY_PIDS+=("$stray")
done
leave_last="$(scope_of tag=leave20)"
e_start="$(date +%s)"
run_jest bind=solo tag=runE >"$TMP_ROOT/runE.out" 2>"$TMP_ROOT/runE.err"
rc_e=$?
e_secs=$(( $(date +%s) - e_start ))
scope_e="$(scope_of tag=runE)"
if [[ "$leave_last" == "test-proof-solo-g19.scope" && "$rc_e" -eq 0 && "$scope_e" == test-proof-solo-o* && "$e_secs" -lt 10 ]]; then
  claim_pass "with all 20 names of a slot left to strays, the next run started in ${e_secs}s and passed, in $scope_e"
else
  claim_fail "a slot full of strays stopped or delayed the next run" \
    "20th leftover: ${leave_last:-none} · next rc $rc_e in ${e_secs}s · its scope ${scope_e:-none}" \
    "stderr: $(head -n 3 "$TMP_ROOT/runE.err" | tr '\n' ' ')"
fi

# 5. a shell with no login session carries no XDG_RUNTIME_DIR and no bus address;
#    the bus still answers at its fixed path, so the run keeps its bound
run_jest bind=bind tag=runF -u XDG_RUNTIME_DIR -u DBUS_SESSION_BUS_ADDRESS >"$TMP_ROOT/runF.out" 2>"$TMP_ROOT/runF.err"
rc_f=$?
scope_f="$(scope_of tag=runF)"
if [[ "$rc_f" -eq 0 && "$scope_f" =~ ^test-proof-slot[0-9]+(-o[0-9-]+)?\.scope$ ]]; then
  claim_pass "a run with no XDG_RUNTIME_DIR (a session-less shell) started and kept its bound, in $scope_f"
else
  claim_fail "a run with no XDG_RUNTIME_DIR failed or ran unbound" \
    "rc $rc_f · its scope ${scope_f:-none}" \
    "stderr: $(head -n 3 "$TMP_ROOT/runF.err" | tr '\n' ' ')"
fi

# 6. a user manager that never answers still starts the run: pinned, outside test.slice, said
mkdir -p "$TMP_ROOT/mute"
printf '#!/bin/sh\nexit 1\n' > "$TMP_ROOT/mute/systemctl"
chmod 755 "$TMP_ROOT/mute/systemctl"
run_jest bind=bind tag=runG PATH="$TMP_ROOT/mute:$PATH" >"$TMP_ROOT/runG.out" 2>"$TMP_ROOT/runG.err"
rc_g=$?
cg_g="$(field tag=runG key=cgroup)"; cpus_g="$(field tag=runG key=cpus)"
if [[ "$rc_g" -eq 0 && "$cg_g" != *"/test.slice/"* && "$slot_cpus" == *" $cpus_g "* ]] \
  && grep -q 'no user manager answers' "$TMP_ROOT/runG.err"; then
  claim_pass "a run whose manager never answers started (rc 0), pinned to $cpus_g, and said why it is outside test.slice"
else
  claim_fail "a run whose manager never answers was turned away, or ran unpinned, or silent" \
    "rc $rc_g · cores ${cpus_g:-none} · cgroup ${cg_g##*::}" \
    "stderr: $(head -n 3 "$TMP_ROOT/runG.err" | tr '\n' ' ')"
fi

# 6c. a red run under a mute manager: no scope, so no oom count; at exit it says a ram
#     kill can read as a test fault, and where to look. a green run says naught more
run_jest bind=bind tag=runGred FIXTURE_FAIL=1 PATH="$TMP_ROOT/mute:$PATH" >"$TMP_ROOT/runGred.out" 2>"$TMP_ROOT/runGred.err"
rc_gred=$?
if [[ "$rc_gred" -eq 1 ]] \
  && grep -q 'this run exited 1 with no ram cap, so a worker the kernel killed for ram reads as a test fault' "$TMP_ROOT/runGred.err" \
  && ! grep -q 'exited .* with no ram cap' "$TMP_ROOT/runG.err"; then
  claim_pass "a red run under a mute manager says at exit that a ram kill can read as a test fault; a green one says naught"
else
  claim_fail "a red run under a mute manager left its uncapped ram unsaid, or a green one said it" \
    "rc $rc_gred" "stderr: $(tail -n 3 "$TMP_ROOT/runGred.err" | tr '\n' ' ')"
fi

# 6b. a user manager whose bus hangs: the poll shares one 5s deadline, so the run
#     starts pinned within seconds, never after a 5s timeout per try
mkdir -p "$TMP_ROOT/hung"
printf '#!/bin/sh\nexec sleep 30\n' > "$TMP_ROOT/hung/systemctl"
chmod 755 "$TMP_ROOT/hung/systemctl"
hung_start="$(date +%s)"
run_jest bind=bind tag=runHung PATH="$TMP_ROOT/hung:$PATH" >"$TMP_ROOT/runHung.out" 2>"$TMP_ROOT/runHung.err"
rc_hung=$?
hung_secs=$(( $(date +%s) - hung_start ))
if [[ "$rc_hung" -eq 0 && "$hung_secs" -lt 15 ]] && grep -q 'no user manager answers' "$TMP_ROOT/runHung.err"; then
  claim_pass "a run whose bus hangs started pinned in ${hung_secs}s (rc 0), and said why"
else
  claim_fail "a run whose bus hangs stalled or failed" \
    "rc $rc_hung · ${hung_secs}s, want < 15s" \
    "stderr: $(head -n 3 "$TMP_ROOT/runHung.err" | tr '\n' ' ')"
fi

# 6d. a manager that answers the first poll, then stalls on the scope call: a slow
#     manager is no refusal, so the run starts pinned, as on a mute one, and says why
mkdir -p "$TMP_ROOT/slowbus"
printf '#!/bin/sh\nexec sleep 30\n' > "$TMP_ROOT/slowbus/busctl"
chmod 755 "$TMP_ROOT/slowbus/busctl"
slow_start="$(date +%s)"
run_jest bind=bind tag=runSlow PATH="$TMP_ROOT/slowbus:$PATH" >"$TMP_ROOT/runSlow.out" 2>"$TMP_ROOT/runSlow.err"
rc_slow=$?
slow_secs=$(( $(date +%s) - slow_start ))
cg_slow="$(field tag=runSlow key=cgroup)"; cpus_slow="$(field tag=runSlow key=cpus)"
if [[ "$rc_slow" -eq 0 && "$cg_slow" != *"/test.slice/"* && "$slot_cpus" == *" $cpus_slow "* && "$slow_secs" -lt 20 ]] \
  && grep -q 'took more than 5s on the next call, so this run starts outside test.slice' "$TMP_ROOT/runSlow.err" \
  && ! grep -q 'MalfunctionError' "$TMP_ROOT/runSlow.err"; then
  claim_pass "a manager that stalls on the scope call started the run pinned to $cpus_slow in ${slow_secs}s (rc 0), and said why"
else
  claim_fail "a slow manager stopped the run, or it ran unpinned or silent" \
    "rc $rc_slow · ${slow_secs}s · cores ${cpus_slow:-none} · cgroup ${cg_slow##*::}" \
    "stderr: $(head -n 3 "$TMP_ROOT/runSlow.err" | tr '\n' ' ')"
fi

# 6f. a taskset that stalls past the bound once the scope is taken: the box is loaded,
#     not wrong, so the run keeps its scope in test.slice and says it is not pinned
mkdir -p "$TMP_ROOT/slowpin"
printf '#!/bin/sh\nexec sleep 30\n' > "$TMP_ROOT/slowpin/taskset"
chmod 755 "$TMP_ROOT/slowpin/taskset"
run_jest bind=bind tag=runSlowPin PATH="$TMP_ROOT/slowpin:$PATH" >"$TMP_ROOT/runSlowPin.out" 2>"$TMP_ROOT/runSlowPin.err"
rc_slowpin=$?
scope_slowpin="$(scope_of tag=runSlowPin)"
# the worker count must not rest on the pin: unpinned, jest still reads the slot's size
slot_size="$(cpu_list_count "${SLOT_LINES[0]##* }")"
par_slowpin="$(field tag=runSlowPin key=parallelism)"
if [[ "$rc_slowpin" -eq 0 && -n "$scope_slowpin" && "$par_slowpin" == "$slot_size" ]] \
  && grep -q 'taskset took more than 5s, so this run is not pinned to cores' "$TMP_ROOT/runSlowPin.err" \
  && grep -q ' (unpinned) · ' "$TMP_ROOT/runSlowPin.err" \
  && ! grep -q 'MalfunctionError' "$TMP_ROOT/runSlowPin.err"; then
  claim_pass "a taskset that stalls past the bound left the run in $scope_slowpin (rc 0), unpinned and said, and jest still reads $par_slowpin cores"
else
  claim_fail "a slow taskset stopped the run, left test.slice, went silent, or lifted the worker count" \
    "rc $rc_slowpin · its scope ${scope_slowpin:-none} · parallelism ${par_slowpin:-none} (want $slot_size)" \
    "stderr: $(head -n 3 "$TMP_ROOT/runSlowPin.err" | tr '\n' ' ')"
fi

# 6g. a mute manager AND a stalled taskset: the fallback can pin naught, yet the run's
#     worker count stays sized to a slot — never the whole box, the incident's 35
run_jest bind=bind tag=runMuteSlowPin PATH="$TMP_ROOT/hung:$TMP_ROOT/slowpin:$PATH" >"$TMP_ROOT/runMuteSlowPin.out" 2>"$TMP_ROOT/runMuteSlowPin.err"
rc_muteslowpin=$?
par_muteslowpin="$(field tag=runMuteSlowPin key=parallelism)"
if [[ "$rc_muteslowpin" -eq 0 && "$par_muteslowpin" == "$slot_size" ]] \
  && grep -q 'not pinned (taskset slow' "$TMP_ROOT/runMuteSlowPin.err"; then
  claim_pass "a mute manager with a stalled taskset started the run unpinned (rc 0), said so, and jest still reads $par_muteslowpin cores"
else
  claim_fail "a mute manager with a stalled taskset let jest read the whole box, or went silent" \
    "rc $rc_muteslowpin · parallelism ${par_muteslowpin:-none} (want $slot_size)" \
    "stderr: $(head -n 3 "$TMP_ROOT/runMuteSlowPin.err" | tr '\n' ' ')"
fi

# 6h. a read of the slice's cap that fails (not by timeout): the run keeps its scope and
#     says the cap is unread — never "carries no memory cap", a cause the read never saw
mkdir -p "$TMP_ROOT/capfail"
real_systemctl="$(command -v systemctl)"
printf '#!/bin/sh\ncase "$*" in *"show test.slice -p MemoryMax"*) echo "Failed to connect to bus: fixture" >&2; exit 1 ;; esac\nexec %s "$@"\n' "$real_systemctl" > "$TMP_ROOT/capfail/systemctl"
chmod 755 "$TMP_ROOT/capfail/systemctl"
run_jest bind=bind tag=runCapFail PATH="$TMP_ROOT/capfail:$PATH" >"$TMP_ROOT/runCapFail.out" 2>"$TMP_ROOT/runCapFail.err"
rc_capfail=$?
scope_capfail="$(scope_of tag=runCapFail)"
if [[ "$rc_capfail" -eq 0 && -n "$scope_capfail" ]] \
  && grep -q "could not say test.slice's cap (Failed to connect to bus: fixture), so the cap is unread" "$TMP_ROOT/runCapFail.err" \
  && ! grep -q 'carries no memory cap' "$TMP_ROOT/runCapFail.err"; then
  claim_pass "a failed read of the cap left the run in $scope_capfail (rc 0), and said the cap is unread"
else
  claim_fail "a failed read of the cap stopped the run, or named a cause it never saw" \
    "rc $rc_capfail · its scope ${scope_capfail:-none}" \
    "stderr: $(head -n 3 "$TMP_ROOT/runCapFail.err" | tr '\n' ' ')"
fi

# 6i. [i003] a run started as `node -r <module> jest`: node's own flag takes a value, so
#     a guess at the first arg reads the live run as a stray. the next run must read it
#     as a run, and take the other slot — never the same cores under a -g<N> name
printf '' > "$TMP_ROOT/noop.cjs"
run_jest bind=bind tag=stayR argpre="$TMP_ROOT/noop.cjs" FIXTURE_STAY_MS=8000 >"$TMP_ROOT/stayR.out" 2>"$TMP_ROOT/stayR.err" &
BG_PIDS+=("$!")
sleep 2
run_jest bind=bind tag=runBesideR >"$TMP_ROOT/runBesideR.out" 2>"$TMP_ROOT/runBesideR.err"
rc_beside_r=$?
for pid in "${BG_PIDS[@]}"; do wait "$pid" 2>/dev/null; done
BG_PIDS=()
scope_r="$(scope_of tag=stayR)"; scope_beside_r="$(scope_of tag=runBesideR)"
if [[ "$rc_beside_r" -eq 0 && "$scope_r" =~ ^test-proof-slot[0-9]+\.scope$ && "$scope_beside_r" =~ ^test-proof-slot[0-9]+\.scope$ && "$scope_r" != "$scope_beside_r" ]]; then
  claim_pass "a run started as node -r <module> jest reads as a run: the next took the other slot ($scope_r, then $scope_beside_r)"
else
  claim_fail "a run started as node -r <module> jest read as a stray, so the next took its cores" \
    "rc $rc_beside_r · first ${scope_r:-none} · next ${scope_beside_r:-none}" \
    "stderr: $(head -n 3 "$TMP_ROOT/runBesideR.err" | tr '\n' ' ')"
fi

# 6j. a taskset that fails (not by timeout) once the scope is taken: the manager took
#     the scope, so it is no refusal. the run keeps its scope, unpinned and said, and
#     its worker count stays sized to the slot
mkdir -p "$TMP_ROOT/failpin"
printf '#!/bin/sh\necho "taskset: failed to set pid affinity: fixture" >&2\nexit 1\n' > "$TMP_ROOT/failpin/taskset"
chmod 755 "$TMP_ROOT/failpin/taskset"
run_jest bind=bind tag=runFailPin PATH="$TMP_ROOT/failpin:$PATH" >"$TMP_ROOT/runFailPin.out" 2>"$TMP_ROOT/runFailPin.err"
rc_failpin=$?
scope_failpin="$(scope_of tag=runFailPin)"; par_failpin="$(field tag=runFailPin key=parallelism)"
if [[ "$rc_failpin" -eq 0 && -n "$scope_failpin" && "$par_failpin" == "$slot_size" ]] \
  && grep -q 'taskset could not pin cores .* (taskset: failed to set pid affinity: fixture), so this run is not pinned' "$TMP_ROOT/runFailPin.err" \
  && grep -q ' (unpinned) · ' "$TMP_ROOT/runFailPin.err" \
  && ! grep -q 'MalfunctionError' "$TMP_ROOT/runFailPin.err"; then
  claim_pass "a taskset that fails left the run in $scope_failpin (rc 0), unpinned and said, and jest still reads $par_failpin cores"
else
  claim_fail "a failed taskset stopped the run, or blamed the manager, or lifted the worker count" \
    "rc $rc_failpin · its scope ${scope_failpin:-none} · parallelism ${par_failpin:-none} (want $slot_size)" \
    "stderr: $(head -n 3 "$TMP_ROOT/runFailPin.err" | tr '\n' ' ')"
fi

# 6k. a nested jest rides its parent's slot, and still sizes its own worker count to
#     it: on a node with no availableParallelism, jest would read every box cpu
slot0_name="${SLOT_LINES[0]%% *}"; slot0_cpus="${SLOT_LINES[0]##* }"
printf "delete require('os').availableParallelism;\n" > "$TMP_ROOT/oldnode.cjs"
run_jest bind=bind tag=runNestOld pre="$TMP_ROOT/oldnode.cjs" cpus="$slot0_cpus" \
  GROVE_TESTBOUND_SLOT="$slot0_name-pinned" >"$TMP_ROOT/runNestOld.out" 2>"$TMP_ROOT/runNestOld.err"
rc_nest_old=$?
par_nest_old="$(field tag=runNestOld key=parallelism)"
if [[ "$rc_nest_old" -eq 0 && "$par_nest_old" == "$slot_size" ]] && ! grep -q 'testbound:' "$TMP_ROOT/runNestOld.err"; then
  claim_pass "a nested jest on a node with no availableParallelism rode its parent's slot, and reads $par_nest_old cores"
else
  claim_fail "a nested jest read every box cpu, or took a slot of its own" \
    "rc $rc_nest_old · parallelism ${par_nest_old:-none} (want $slot_size)" \
    "stderr: $(head -n 3 "$TMP_ROOT/runNestOld.err" | tr '\n' ' ')"
fi

# 6l. [i003] a scope call that times out on the client, yet lands in the manager later:
#     the run took the pinned path, then the manager moves it into the scope it asked
#     for. its pin must name that scope's own cores. both slots are free, so a least-run
#     pick is a tie broken by pid % 2, and the scope call asks for slot 0 first. an even
#     pid's pick is slot 0 too, so it cannot tell the two apart; an odd pid's pick is
#     slot 1, so only an odd pid shows a pin that follows the pick, not the scope.
#     tries repeat (up to 10) until an odd pid is seen; every try must pass the pin check.
#     pid parity is the box's to give: crews on a shared grove spawn between our runs,
#     so no spare spawn here can set it; ten even pids one after another is about 1 in 1000
mkdir -p "$TMP_ROOT/latebus"
real_busctl="$(command -v busctl)"
{
  printf '#!/bin/sh\n'
  printf 'setsid sh -c %s %s "$@" < /dev/null > /dev/null 2>&1 &\n' "'sleep 7; exec \"\$0\" \"\$@\"'" "$real_busctl"
  printf 'exec sleep 30\n'
} > "$TMP_ROOT/latebus/busctl"
chmod 755 "$TMP_ROOT/latebus/busctl"
slot0_cpus_late="${SLOT_LINES[0]##* }"
late_said=()
late_ok=1
late_odd_seen=0
late_tries=0
for try in 1 2 3 4 5 6 7 8 9 10; do
  late_tries=$try
  run_jest bind=bind tag="runLate$try" PATH="$TMP_ROOT/latebus:$PATH" FIXTURE_STAY_MS=9000 \
    >"$TMP_ROOT/runLate$try.out" 2>"$TMP_ROOT/runLate$try.err"
  rc_late=$?
  cpus_late="$(field tag="runLate$try" key=cpus)"
  end_late="$(field tag="runLate$try" key=cgroupEnd)"
  pid_late="$(field tag="runLate$try" key=pid)"
  late_said+=("try $try: pid ${pid_late:-none} · rc $rc_late · pinned ${cpus_late:-none} · at end ${end_late##*/}")
  [[ "$rc_late" -eq 0 && "$cpus_late" == "$slot0_cpus_late" && "$end_late" == *"/test-proof-slot0.scope" ]] || late_ok=0
  [[ -n "$pid_late" && $(( pid_late % 2 )) -eq 1 ]] && late_odd_seen=1
  [[ "$late_odd_seen" -eq 1 || "$late_ok" -eq 0 ]] && break
done
if [[ "$late_ok" -eq 0 ]]; then
  claim_fail "a scope call that landed late left a run on cores other than its scope's" "${late_said[@]}"
elif [[ "$late_odd_seen" -eq 0 ]]; then
  claim_fail "a scope call that landed late: no odd pid in $late_tries tries, so no try could tell a pin by pick from a pin by scope" \
    "${late_said[@]}" "every try did pass the pin check; re-run the play"
else
  claim_pass "a scope call that landed late moved $([[ "$late_tries" -eq 1 ]] && echo "its 1 run" || echo "all $late_tries runs") into test-proof-slot0.scope, pinned to its own cores $slot0_cpus_late, the last on an odd pid, whose pick by parity was slot 1"
fi

# 6m. a busy slot whose manager words its answer anew: busy is read from the scope's
#     own cgroup, so a reworded systemd still sends the run to the next slot, never 💥
mkdir -p "$TMP_ROOT/reworded"
{
  printf '#!/bin/sh\n'
  printf 'case "$*" in *test-proof-slot0.scope*) echo "Call failed: a unit by this name is live (fixture text)" >&2; exit 1 ;; esac\n'
  printf 'exec %s "$@"\n' "$real_busctl"
} > "$TMP_ROOT/reworded/busctl"
chmod 755 "$TMP_ROOT/reworded/busctl"
run_jest bind=bind tag=stayW FIXTURE_STAY_MS=8000 >"$TMP_ROOT/stayW.out" 2>"$TMP_ROOT/stayW.err" &
BG_PIDS+=("$!")
sleep 2
run_jest bind=bind tag=runReworded PATH="$TMP_ROOT/reworded:$PATH" >"$TMP_ROOT/runReworded.out" 2>"$TMP_ROOT/runReworded.err"
rc_reworded=$?
for pid in "${BG_PIDS[@]}"; do wait "$pid" 2>/dev/null; done
BG_PIDS=()
scope_w="$(scope_of tag=stayW)"; scope_reworded="$(scope_of tag=runReworded)"
if [[ "$rc_reworded" -eq 0 && "$scope_w" == "test-proof-slot0.scope" && "$scope_reworded" == "test-proof-slot1.scope" ]] \
  && ! grep -q 'MalfunctionError' "$TMP_ROOT/runReworded.err"; then
  claim_pass "a reworded answer for a busy slot read as busy: the run took $scope_reworded (rc 0), never a 💥"
else
  claim_fail "a reworded answer for a busy slot stopped the run, or sent it astray" \
    "rc $rc_reworded · busy run ${scope_w:-none} · this run ${scope_reworded:-none}" \
    "stderr: $(head -n 3 "$TMP_ROOT/runReworded.err" | tr '\n' ' ')"
fi

# 6e. [a002] a box with no unified cgroup v2 hierarchy: no `0::` line, so no scope can
#     cap the run. it starts pinned and says why, never counts every slot free in silence
printf "const fs = require('fs'); const r = fs.readFileSync;\nfs.readFileSync = (file, ...rest) => (file === '/proc/self/cgroup' ? '1:name=systemd:/user.slice\\\\n' : r(file, ...rest));\n" > "$TMP_ROOT/cgroupv1.cjs"
run_jest bind=bind tag=runV1 pre="$TMP_ROOT/cgroupv1.cjs" >"$TMP_ROOT/runV1.out" 2>"$TMP_ROOT/runV1.err"
rc_v1=$?
cpus_v1="$(field tag=runV1 key=cpus)"
if [[ "$rc_v1" -eq 0 && "$slot_cpus" == *" $cpus_v1 "* ]] \
  && grep -q 'this box has no unified cgroup v2 hierarchy, so this run starts outside test.slice' "$TMP_ROOT/runV1.err"; then
  claim_pass "a box with no cgroup v2 hierarchy started the run pinned to $cpus_v1 (rc 0), and said why"
else
  claim_fail "a box with no cgroup v2 hierarchy stopped the run, or ran it unpinned or silent" \
    "rc $rc_v1 · cores ${cpus_v1:-none}" \
    "stderr: $(head -n 3 "$TMP_ROOT/runV1.err" | tr '\n' ' ')"
fi

# 7. a node with no os.availableParallelism (< 18.14) — jest would read every box
#    cpu and fork one worker per cpu onto 4 cores; the preload sizes it to the pin
printf "delete require('os').availableParallelism;\n" > "$TMP_ROOT/oldnode.cjs"
run_jest bind=bind tag=runH pre="$TMP_ROOT/oldnode.cjs" >"$TMP_ROOT/runH.out" 2>"$TMP_ROOT/runH.err"
rc_h=$?
cpus_h="$(field tag=runH key=cpus)"; par_h="$(field tag=runH key=parallelism)"
want_h="$(cpu_list_count "$cpus_h")"
if [[ "$rc_h" -eq 0 && -n "$cpus_h" && "$par_h" == "$want_h" ]]; then
  claim_pass "a node with no availableParallelism reads $par_h, the size of its pin $cpus_h — not every box cpu"
else
  claim_fail "a node with no availableParallelism read the whole box" \
    "rc $rc_h · cores ${cpus_h:-none} · parallelism ${par_h:-none} (want ${want_h:-?})" \
    "stderr: $(head -n 3 "$TMP_ROOT/runH.err" | tr '\n' ' ')"
fi

# 4. end what this play started; its scopes then empty and collect
for pid in "${STRAY_PIDS[@]}"; do kill "$pid" 2>/dev/null; done
STRAY_PIDS=()
left=0
for _ in $(seq 1 10); do
  sleep 1
  left="$(timeout -k 2 10 systemctl --user list-units --all --plain --no-legend 'test-proof-*' < /dev/null 2>/dev/null | wc -l)"
  [[ "$left" -eq 0 ]] && break
done
if [[ "$left" -eq 0 ]]; then
  claim_pass "every test-proof scope collected once its last process ended"
else
  claim_fail "$left test-proof scope(s) remain" "$(timeout -k 2 10 systemctl --user list-units --all --plain --no-legend 'test-proof-*' < /dev/null 2>/dev/null | head -n 3 | tr '\n' ' ')"
fi

# 8. the overflow line names each run already on the shared slot, so a hung one is
#    named with its age and repo (case 7)
if grep -Eq '^      ⇒ test-proof-slot[0-9]+ · pid [0-9]+ · [0-9]+(m[0-9]+)?s · ' "$TMP_ROOT/runD.err"; then
  claim_pass "the overflow line names a run on the shared slot: its scope, pid, age, and dir"
else
  claim_fail "the overflow line names no run on the shared slot" "stderr: $(head -n 4 "$TMP_ROOT/runD.err" | tr '\n' ' ')"
fi

# 10. the cost of no wait, on record: a timeout-bound suite that passes alone goes red
#     on a shared slot, and its overflow line says a timeout there may be load
BURN=300000000
run_jest bind=bind tag=burnMeasure FIXTURE_BURN="$BURN" >/dev/null 2>"$TMP_ROOT/burnMeasure.err"
alone_ms="$(field tag=burnMeasure key=burnMs)"
deadline_ms=$(( ${alone_ms:-0} * 5 / 4 ))
run_jest bind=bind tag=burnAlone FIXTURE_BURN="$BURN" FIXTURE_DEADLINE_MS="$deadline_ms" \
  >"$TMP_ROOT/burnAlone.out" 2>"$TMP_ROOT/burnAlone.err"
rc_alone=$?
run_jest bind=bind tag=burnKeepA FIXTURE_BURN=$((BURN * 4)) >/dev/null 2>"$TMP_ROOT/burnKeepA.err" &
BG_PIDS+=("$!")
sleep 1
run_jest bind=bind tag=burnKeepB FIXTURE_BURN=$((BURN * 4)) >/dev/null 2>"$TMP_ROOT/burnKeepB.err" &
BG_PIDS+=("$!")
sleep 1
run_jest bind=bind tag=burnShared FIXTURE_BURN="$BURN" FIXTURE_DEADLINE_MS="$deadline_ms" \
  >"$TMP_ROOT/burnShared.out" 2>"$TMP_ROOT/burnShared.err"
rc_shared=$?
for pid in "${BG_PIDS[@]}"; do wait "$pid" 2>/dev/null; done
BG_PIDS=()
shared_ms="$(field tag=burnShared key=burnMs)"
if [[ "$rc_alone" -eq 0 && "$rc_shared" -eq 1 ]] \
  && grep -q 'Exceeded timeout' "$TMP_ROOT/burnShared.out" \
  && grep -q 'a timeout here may be load, not a fault' "$TMP_ROOT/burnShared.err" \
  && grep -q 'this run exited 1 on cores it shared with another run' "$TMP_ROOT/burnShared.err" \
  && ! grep -q 'on cores it shared' "$TMP_ROOT/burnAlone.err"; then
  claim_pass "a timeout-bound suite passed alone (${alone_ms}ms, deadline ${deadline_ms}ms) and went red on a shared slot (${shared_ms}ms); at start and at exit it says a timeout there may be load"
else
  claim_fail "the shared-slot cost did not show as asked" \
    "alone rc $rc_alone · ${alone_ms:-?}ms · deadline ${deadline_ms}ms · shared rc $rc_shared · ${shared_ms:-?}ms" \
    "shared stderr: $(head -n 5 "$TMP_ROOT/burnShared.err" | tr '\n' ' ')"
fi

# 11. [i001] a marker a stray carries outside test.slice proves naught: the run drops
#     it and takes a slot of its own, never rides unbound
run_jest bind=bind tag=runStray GROVE_TESTBOUND_SLOT=test-proof-slot0 >"$TMP_ROOT/runStray.out" 2>"$TMP_ROOT/runStray.err"
rc_stray=$?
scope_stray="$(scope_of tag=runStray)"
if [[ "$rc_stray" -eq 0 && "$scope_stray" =~ ^test-proof-slot[0-9]+(-[go][0-9-]+)?\.scope$ ]]; then
  claim_pass "a run that inherits a marker outside test.slice took its own slot: $scope_stray"
else
  claim_fail "a run with an unproven marker skipped its bound" \
    "rc $rc_stray · its scope ${scope_stray:-none} · cgroup $(field tag=runStray key=cgroup)" \
    "stderr: $(head -n 3 "$TMP_ROOT/runStray.err" | tr '\n' ' ')"
fi

# 12. a stderr that refuses the preload's lines (a pipe whose reader left) never stops
#     the run: the line is lost, the run keeps its bound. the pre file makes each
#     testbound line throw EPIPE, as a gone reader would; jest's own lines pass
printf "const fs = require('fs'); const w = fs.writeSync;\nfs.writeSync = (fd, data, ...rest) => {\n  if (fd === 2 && String(data).includes('testbound')) { const e = new Error('EPIPE: broken pipe, write'); e.code = 'EPIPE'; throw e; }\n  return w(fd, data, ...rest);\n};\n" > "$TMP_ROOT/epipe.cjs"
run_jest bind=bind tag=runEpipe pre="$TMP_ROOT/epipe.cjs" >"$TMP_ROOT/runEpipe.out" 2>"$TMP_ROOT/runEpipe.err"
rc_epipe=$?
cg_epipe="$(field tag=runEpipe key=cgroup)"
if [[ "$rc_epipe" -eq 0 && "$cg_epipe" == *"/test.slice/"* ]] && ! grep -q 'testbound' "$TMP_ROOT/runEpipe.err"; then
  claim_pass "a stderr that throws EPIPE on the bind line cost the line, not the run: rc 0, in test.slice"
else
  claim_fail "a stderr that throws EPIPE stopped the run or lost its bound" \
    "rc $rc_epipe · cgroup ${cg_epipe##*::}" \
    "stderr: $(head -n 3 "$TMP_ROOT/runEpipe.err" | tr '\n' ' ')"
fi

# 9. the lines a crew reads, snapped: a reword is a reviewed diff, never a silent drift
# shellcheck source=/dev/null
source "$(dirname "${BASH_SOURCE[0]}")/play.testbound.operations.sh"
PRELOAD_LINES="$(
  for case_line in 'stayA|a free slot' 'runD|every slot has a run' 'runG|no user manager answers' 'runGred|no user manager answers, and the run goes red' 'runSlow|the manager answers, then stalls on the scope call' 'runSlowPin|taskset stalls once the scope is taken' 'burnShared|every slot has a run, and the run goes red'; do
    echo ""   # one blank line before each ━━ title: the space every testbound snap shares
    echo "━━ ${case_line#*|}"
    testbound_preload_lines_masked tmp="$TMP_ROOT" < "$TMP_ROOT/${case_line%%|*}.err"
  done
)"
# shellcheck source=/dev/null
source "$(dirname "${BASH_SOURCE[0]}")/play.snap.operations.sh"
play_snap_verify dir="$(dirname "${BASH_SOURCE[0]}")/prove.testbound-queues-turn-no-test-red.snap" \
  name=preload-lines actual="$PRELOAD_LINES" || FAILED=$((FAILED + 1))

[[ "$FAILED" -eq 0 ]] && { echo "🌲 every claim passed"; exit 0; }
echo "💥 MalfunctionError: $FAILED claim(s) failed — each is named above"
exit 1
