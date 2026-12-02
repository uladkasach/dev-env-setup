#!/usr/bin/env bash
######################################################################
# prove.test-runs-keep-their-bound — on an applied grove, every jest run a
# crew can start lands in one test slot, on that slot's cores, and the seats
# keep every core
#
# .what = builds a fixture repo whose `node_modules/jest/bin/jest.js` reports
#         what jest itself would read — availableParallelism, its cgroup, its
#         cpus, a forked worker's cgroup and cpus, a nested run's slot — then
#         starts it by each door, from a fresh `zsh -c` (a crew's shell), and
#         judges each report:
#           seat      a claude seat and a fresh zsh read every cpu
#           doors     .bin/jest · npx jest · node …/jest.js · rhx git.repo.test
#           escape    a door that sets NODE_OPTIONS itself still binds (the shim)
#           scope     `jest --listTests` with both slots busy returns at once, unbound
#           blocks    two runs at once take disjoint blocks
#           queue     a third and a fourth run, while both slots are busy, start at
#                     once and pass: each in an overflow scope in test.slice, on
#                     a slot's cores, spread across both slots — a queue never
#                     turns a test red
#           nested    a jest inside a run rides its parent's slot
#           slice     test.slice carries this bundle's bounds
#
# .why  = the bundle's verify reads files only; only a run shows that a process
#         the crews start ends up where the bound says
#
# ⚠️ .what it does NOT prove
#   - real jest's pool size: the fixture computes `availableParallelism() - 1`,
#     the formula `jest-config/getMaxWorkers` uses (cited in the vision). a real
#     suite in a crew repo confirms it
#   - a ram kill: no fixture outgrows 16G on purpose
#
# .the write — a temp fixture dir and short transient scopes in test.slice,
#   run on the live grove by the director's order. a trap kills every fixture
#   run and removes the dir; a scope frees when its run exits. it occupies the
#   box's two real slots for ~20s, so a crew run that starts then shares a
#   slot's cores
#
# usage:
#   rhx play.run --play prove.test-runs-keep-their-bound
######################################################################
set -uo pipefail

SHARE_DIR="$HOME/.local/share/grove/testbound"
SLOTS_FILE="$SHARE_DIR/testbound.slots"
FAILED=0
FIX=""
BG_PIDS=()

cleanup() {
  local pid
  for pid in "${BG_PIDS[@]}"; do kill "$pid" 2>/dev/null; wait "$pid" 2>/dev/null; done
  [[ -n "$FIX" && -d "$FIX" ]] && rm -rf "$FIX"
}
trap cleanup EXIT

claim_pass() { echo "   • $1 ✔"; }
claim_fail() { echo "   💥 MalfunctionError: $1"; shift; local why; for why in "$@"; do echo "      ⇒ $why"; done; FAILED=$((FAILED + 1)); }

echo "🌲 prove.test-runs-keep-their-bound"
# no slot table = the caller has not applied the bundle here: a fix the caller owns
if [[ ! -r "$SLOTS_FILE" ]]; then
  echo "   ✋ ConstraintError: $SLOTS_FILE is absent — this box has no applied bound to prove"
  echo "      fix: rhx grove.provision --what 1.6.8.testbound --mode apply"
  exit 2
fi
CPU_ALL="0-$(( $(getconf _NPROCESSORS_ONLN) - 1 ))"
mapfile -t SLOT_LINES < "$SLOTS_FILE"
echo "   ├─ slots: ${SLOT_LINES[*]}"
echo "   └─ every cpu: $CPU_ALL"

