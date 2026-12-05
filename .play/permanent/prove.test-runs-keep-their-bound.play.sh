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

# the installed paths, from the bundle's own declared readers
REPO="${GROVE_SRC:-}"
if [[ -z "$REPO" ]]; then
  for cand in "$PWD/src" "$HOME/git/more/dev-env-setup/src"; do
    [[ -d "$cand/grove.provision" ]] && { REPO="$cand"; break; }
  done
fi
REPO="${REPO:-$PWD/src}"
BUNDLE="$REPO/grove.provision/1.system/1.6.procs/1.6.8.testbound"
if [[ ! -f "$BUNDLE/_.sh" ]]; then
  echo "   💥 MalfunctionError: this checkout lacks the testbound bundle — no claim can be asked"
  exit 1
fi
export GROVE_SRC="$REPO"
# shellcheck source=/dev/null
source "$BUNDLE/_.sh"
SHARE_DIR="$(grove_provision_1_6_8_testbound_share_dir)"
SLOTS_FILE="$SHARE_DIR/testbound.slots"
FAILED=0
SKIPPED=0
FIX=""
BG_PIDS=()

cleanup() {
  local pid
  for pid in "${BG_PIDS[@]}"; do kill "$pid" 2>/dev/null; wait "$pid" 2>/dev/null; done
  [[ -n "$FIX" && -d "$FIX" ]] && rm -rf "$FIX"
}
trap cleanup EXIT

claim_pass() { echo "   • $1 ✔"; }
# .what = a count of crew runs, its noun agreed to the count; named args: n=
as_crew_runs() { local n="${1#n=}"; [[ "$n" -eq 1 ]] && echo "1 crew run" || echo "$n crew runs"; }
claim_fail() { echo "   💥 MalfunctionError: $1"; shift; local why; for why in "$@"; do echo "      ⇒ $why"; done; FAILED=$((FAILED + 1)); }

echo "🌲 prove.test-runs-keep-their-bound"
# no slot table = the caller has not applied the bundle here: a fix the caller owns
if [[ ! -r "$SLOTS_FILE" ]]; then
  echo "   ✋ ConstraintError: $SLOTS_FILE is absent — this box has no applied bound to prove"
  echo "      fix: rhx grove.provision --what 1.6.8.testbound --mode apply"
  exit 2
fi
# the box's cpu count, from the bundle's guarded reader: a failed read names its fault
if ! NCPU="$(grove_provision_1_6_8_testbound_cpu_count)"; then
  echo "   💥 MalfunctionError: this box's cpu count could not be read, so no affinity claim can be asked"
  exit 1
fi
CPU_ALL="0-$(( NCPU - 1 ))"
mapfile -t SLOT_LINES < "$SLOTS_FILE"
echo "   ├─ slots: ${SLOT_LINES[*]}"
echo "   └─ every cpu: $CPU_ALL"

# .what = the fixture repo: a package.json, a test file, and a jest that reports
FIX="$(mktemp -d)"
mkdir -p "$FIX/node_modules/jest/bin" "$FIX/node_modules/.bin" "$FIX/reports" "$FIX/src"
cat > "$FIX/package.json" <<'JSON'
{ "name": "testbound-fixture", "private": true, "scripts": { "test": "jest", "test:unit": "jest" } }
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
if (process.env.FIXTURE_FAIL === '1') {
  process.stderr.write('  ● probe › fails on purpose\n');
  process.stdout.write('Tests:       1 failed, 1 total\n');
  process.exit(1);
}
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
crew tag=pnpm cmd='pnpm test' >/dev/null
judge_bound tag=pnpm label='pnpm test'
crew tag=grt  cmd="bash '$GIT_REPO_TEST' --what unit --mode apply" >"$FIX/grt.out"; grt_rc=$?
judge_bound tag=grt label='git.repo.test (npm run)'
# a door that wrote no report names why: its own exit and its last words
[[ -f "$FIX/reports/grt.json" ]] || {
  echo "      ⇒ git.repo.test exit $grt_rc · stdout tail:"
  tail -n 12 "$FIX/grt.out" | awk '{ print "         " $0 }'
}
# a red run through git.repo.test: it keeps jest's stderr in a log (a green run omits
#   it by default), and a crew opens that log when a run goes red. the log opens with
#   the preload's lines: the bind line, and on overflow the 🌙 block with its "may be
#   load" hint ahead of it, before any line of jest's own
#   the path is the one git.repo.test prints, so the play reads the log a crew is sent to
crew tag=grtred cmd="FIXTURE_FAIL=1 bash '$GIT_REPO_TEST' --what unit --mode apply" >"$FIX/grtred.out"
grt_rel="$(grep -oE '\.log/role=mechanic/skill=git\.repo\.test/what=unit/[^ ]*\.stderr\.log' "$FIX/grtred.out" | tail -n 1)"
grt_log="${grt_rel:+$FIX/$grt_rel}"
grt_head="$( [[ -n "$grt_log" && -r "$grt_log" ]] && head -n 12 "$grt_log")"
grt_first="$(printf '%s\n' "$grt_head" | head -n 1)"
# the bind line closes the preload's block: every line ahead of it is the preload's own
grt_bind="$(printf '%s\n' "$grt_head" | awk '/^   • testbound: / { print; exit } !/^   (🌙 testbound: |   (⇒|read why:))/ { exit }')"
if [[ "$grt_first" =~ ^\ \ \ (•|🌙)\ testbound:\  && -n "$grt_bind" ]]; then
  claim_pass "a red git.repo.test run keeps its stderr log, and it opens with the preload's lines, the bind line last"
