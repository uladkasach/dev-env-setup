#!/usr/bin/env bash
######################################################################
# .what = wait for the next crew jest run to enter a test slot, then watch it
#         to its end: its worker count, its workers' cores, its cpu share, its
#         ram peak, and whether it ran on jest's default worker count
#
# .why  = the bound is proven on fixtures; a real crew suite shows what it does
#         to real work. a run is short (p50 1m), so it must be caught as it
#         starts, and sampled while it lives — its scope is gone at its exit
#
# usage:
#   rhx testbound.runs.watch                 # wait up to 30m for one run
#   rhx testbound.runs.watch --within 600    # wait up to 10m
#   rhx testbound.runs.watch --scope test-slot1   # only a run whose scope starts so
#   rhx testbound.runs.watch --cwd <dir>          # only a run started in that dir
#
# .how
#   - a run = a jest bin pid in a scope under test.slice, one the watch did not
#     see at its start, named for a slot of this box's own table; a scope of
#     another table (a play's) is skipped, unless --scope names it outright —
#     the one way a play watches its own
#   - at the catch: the run's door — whether its env had XDG_RUNTIME_DIR, and
#     the hops up to its first sshd ancestor (a session-less ssh run reads
#     `unset` with a number of hops)
#   - each second: the run's own pin, the scope's jest worker processes
#     (jest-worker processChild), their cores, the scope's cpu.stat and memory.peak
#   - default config = no --maxWorkers / -w / -i / --runInBand in its args, and
#     no `maxWorkers` in the config it loads (its -c file, else jest.config.*)
#
# guarantee:
#   - read-only; signals no process, writes naught
#   - exit 0 = a run watched to its end; 2 = no run started within the bound,
#     or no test.slice is active
######################################################################
set -uo pipefail

WITHIN=1800
SCOPE_PREFIX=""
CWD_WANTED=""
while [[ $# -gt 0 ]]; do
  case "$1" in
    # a valued flag with no value stops here, named, and the fix shows the value it takes
    --within) [[ $# -ge 2 ]] || { echo "✋ ConstraintError: --within needs a value" >&2
                echo "   fix: rhx testbound.runs.watch --within <seconds>" >&2; exit 2; } ;;&
    --scope) [[ $# -ge 2 ]] || { echo "✋ ConstraintError: --scope needs a value" >&2
               echo "   fix: rhx testbound.runs.watch --scope <scope prefix, e.g. test-slot1>" >&2; exit 2; } ;;&
    --cwd) [[ $# -ge 2 ]] || { echo "✋ ConstraintError: --cwd needs a value" >&2
             echo "   fix: rhx testbound.runs.watch --cwd <dir>" >&2; exit 2; } ;;&
    --within) [[ "$2" =~ ^[1-9][0-9]*$ ]] || { echo "✋ ConstraintError: --within takes a count of seconds, not '$2'" >&2
                echo "   fix: rhx testbound.runs.watch --within <seconds>" >&2; exit 2; }
              WITHIN="$2"; shift 2 ;;
    --scope) SCOPE_PREFIX="$2"; shift 2 ;;
    --cwd) CWD_WANTED="$(realpath -m -- "$2")"; shift 2 ;;
    --skill|--repo|--role) shift "$(( $# >= 2 ? 2 : 1 ))" ;;   # rhx passes these into every skill it runs
    # the header block alone: from the first rule line to the second
    --) shift ;;
    -h|--help) awk '/^#{10,}/ { n++; next } n == 1 { sub(/^# ?/, ""); print } n >= 2 { exit }' "${BASH_SOURCE[0]}"; exit 0 ;;
    *) echo "✋ ConstraintError: unknown argument '$1'" >&2
       echo "   see: rhx testbound.runs.watch --help" >&2; exit 2 ;;
  esac
done

# the bundle declares the bounded `systemctl --user`; the manager names the slice's cgroup
# shellcheck source=/dev/null
source "$(dirname "${BASH_SOURCE[0]}")/testbound.operations.sh"

# the user manager's own answer: where test.slice lives, from any shell (a shell
#   with no login session included) — never a path rebuilt from this process
slice_cg="$(grove_provision_1_6_8_testbound_systemctl_user show test.slice -p ControlGroup --value 2>/dev/null)"
SLICE_DIR="/sys/fs/cgroup$slice_cg"
if [[ -z "$slice_cg" || ! -d "$SLICE_DIR" ]]; then
  echo "✋ ConstraintError: no test.slice is active on this box — the user manager names no cgroup for it" >&2
  echo "   ⇒ either the bound is not applied here, or the manager did not answer" >&2
  echo "   fix: rhx grove.provision --what 1.6.8.testbound --mode apply" >&2
  exit 2