# .what = the fixture repo: a package.json, a test file, and a jest that reports
FIX="$(mktemp -d)"
mkdir -p "$FIX/node_modules/jest/bin" "$FIX/node_modules/.bin" "$FIX/reports" "$FIX/src"
cat > "$FIX/package.json" <<'JSON'
{ "name": "testbound-fixture", "private": true, "scripts": { "test:unit": "jest" } }
JSON
printf 'test("probe", () => {});\n' > "$FIX/src/probe.test.js"
cat > "$FIX/node_modules/jest/bin/jest.js" <<'JS'
#!/usr/bin/env node
const os = require('os');
const fs = require('fs');
const path = require('path');
const cp = require('child_process');
const read = () => ({
  cgroup: fs.readFileSync('/proc/self/cgroup', 'utf8').trim(),
  cpus: /Cpus_allowed_list:\s*(\S+)/.exec(fs.readFileSync('/proc/self/status', 'utf8'))[1],
});
if (process.argv.includes('--listTests')) {
  fs.writeFileSync(path.join(process.env.FIXTURE_REPORTS, `list.${process.pid}.json`), JSON.stringify(read()));
  process.stdout.write(`${path.join(process.cwd(), 'src/probe.test.js')}\n`);
  process.exit(0);
}
const report = { ...read(), parallelism: os.availableParallelism(), slot: process.env.GROVE_TESTBOUND_SLOT || '' };
const worker = cp.spawnSync(process.execPath, ['-e', `
  const fs = require('fs');
  process.stdout.write(JSON.stringify({
    cgroup: fs.readFileSync('/proc/self/cgroup', 'utf8').trim(),
    cpus: /Cpus_allowed_list:\\s*(\\S+)/.exec(fs.readFileSync('/proc/self/status', 'utf8'))[1],
  }));`], { encoding: 'utf8' });
report.worker = JSON.parse(worker.stdout);
if (process.env.FIXTURE_NESTED === '1') {
  const startedAt = Date.now();
  cp.spawnSync(process.execPath, [__filename], { env: { ...process.env, FIXTURE_NESTED: '0', FIXTURE_TAG: 'nested' }, stdio: 'inherit' });
  report.nestedMs = Date.now() - startedAt;
}
const stayMs = Number(process.env.FIXTURE_STAY_MS || 0);
if (stayMs) Atomics.wait(new Int32Array(new SharedArrayBuffer(4)), 0, 0, stayMs);
const tag = process.env.FIXTURE_TAG || String(process.pid);
fs.writeFileSync(path.join(process.env.FIXTURE_REPORTS, `${tag}.json`), JSON.stringify(report));
process.stdout.write('Tests:       1 passed, 1 total\n');
JS
# a real install marks jest's bin executable; the fixture must too, or a shell exec of
#   the link is refused before node starts, and the preload is never asked
chmod 755 "$FIX/node_modules/jest/bin/jest.js"
ln -s ../jest/bin/jest.js "$FIX/node_modules/.bin/jest"
# git.repo.test reads the repo root first, so the fixture is a git repo; and a
#   bare fixture has no `.agent` for rhx to find the skill in, so the door calls
#   the skill's own executable by path — the `npm run` door it takes is the claim
git -C "$FIX" init -q
# git.repo.test refuses a repo with no jest.<what>.config.ts before jest starts;
#   the fixture jest reads no config, so an empty one is enough
printf 'export default {};\n' > "$FIX/jest.unit.config.ts"
PLAY_REPO="$(cd "$(dirname "${BASH_SOURCE[0]}")/../.." && pwd)"
GIT_REPO_TEST="$PLAY_REPO/.agent/repo=ehmpathy/role=mechanic/skills/git.repo.test/git.repo.test.sh"

# .what = run a command as a crew does: a fresh non-interactive zsh, in the fixture;
#         named args: tag=<report name> cmd=<shell line>. stderr lands in $FIX/<tag>.err
crew() {
  local tag="" cmd="" arg
  for arg in "$@"; do
    case "$arg" in
      tag=*) tag="${arg#tag=}" ;;
      cmd=*) cmd="${arg#cmd=}" ;;
    esac
  done
  FIXTURE_REPORTS="$FIX/reports" FIXTURE_TAG="$tag" timeout -k 2 420 zsh -c "cd '$FIX' && $cmd" < /dev/null 2>"$FIX/$tag.err"
}

# .what = read one field of a report; named args: tag=<report name> expr=<js on r>
field() {
  local tag="" expr="" arg
  for arg in "$@"; do
    case "$arg" in
      tag=*) tag="${arg#tag=}" ;;
      expr=*) expr="${arg#expr=}" ;;
    esac
  done
  node -e "const r = require('$FIX/reports/$tag.json'); const v = ($expr); process.stdout.write(String(v));" 2>/dev/null
}