else
  claim_fail "a red git.repo.test run's stderr log does not open with the preload's lines" \
    "log: ${grt_log:-none named in its output}" "head: $(printf '%s' "$grt_head" | tr '\n' ' ')" \
    "its output: $(tail -n 8 "$FIX/grtred.out" | tr '\n' ' ')"
fi
# shellcheck source=/dev/null
source "$(dirname "${BASH_SOURCE[0]}")/play.testbound.operations.sh"
# shellcheck source=/dev/null
source "$(dirname "${BASH_SOURCE[0]}")/play.snap.operations.sh"
# the bind line alone: which scope a live run takes (its own, -g<N> past strays,
#   -o<pid> beside crew runs) is a live fact, so the scope suffix and ' (shared)' are
#   cut here; the queues play snaps every overflow line byte for byte
#   an absent line already failed the claim above, and is never written as a snapshot
[[ -z "$grt_bind" ]] || play_snap_verify dir="$(dirname "${BASH_SOURCE[0]}")/prove.test-runs-keep-their-bound.snap" \
  name=git-repo-test-bind-line \
  actual="$(printf '%s\n' "$grt_bind" | testbound_preload_lines_masked tmp="$FIX" \
    | sed -E -e 's/ \(shared\)//' -e 's/-o<n>//' -e 's/-g[0-9]+//')" \
  || FAILED=$((FAILED + 1))

# escape — a door that sets NODE_OPTIONS itself; only the shim can rebind it
crew tag=escape cmd='NODE_OPTIONS=--max-old-space-size=512 node_modules/.bin/jest' >/dev/null
judge_bound tag=escape label='a jest whose caller set NODE_OPTIONS itself'