fi

# a pid can end between its list and this read; redirects apply left to right, so the
#   stderr redirect comes first, or bash says the absent file itself
is_jest_bin() { tr '\0' ' ' 2>/dev/null < "/proc/$1/cmdline" | grep -Eq '(jest|jest-cli)/bin/jest(\.js)?( |$)|node_modules/\.bin/jest( |$)'; }
is_jest_worker() { tr '\0' ' ' 2>/dev/null < "/proc/$1/cmdline" | grep -Eq 'jest-worker|processChild\.js'; }

# .what = whole seconds between two boot-clock reads; named args: since= until=
as_elapsed_s() {
  local since="" until="" arg
  for arg in "$@"; do
    case "$arg" in
      since=*) since="${arg#since=}" ;;
      until=*) until="${arg#until=}" ;;
    esac
  done
  awk -v a="$since" -v b="$until" 'BEGIN { printf "%.0f", b - a }'
}

# .what = cpu seconds between two scope usage reads, in microseconds; named args: from= to=
as_cpu_s() {
  local from="" to="" arg
  for arg in "$@"; do
    case "$arg" in
      from=*) from="${arg#from=}" ;;
      to=*) to="${arg#to=}" ;;
    esac
  done
  awk -v a="${from:-0}" -v b="${to:-0}" 'BEGIN { printf "%.1f", (b - a) / 1e6 }'
}

# .what = seconds since boot — monotonic, so a clock step cannot skew a wall time
get_one_uptime_s() { awk '{ print $1 }' /proc/uptime; }

# .what = the cpus a process may run on (`28-31`); named args: pid=
get_one_cpus_of_pid() { awk '/^Cpus_allowed_list:/ { print $2 }' "/proc/${1#pid=}/status" 2>/dev/null; }

# .what = whether a process started with XDG_RUNTIME_DIR in its env: `set` · `unset`
#         · `unread`; named args: pid=
# .why  = the sessionless fire came from runs with none; this names a run of that door
get_one_runtime_dir_said() {
  local environ="/proc/${1#pid=}/environ"
  [[ -r "$environ" ]] || { echo unread; return 0; }
  tr '\0' '\n' < "$environ" 2>/dev/null | grep -q '^XDG_RUNTIME_DIR=' && { echo set; return 0; }
  echo unset
}

# .what = the hops from a process up to its first sshd ancestor, or `none`; named args: pid=
get_one_sshd_hops() {
  local pid="${1#pid=}" hops=0 comm
  while [[ "$pid" -gt 1 ]]; do
    comm="$(cat "/proc/$pid/comm" 2>/dev/null)"
    [[ "$comm" == sshd || "$comm" == sshd-* ]] && { echo "$hops"; return 0; }
    pid="$(awk '/^PPid:/ { print $2 }' "/proc/$pid/status" 2>/dev/null)"; pid="${pid:-1}"
    hops=$((hops + 1))
  done
  echo none
}

# .what = a hop count to the first sshd ancestor, as prose; named args: hops=<n|none>
as_sshd_hops_said() {
  local hops="${1#hops=}"
  [[ -z "$hops" || "$hops" == none ]] && { echo "no sshd ancestor"; return 0; }
  [[ "$hops" == 1 ]] && { echo "sshd ancestor 1 hop up"; return 0; }
  echo "sshd ancestor $hops hops up"
}

# .what = the cpu microseconds a scope has used since it began; named args: dir=<scope dir>
get_one_scope_cpu_us() { awk '/^usage_usec/ { print $2 }' "${1#dir=}/cpu.stat" 2>/dev/null; }

# .what = the most ram a scope has used at once, in bytes (its current use on a
#         kernel with no memory.peak); named args: dir=<scope dir>
get_one_scope_ram_peak() { cat "${1#dir=}/memory.peak" 2>/dev/null || cat "${1#dir=}/memory.current" 2>/dev/null; }

# .what = the args a run asked of jest: its cmdline past jest's own entry; named args: pid=
get_one_jest_args() {
  tr '\0' ' ' 2>/dev/null < "/proc/${1#pid=}/cmdline" \
    | sed -E 's#^.*(jest|jest-cli)/bin/jest(\.js)?##; s#^.*node_modules/\.bin/jest##; s# +$##' | cut -c1-140
}