# .what = the core count of a cpu list such as 0-3,8-11
cpu_list_count() {
  awk -v l="$1" 'BEGIN { n = split(l, p, ","); c = 0; for (i = 1; i <= n; i++) { m = split(p[i], r, "-"); c += (m == 2 ? r[2] - r[1] + 1 : 1) } print c }'
}

# .what = a slot table line's two fields: `test-slot0 28-31` → `test-slot0` | `28-31`
as_slot_name() { printf '%s' "${1%% *}"; }
as_slot_cpus() { printf '%s' "${1##* }"; }

# .what = judge a report: inside a slot scope, on that slot's cores, sized to them, worker the same;
#         named args: tag=<report name> label=<words for the claim>
judge_bound() {
  local tag="" label="" arg
  for arg in "$@"; do
    case "$arg" in
      tag=*) tag="${arg#tag=}" ;;
      label=*) label="${arg#label=}" ;;
    esac
  done
  if [[ ! -f "$FIX/reports/$tag.json" ]]; then
    claim_fail "$label wrote no report" "the fixture jest never ran, or ran outside this fixture" \
      "its stderr: $(tail -n 3 "$FIX/$tag.err" 2>/dev/null | tr '\n' ' ')"
    return
  fi
  local cg cpus par wcg wcpus slot_line slot_name slot_cpus block_n
  cg="$(field tag="$tag" expr=r.cgroup)"; cpus="$(field tag="$tag" expr=r.cpus)"; par="$(field tag="$tag" expr=r.parallelism)"
  wcg="$(field tag="$tag" expr=r.worker.cgroup)"; wcpus="$(field tag="$tag" expr=r.worker.cpus)"
  for slot_line in "${SLOT_LINES[@]}"; do
    slot_name="$(as_slot_name "$slot_line")"; slot_cpus="$(as_slot_cpus "$slot_line")"
    # its own name, a -g<N> past strays, or an -o<pid> overflow on its cores
    [[ "$cg" =~ /test\.slice/${slot_name}(-g[0-9]+|-o[0-9]+(-[0-9]+)?)?\.scope ]] || continue
    block_n="$(cpu_list_count "$slot_cpus")"
    if [[ "$cpus" == "$slot_cpus" && "$par" == "$block_n" && "$wcg" == "$cg" && "$wcpus" == "$slot_cpus" ]]; then
      claim_pass "$label: $slot_name · cores $cpus · jest reads $par, so $((par > 1 ? par - 1 : 1)) workers · its worker too"
    else
      claim_fail "$label entered $slot_name but not its bound" "cpus $cpus (want $slot_cpus) · parallelism $par (want $block_n)" "worker cgroup ${wcg##*/} · worker cpus $wcpus"
    fi
    return
  done
  claim_fail "$label ran outside every test slot" "cgroup: ${cg##*::}" "cpus: $cpus · parallelism $par"
}

# seat — the seats keep every cpu
seat_pid="$$"
while [[ "$seat_pid" -gt 1 && "$(cat "/proc/$seat_pid/comm" 2>/dev/null)" != claude ]]; do
  seat_pid="$(awk '/^PPid:/ { print $2 }' "/proc/$seat_pid/status" 2>/dev/null)"
  [[ -n "$seat_pid" ]] || { seat_pid=1; break; }
done
# no seat above this run (a human's terminal) → any claude seat on the box answers instead
[[ "$seat_pid" -gt 1 ]] || seat_pid="$(pgrep -u "$(id -u)" -x claude | head -n 1)"
if [[ -n "$seat_pid" && "$seat_pid" -gt 1 ]]; then
  seat_cpus="$(awk '/^Cpus_allowed_list:/ { print $2 }' "/proc/$seat_pid/status")"
  if [[ "$seat_cpus" == "$CPU_ALL" ]]; then
    claim_pass "the claude seat (pid $seat_pid) reads affinity $seat_cpus"
  else
    claim_fail "the claude seat (pid $seat_pid) reads affinity $seat_cpus, not $CPU_ALL"
  fi
else
  claim_fail "no claude seat lives on this box, so the seat claim has naught to read" \
    "a grove hosts its crews' seats; run this play where one lives"
