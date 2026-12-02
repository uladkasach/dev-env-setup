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
#           7. a node with no os.availableParallelism (< 18.14) → jest's read is
#              the size of its pin, not every box cpu
#           4. every test-proof scope collects once its processes end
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
if [[ "$(timeout -k 2 10 systemctl --user show test.slice -p FragmentPath --value 2>/dev/null)" != "$HOME/.config/systemd/user/test.slice" ]]; then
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
fs.writeFileSync(path.join(process.env.FIXTURE_REPORTS, `${process.env.FIXTURE_TAG}.json`), JSON.stringify(report));
process.stdout.write('Tests:       1 passed, 1 total\n');
JS
chmod 755 "$TMP_ROOT/repo/node_modules/jest/bin/jest.js"

# the real node, past the testbound shim: the shim would add the INSTALLED preload
SHIM_DIR="$HOME/.local/share/grove/testbound/bin"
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
#         named args: bind=<preload dir> tag=<report name> [pre=<a file required first>];
#         the args after them go to env
run_jest() {
  local bind="" tag="" pre=""
  while [[ $# -gt 0 ]]; do
    case "$1" in
      bind=*) bind="${1#bind=}" ;;
      tag=*) tag="${1#tag=}" ;;
      pre=*) pre="--require \"${1#pre=}\" " ;;
      *) break ;;
    esac
    shift
  done
  (cd "$TMP_ROOT/repo" && env -u GROVE_TESTBOUND_SLOT "$@" \
    NODE_OPTIONS="$pre--require \"$TMP_ROOT/$bind/testbound.preload.cjs\"" \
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
  left="$(timeout -k 2 10 systemctl --user list-units --all --plain --no-legend 'test-proof-*' 2>/dev/null | wc -l)"
  [[ "$left" -eq 0 ]] && break
done
if [[ "$left" -eq 0 ]]; then
  claim_pass "every test-proof scope collected once its last process ended"
else
  claim_fail "$left test-proof scope(s) remain" "$(timeout -k 2 10 systemctl --user list-units --all --plain --no-legend 'test-proof-*' 2>/dev/null | head -n 3 | tr '\n' ' ')"
fi

[[ "$FAILED" -eq 0 ]] && { echo "🌲 every claim passed"; exit 0; }
echo "💥 $FAILED claim(s) failed — each is named above"
exit 1