# .what = did this run take jest's default worker count? `yes`, or `no — <why>`;
#         named args: args=<its jest args> cwd=<its dir>
# .why  = a worker flag on its own cmdline, or `maxWorkers` in the config it loads
#   (its -c file, else jest.config.* in its cwd). never package.json as a whole:
#   its scripts name flags for runs other than this one
get_one_default_config() {
  local args="" cwd="" arg flag cfg cfg_files cfg_hit
  for arg in "$@"; do
    case "$arg" in
      args=*) args="${arg#args=}" ;;
      cwd=*) cwd="${arg#cwd=}" ;;
    esac
  done
  flag="$(grep -Eo -- '--maxWorkers[= ][^ ]+|(^| )-w[= ]?[^ ]+|--runInBand|(^| )-i( |$)' <<< "$args" | head -n 1)"
  cfg="$(grep -Eo -- '(-c|--config)[= ]+[^ ]+' <<< "$args" | head -n 1 | sed -E 's/^(-c|--config)[= ]+//')"
  if [[ -n "$cfg" ]]; then cfg_files=("$cwd/$cfg"); else cfg_files=("$cwd"/jest.config.*); fi
  cfg_hit="$(grep -l 'maxWorkers' "${cfg_files[@]}" 2>/dev/null | head -n 1)"
  [[ -n "$cfg_hit" ]] && { echo "no — $(basename "$cfg_hit") names maxWorkers"; return 0; }
  [[ -n "$flag" ]] && { echo "no — its cmdline sets ${flag# }"; return 0; }
  echo "yes"
}