fi
shell_cpus="$(timeout -k 2 10 zsh -c "awk '/^Cpus_allowed_list:/ { print \$2 }' /proc/self/status" < /dev/null)"
if [[ "$shell_cpus" == "$CPU_ALL" ]]; then
  claim_pass "a fresh crew zsh reads affinity $shell_cpus"
else
  claim_fail "a fresh crew zsh reads affinity $shell_cpus, not $CPU_ALL"
fi
login_cpus="$(timeout -k 2 20 zsh -l -c "awk '/^Cpus_allowed_list:/ { print \$2 }' /proc/self/status" < /dev/null 2>/dev/null | tail -n 1)"
if [[ "$login_cpus" == "$CPU_ALL" ]]; then
  claim_pass "a login zsh reads affinity $login_cpus"
else
  claim_fail "a login zsh reads affinity ${login_cpus:-unread}, not $CPU_ALL" "a login profile must never carry a pin: the seats inherit it"
fi

# doors — each from a fresh crew zsh, one at a time
crew tag=bin  cmd='node_modules/.bin/jest' >/dev/null
judge_bound tag=bin  label='node_modules/.bin/jest'
crew tag=npx  cmd='npx --no-install jest' >/dev/null
judge_bound tag=npx  label='npx jest'
crew tag=node cmd='node node_modules/jest/bin/jest.js' >/dev/null
judge_bound tag=node label='node …/jest/bin/jest.js'
crew tag=grt  cmd="bash '$GIT_REPO_TEST' --what unit --mode apply" >"$FIX/grt.out"; grt_rc=$?
judge_bound tag=grt label='git.repo.test (npm run)'
# a door that wrote no report names why: its own exit and its last words
[[ -f "$FIX/reports/grt.json" ]] || {
  echo "      ⇒ git.repo.test exit $grt_rc · stdout tail:"
  tail -n 12 "$FIX/grt.out" | awk '{ print "         " $0 }'
}

# escape — a door that sets NODE_OPTIONS itself; only the shim can rebind it
crew tag=escape cmd='NODE_OPTIONS=--max-old-space-size=512 node_modules/.bin/jest' >/dev/null
judge_bound tag=escape label='a jest whose caller set NODE_OPTIONS itself'

# blocks + scope — two runs that stay a while, then --listTests beside them
FIXTURE_STAY_MS=20000 crew tag=stayA cmd='node_modules/.bin/jest' >/dev/null &
BG_PIDS+=("$!")
sleep 3
FIXTURE_STAY_MS=12000 crew tag=stayB cmd='node_modules/.bin/jest' >/dev/null &
BG_PIDS+=("$!")
sleep 3
list_start="$(date +%s)"
crew tag=list cmd='node_modules/.bin/jest --listTests' >/dev/null
list_secs=$(( $(date +%s) - list_start ))
list_report="$(find "$FIX/reports" -maxdepth 1 -name 'list.*.json' | head -n 1)"
list_cg="$( [[ -n "$list_report" ]] && node -e "process.stdout.write(require('$list_report').cgroup)")"
if [[ -n "$list_report" && "$list_cg" != *"/test.slice/"* && "$list_secs" -lt 10 ]]; then
  claim_pass "jest --listTests with both slots busy returned in ${list_secs}s, unbound"
else
  claim_fail "jest --listTests with both slots busy took ${list_secs}s or entered test.slice" "cgroup: ${list_cg##*::}"
fi