# .what = how many jest runs live in test.slice that are not this play's fixture
# .why  = a crew run on a slot takes it from this play: the next run here overflows,
#   and the least-run choice is the crew's to tilt. so which block a run takes is the
#   preload's to show only on slots this play alone fills
count_crew_runs() {
  local slice_cg procs pid n=0
  # the manager's own answer for where test.slice lives
  slice_cg="$(grove_provision_1_6_8_testbound_systemctl_user show test.slice -p ControlGroup --value 2>/dev/null)"
  [[ -n "$slice_cg" ]] || { echo 0; return 0; }
  for procs in "/sys/fs/cgroup$slice_cg"/*.scope/cgroup.procs; do
    [[ -r "$procs" ]] || continue
    while read -r pid; do
      [[ -n "$pid" ]] || continue
      # a pid can exit between the scope read and this one: silent, and skipped
      cat "/proc/$pid/cmdline" 2>/dev/null | tr '\0' ' ' | grep -Eq '(jest|jest-cli)/bin/jest(\.js)?( |$)|node_modules/\.bin/jest( |$)' || continue
      [[ "$(readlink "/proc/$pid/cwd" 2>/dev/null)" == "$FIX"* ]] && continue
      n=$((n + 1))
    done < <(cat "$procs" 2>/dev/null)
  done
  echo "$n"
}

# blocks + scope — two runs that stay a while, then --listTests beside them
# crews start runs at any second, so the count spans the window: before each run, and after
crew_runs_before_a="$(count_crew_runs)"
FIXTURE_STAY_MS=20000 crew tag=stayA cmd='node_modules/.bin/jest' >/dev/null &
BG_PIDS+=("$!")
sleep 3
crew_runs_before_b="$(count_crew_runs)"
FIXTURE_STAY_MS=12000 crew tag=stayB cmd='node_modules/.bin/jest' >/dev/null &
BG_PIDS+=("$!")
sleep 3
crew_runs_after_b="$(count_crew_runs)"
crew_runs_at_blocks="$(printf '%s\n' "$crew_runs_before_a" "$crew_runs_before_b" "$crew_runs_after_b" | sort -n | tail -n 1)"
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
# crews start runs at any second, so the count spans the whole window: before the
#   third, before the fourth, and after it. the largest of the three is the load
crew_runs_before_third="$(count_crew_runs)"
FIXTURE_STAY_MS=6000 crew tag=third cmd='node_modules/.bin/jest' >"$FIX/third.out" &
third_pid=$!
BG_PIDS+=("$third_pid")
sleep 2
crew_runs_before_fourth="$(count_crew_runs)"
fourth_start="$(date +%s)"
crew tag=fourth cmd='node_modules/.bin/jest' >"$FIX/fourth.out"
fourth_rc=$?
fourth_secs=$(( $(date +%s) - fourth_start ))
crew_runs_after_fourth="$(count_crew_runs)"
crew_runs_at_queue="$(printf '%s\n' "$crew_runs_before_third" "$crew_runs_before_fourth" "$crew_runs_after_fourth" | sort -n | tail -n 1)"
wait "$third_pid"; third_rc=$?
judge_bound tag=third label='a third run beside two'
judge_bound tag=fourth label='a fourth run beside three'
over_third="$(field tag=third expr=r.cgroup | grep -o 'test-slot[0-9]*-o[0-9-]*\.scope' | head -n 1)"
over_fourth="$(field tag=fourth expr=r.cgroup | grep -o 'test-slot[0-9]*-o[0-9-]*\.scope' | head -n 1)"
passed="$(cat "$FIX/third.out" "$FIX/fourth.out" | grep -c '1 passed')"
said_share="$(cat "$FIX/third.err" "$FIX/fourth.err" | grep -c 'every slot has a run')"
# with crew runs on the slots, a crew run can end mid-claim and free a slot, so a
#   run here may take it rather than overflow: the live claim is then that no run
#   waited and no test turned red; the private slots of the queues play ask the rest
started_clean=0
[[ "$third_rc" -eq 0 && "$fourth_rc" -eq 0 && "$passed" -eq 2 && "$fourth_secs" -lt 10 ]] && started_clean=1
if [[ "$started_clean" -eq 1 && "$crew_runs_at_queue" -gt 0 ]]; then
  claim_pass "a queue turned no test red beside $(as_crew_runs n="$crew_runs_at_queue"): the third and fourth started at once (fourth ${fourth_secs}s), exit 0, in ${over_third:-a freed slot} and ${over_fourth:-a freed slot}"
elif [[ "$started_clean" -eq 1 && -n "$over_third" && -n "$over_fourth" && "$said_share" -eq 2 ]]; then
  claim_pass "a queue turned no test red: the third and fourth runs started at once (fourth ${fourth_secs}s), exit 0, in $over_third and $over_fourth"
else
  claim_fail "a run beside two busy slots did not start at once and pass" \
    "third rc $third_rc · fourth rc $fourth_rc in ${fourth_secs}s · passed $passed of 2 · overflow scopes: ${over_third:-none} ${over_fourth:-none}" \
    "stderr: $(cat "$FIX/third.err" "$FIX/fourth.err" | head -n 3 | tr '\n' ' ')"
fi
cpus_third="$(field tag=third expr=r.cpus)"; cpus_fourth="$(field tag=fourth expr=r.cpus)"
if [[ "$crew_runs_at_queue" -gt 0 ]]; then
  echo "   ⏭️ skipped, not proven: the overflow spread — $(as_crew_runs n="$crew_runs_at_queue") on the slots set the least-run choice (third: ${cpus_third:-none} · fourth: ${cpus_fourth:-none})"
  echo "      ⇒ prove.testbound-queues-turn-no-test-red asks it on private slots"
  SKIPPED=$((SKIPPED + 1))
elif [[ -n "$cpus_third" && -n "$cpus_fourth" && "$cpus_third" != "$cpus_fourth" ]]; then
  claim_pass "the overflow spread: the third shared $cpus_third, the fourth shared $cpus_fourth"
else
  claim_fail "two overflow runs piled onto one slot" "third: ${cpus_third:-none} · fourth: ${cpus_fourth:-none}"
fi
for pid in "${BG_PIDS[@]}"; do wait "$pid" 2>/dev/null; done
BG_PIDS=()
judge_bound tag=stayA label='the first of two runs at once'
judge_bound tag=stayB label='the second of two runs at once'
cpus_a="$(field tag=stayA expr=r.cpus)"; cpus_b="$(field tag=stayB expr=r.cpus)"
if [[ "$crew_runs_at_blocks" -gt 0 ]]; then
  echo "   ⏭️ skipped, not proven: disjoint blocks — $(as_crew_runs n="$crew_runs_at_blocks") had a slot, so the second run overflowed (first: ${cpus_a:-none} · second: ${cpus_b:-none})"
  echo "      ⇒ prove.testbound-queues-turn-no-test-red asks it on private slots"
  SKIPPED=$((SKIPPED + 1))
elif [[ -n "$cpus_a" && -n "$cpus_b" && "$cpus_a" != "$cpus_b" ]]; then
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
# the wish's caps, as literal bytes: 12G high, 16G max. a test that read them from the
#   bundle would move with any edit to the bundle, and the wish's numbers would go unchecked
WISH_HIGH_B=12884901888
WISH_MAX_B=17179869184
if [[ "$props" == *"FragmentPath=$(grove_provision_1_6_8_testbound_unit_dir)/test.slice"* \
   && "$props" == *"MemoryHigh=$WISH_HIGH_B"* && "$props" == *"MemoryMax=$WISH_MAX_B"* ]]; then
  # systemd answers in its own order, so the quota is asked alone
  quota="$(timeout -k 2 10 systemctl --user show test.slice -p CPUQuotaPerSecUSec --value < /dev/null 2>/dev/null)"
  claim_pass "test.slice reads its unit · MemoryHigh=$WISH_HIGH_B (12G) · MemoryMax=$WISH_MAX_B (16G) · CPUQuotaPerSecUSec=${quota:-unread}"
else
  claim_fail "test.slice does not carry the wish's caps (MemoryHigh=$WISH_HIGH_B, MemoryMax=$WISH_MAX_B)" "${props:-the user manager did not answer within 10s}"
fi

# the green verify, snapped: the lines a human reads most, on a box whose bound is live
# shellcheck source=/dev/null
source "$BUNDLE/provision.verify.sh"
verify_said="$(GROVE_SRC="$REPO" grove_provision_1_6_8_testbound_provision_verify 2>&1)"; verify_rc=$?
if [[ "$verify_rc" -eq 0 ]]; then
  claim_pass "the verify on this live bound passes every claim (rc 0)"
  # the home dir and the box's systemd version differ per box; neither is the contract
  verify_masked="$(printf '%s\n' "${verify_said//"$HOME"/'~'}" | sed -E 's/systemd [0-9]+ takes/systemd <n> takes/')"
  play_snap_verify dir="$(dirname "${BASH_SOURCE[0]}")/prove.test-runs-keep-their-bound.snap" \
    name=verify-green actual="$verify_masked" || FAILED=$((FAILED + 1))
else
  claim_fail "the verify on this live bound read rc $verify_rc" "$verify_said"
fi

if [[ "$FAILED" -eq 0 && "$SKIPPED" -gt 0 ]]; then
  echo "🌲 every claim asked passed · ⏭️ $SKIPPED skipped, not proven — each is named above"
  exit 0
fi
if [[ "$FAILED" -eq 0 ]]; then
  echo "🌲 every claim passed"
  exit 0
fi
echo "💥 MalfunctionError: $FAILED claim(s) failed — each is named above"
exit 1