# .what = whether a scope is named for a slot of this box's own table: the slot's
#         name, alone or with a `-g<N>` / `-o<pid>` suffix
# .why  = a crew run takes its scope from the box's table; a play brings a table of
#   its own, so its scopes match no slot here, with no name convention to keep in step
SLOTS_FILE="$(grove_provision_1_6_8_testbound_share_dir)/testbound.slots"
mapfile -t CREW_SLOTS < <(awk 'NF == 2 { print $1 }' "$SLOTS_FILE" 2>/dev/null)
# no table, no crew scope to name: a half-done apply, never "no run" — unless --scope
#   names the scope outright, as a play does with its own table
if [[ ${#CREW_SLOTS[@]} -eq 0 && -z "$SCOPE_PREFIX" ]]; then
  echo "✋ ConstraintError: $SLOTS_FILE is absent or names no slot, so no crew scope can be told apart" >&2
  echo "   ⇒ the bound is half-applied here; a watch would wait on runs it could never see" >&2
  echo "   fix: rhx grove.provision --what 1.6.8.testbound --mode apply" >&2
  exit 2
fi
is_crew_scope() {
  local slot
  for slot in "${CREW_SLOTS[@]}"; do
    [[ "$1" == "$slot" || "$1" == "$slot"-* ]] && return 0
  done
  return 1
}

# .what = every jest bin pid in a crew scope right now, as "pid scope"
get_all_runs() {
  local dir scope pid
  for dir in "$SLICE_DIR"/*.scope; do
    # a scope that collects between the glob and the read is silent and skipped
    [[ -r "$dir/cgroup.procs" ]] || continue
    scope="$(basename "$dir" .scope)"
    [[ -z "$SCOPE_PREFIX" ]] && ! is_crew_scope "$scope" && continue
    [[ -n "$SCOPE_PREFIX" && "$scope" != "$SCOPE_PREFIX"* ]] && continue
    while read -r pid; do
      [[ -n "$pid" ]] && is_jest_bin "$pid" || continue
      [[ -n "$CWD_WANTED" && "$(readlink "/proc/$pid/cwd" 2>/dev/null)" != "$CWD_WANTED" ]] && continue
      echo "$pid $scope"
    done < <(cat "$dir/cgroup.procs" 2>/dev/null)
  done
}

# the runs alive at the start are not the next run
declare -A seen=()
while read -r pid _; do [[ -n "$pid" ]] && seen[$pid]=1; done < <(get_all_runs)

# the filters a caller set, said once: a filter that matches no run must read as the filter, never as an idle box
filters=()
[[ -n "$SCOPE_PREFIX" ]] && filters+=("scope $SCOPE_PREFIX*")
[[ -n "$CWD_WANTED" ]] && filters+=("cwd $CWD_WANTED")
filters_said="$(IFS='|'; printf '%s' "${filters[*]}")"
filters_said="${filters_said//|/ · }"

echo "🐢 lets watch the next run..."
echo ""
echo "🐚 testbound.runs.watch"
echo "   ├─ slice: $SLICE_DIR"
[[ -n "$filters_said" ]] && echo "   ├─ only a run with: $filters_said"
echo "   ├─ runs alive at start, skipped: ${#seen[@]}"

# wait for the next run
# the deadline reads the boot clock: a wall-clock step never stretches nor cuts the wait
start_s="$(get_one_uptime_s)"
deadline=$(( ${start_s%.*} + WITHIN ))
run_pid=""; run_scope=""
while [[ -z "$run_pid" ]]; do
  now_s="$(get_one_uptime_s)"
  if [[ "${now_s%.*}" -ge "$deadline" ]]; then
    if [[ -n "$filters_said" ]]; then
      echo "   └─ ✋ ConstraintError: no crew jest run with $filters_said entered test.slice within ${WITHIN}s"
      echo "      ⇒ a run outside the filter is not counted; a typo in it reads the same as an idle box"
      echo "      read why: rhx testbound.slots.get"
      echo "      fix: rhx testbound.runs.watch --within <more seconds>, with the filter checked or dropped"
      exit 2
    fi
    echo "   └─ ✋ ConstraintError: no crew jest run entered test.slice within ${WITHIN}s"
    echo "      ⇒ the watch saw naught to read; start a crew suite, then watch again"
    echo "      fix: rhx testbound.runs.watch --within <more seconds>"
    exit 2
  fi
  while read -r pid scope; do
    [[ -n "$pid" && -z "${seen[$pid]:-}" ]] && { run_pid="$pid"; run_scope="$scope"; break; }
  done < <(get_all_runs)
  [[ -z "$run_pid" ]] && sleep 1
done

scope_dir="$SLICE_DIR/$run_scope.scope"
cwd="$(readlink "/proc/$run_pid/cwd" 2>/dev/null)"
run_args="$(get_one_jest_args pid="$run_pid")"
# ⚠️ the preload joins the scope, then asks the slice's cap, then pins: a run caught
#    in that gap reads every core. so the pin is re-read each sample, and said last
pin="$(get_one_cpus_of_pid pid="$run_pid")"
default="$(get_one_default_config args="$run_args" cwd="$cwd")"

echo "   ├─ run: pid $run_pid · $run_scope"
echo "   ├─ door: XDG_RUNTIME_DIR $(get_one_runtime_dir_said pid="$run_pid") · $(as_sshd_hops_said hops="$(get_one_sshd_hops pid="$run_pid")")"
echo "   ├─ cwd: ${cwd/#$HOME/~}"
echo "   ├─ jest args:${run_args:- (none)}"
echo "   ├─ default worker count: $default"

# watch it to its end, from its first sight
born_s="$(get_one_uptime_s)"
cpu0="$(get_one_scope_cpu_us dir="$scope_dir")"
cpu_last="$cpu0"; workers_max=0; worker_pins=""; mem_peak=0; pin_reads=1
# while the pid lives AND is still a jest bin: a pid the kernel reuses is not this run
while [[ -d "/proc/$run_pid" ]] && is_jest_bin "$run_pid"; do
  p="$(get_one_cpus_of_pid pid="$run_pid")"; [[ -n "$p" ]] && { pin="$p"; pin_reads=$((pin_reads + 1)); }
  workers=0; pins=()
  while read -r pid; do
    [[ -n "$pid" ]] && is_jest_worker "$pid" || continue
    workers=$((workers + 1))
    pins+=("$(get_one_cpus_of_pid pid="$pid")")
  done < <(cat "$scope_dir/cgroup.procs" 2>/dev/null)
  # the most workers seen at once, and the distinct cores they ran on then
  [[ "$workers" -gt "$workers_max" ]] && { workers_max="$workers"; worker_pins="$(printf '%s\n' "${pins[@]}" | sort -u | paste -sd ' ' -)"; }
  c="$(get_one_scope_cpu_us dir="$scope_dir")"; [[ -n "$c" ]] && cpu_last="$c"
  m="$(get_one_scope_ram_peak dir="$scope_dir")"; [[ -n "$m" && "$m" -gt "$mem_peak" ]] && mem_peak="$m"
  sleep 1
done
end_s="$(get_one_uptime_s)"

wall="$(as_elapsed_s since="$born_s" until="$end_s")"
cpu_s="$(as_cpu_s from="$cpu0" to="$cpu_last")"
ncores="$(testbound_cpu_count cpus="$pin")"
share="$(testbound_cpu_share cpu_s="$cpu_s" wall="$wall" ncores="$ncores")"

# a run that ended before a second read was seen only at its start, maybe before its pin
pin_said="${pin:-unread}"; [[ "$pin_reads" -le 2 ]] && pin_said="${pin:-unread} (read only at its start; a pin set after it is not seen)"
echo "   ├─ pin, last seen: $pin_said"
echo "   ├─ workers, most in one 1s sample: $workers_max · worker cores: ${worker_pins:-none seen}"
echo "   ├─ cpu: ${cpu_s}s over ${wall}s · $share"
echo "   └─ ram peak of its scope: $(( mem_peak / 1048576 ))M"