# queue — a third and a fourth run while both slots are busy: neither waits, both pass
FIXTURE_STAY_MS=6000 crew tag=third cmd='node_modules/.bin/jest' >"$FIX/third.out" &
third_pid=$!
BG_PIDS+=("$third_pid")
sleep 2
fourth_start="$(date +%s)"
crew tag=fourth cmd='node_modules/.bin/jest' >"$FIX/fourth.out"
fourth_rc=$?
fourth_secs=$(( $(date +%s) - fourth_start ))
wait "$third_pid"; third_rc=$?
judge_bound tag=third label='a third run beside two'
judge_bound tag=fourth label='a fourth run beside three'
over_third="$(field tag=third expr=r.cgroup | grep -o 'test-slot[0-9]*-o[0-9-]*\.scope' | head -n 1)"
over_fourth="$(field tag=fourth expr=r.cgroup | grep -o 'test-slot[0-9]*-o[0-9-]*\.scope' | head -n 1)"
passed="$(cat "$FIX/third.out" "$FIX/fourth.out" | grep -c '1 passed')"
said_share="$(cat "$FIX/third.err" "$FIX/fourth.err" | grep -c 'every slot has a run')"
if [[ "$third_rc" -eq 0 && "$fourth_rc" -eq 0 && "$passed" -eq 2 && -n "$over_third" && -n "$over_fourth" && "$said_share" -eq 2 && "$fourth_secs" -lt 10 ]]; then
  claim_pass "a queue turned no test red: the third and fourth runs started at once (fourth ${fourth_secs}s), exit 0, in $over_third and $over_fourth"
else
  claim_fail "a run beside two busy slots did not start at once and pass" \
    "third rc $third_rc · fourth rc $fourth_rc in ${fourth_secs}s · passed $passed of 2 · overflow scopes: ${over_third:-none} ${over_fourth:-none}" \
    "stderr: $(cat "$FIX/third.err" "$FIX/fourth.err" | head -n 3 | tr '\n' ' ')"
fi
cpus_third="$(field tag=third expr=r.cpus)"; cpus_fourth="$(field tag=fourth expr=r.cpus)"
if [[ -n "$cpus_third" && -n "$cpus_fourth" && "$cpus_third" != "$cpus_fourth" ]]; then
  claim_pass "the overflow spread: the third shared $cpus_third, the fourth shared $cpus_fourth"
else
  claim_fail "two overflow runs piled onto one slot" "third: ${cpus_third:-none} · fourth: ${cpus_fourth:-none}"
fi
for pid in "${BG_PIDS[@]}"; do wait "$pid" 2>/dev/null; done
BG_PIDS=()
judge_bound tag=stayA label='the first of two runs at once'
judge_bound tag=stayB label='the second of two runs at once'
cpus_a="$(field tag=stayA expr=r.cpus)"; cpus_b="$(field tag=stayB expr=r.cpus)"
if [[ -n "$cpus_a" && -n "$cpus_b" && "$cpus_a" != "$cpus_b" ]]; then
  claim_pass "two runs at once took disjoint blocks: $cpus_a and $cpus_b"
else
  claim_fail "two runs at once took the same block, or none" "first: ${cpus_a:-none} · second: ${cpus_b:-none}"
fi

# nested — a jest inside a run rides its parent's slot
FIXTURE_NESTED=1 crew tag=parent cmd='node_modules/.bin/jest' >/dev/null
judge_bound tag=parent label='a run whose test starts jest'
judge_bound tag=nested label='the jest inside it'
if [[ -f "$FIX/reports/nested.json" && "$(field tag=nested expr=r.cgroup)" == "$(field tag=parent expr=r.cgroup)" ]]; then
  claim_pass "the nested jest rode its parent's slot in $(field tag=parent expr=r.nestedMs)ms"
else
  claim_fail "the nested jest did not ride its parent's slot" "parent: $(field tag=parent expr=r.slot) · nested: $(field tag=nested expr=r.slot)"
fi

# slice — the bounds this bundle declares; the ask is bounded, a wedged manager never replies
props="$(timeout -k 2 10 systemctl --user show test.slice -p FragmentPath -p MemoryHigh -p MemoryMax -p CPUQuotaPerSecUSec < /dev/null 2>/dev/null | tr '\n' ' ')"
if [[ "$props" == *"FragmentPath=$HOME/.config/systemd/user/test.slice"* \
   && "$props" == *"MemoryHigh=12884901888"* && "$props" == *"MemoryMax=17179869184"* ]]; then
  claim_pass "test.slice reads its unit · MemoryHigh=12G · MemoryMax=16G · ${props##*CPUQuotaPerSecUSec=}"
else
  claim_fail "test.slice does not carry this bundle's bounds" "${props:-the user manager did not answer within 10s}"
fi

if [[ "$FAILED" -eq 0 ]]; then
  echo "🌲 every claim passed"
  exit 0
fi
echo "💥 $FAILED claim(s) failed — each is named above"
exit 1
