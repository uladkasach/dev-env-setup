#!/usr/bin/env bash
######################################################################
# .what = read each testbound slot: every live scope on its cores, each one's
#         status and use, and the processes in it
#
# .why  = a slot runs its jest in one of a family of scopes: its own name, a
#         -g<N> taken past strays, or an -o<pid> overflow that shares its cores.
#         when a run lands where it was not expected, the question is always the
#         same: which scopes live on these cores, and who is inside each?
#
# usage:
#   rhx testbound.slots.get
#
# options:
#   --help, -h   show usage and exit
#
# guarantee:
#   - read-only; asks the user manager, stops no unit, signals no process
#   - every ask of the manager is bounded at 10s; a manager that does not
#     answer is said, never read as a free slot
#   - exit 0 = answered; 1 = the manager did not answer; 2 = bad args or no
#     slot table on this box
######################################################################
set -uo pipefail

while [[ $# -gt 0 ]]; do
  case "$1" in
    --skill|--repo|--role) shift "$(( $# >= 2 ? 2 : 1 ))" ;;   # rhx passes these into every skill it runs
    # the header block alone: from the first rule line to the second
    --) shift ;;
    -h|--help) awk '/^#{10,}/ { n++; next } n == 1 { sub(/^# ?/, ""); print } n >= 2 { exit }' "${BASH_SOURCE[0]}"; exit 0 ;;
    *) echo "✋ ConstraintError: unknown argument '$1'" >&2
       echo "   see: rhx testbound.slots.get --help" >&2; exit 2 ;;
  esac
done

# the bundle declares the share dir and the bounded `systemctl --user`; read both from it
# shellcheck source=/dev/null
source "$(dirname "${BASH_SOURCE[0]}")/testbound.operations.sh"
systemctl_user() { grove_provision_1_6_8_testbound_systemctl_user "$@"; }

# a mute manager would read as "no scope lives" on every slot, which is a lie
if ! systemctl_user show-environment > /dev/null 2>&1; then
  echo "💥 MalfunctionError: the user manager does not answer, so no slot can be read" >&2
  echo "   ⇒ a shell with no login session carries no XDG_RUNTIME_DIR; the bus is at /run/user/$(id -u)/bus" >&2
  echo "   read why: rhx machine.journal.read --scope system --unit user@$(id -u).service --since today" >&2
  exit 1
fi

SLOTS_FILE="$(grove_provision_1_6_8_testbound_share_dir)/testbound.slots"
if [[ ! -r "$SLOTS_FILE" ]]; then
  echo "✋ ConstraintError: $SLOTS_FILE is absent — this box carries no test bound" >&2
  echo "   fix: rhx grove.provision --what 1.6.8.testbound --mode apply" >&2
  exit 2
fi

# .what = one value of a `systemctl show` answer; named args: key= text=<the answer>
get_one_unit_value() {
  local key="" text="" arg
  for arg in "$@"; do
    case "$arg" in
      key=*) key="${arg#key=}" ;;
      text=*) text="${arg#text=}" ;;
    esac
  done
  awk -v k="$key" 'index($0, k "=") == 1 { print substr($0, length(k) + 2); exit }' <<< "$text"
}

# .what = one field of a process's `/proc/<pid>/status` (`PPid`, `Cpus_allowed_list`);
#         named args: pid= field=
get_one_pid_status() {
  local pid="" field="" arg
  for arg in "$@"; do
    case "$arg" in
      pid=*) pid="${arg#pid=}" ;;
      field=*) field="${arg#field=}" ;;
    esac
  done
  awk -v f="$field:" '$1 == f { print $2; exit }' "/proc/$pid/status" 2>/dev/null
}

# .what = a process's cmdline as one line, cut to 90 chars; named args: pid=
# ⚠️ an arg may carry newlines (an ssh handed a whole remote command body), and
#    `cut` cuts per line, so each newline becomes a space before the cut
get_one_pid_cmd() {
  local cmd
  cmd="$(tr '\0\n' '  ' 2>/dev/null < "/proc/${1#pid=}/cmdline" | cut -c1-90)"
  printf '%s' "${cmd% }"
}

# .what = the share of one cpu a scope averaged over its age, or `n/a` in its
#         first second; named args: cg_dir= age_s=
get_one_scope_share() {
  local cg_dir="" age_s="" arg usage_us
  for arg in "$@"; do
    case "$arg" in
      cg_dir=*) cg_dir="${arg#cg_dir=}" ;;
      age_s=*) age_s="${arg#age_s=}" ;;
    esac
  done
  [[ "$age_s" -gt 0 ]] || { echo "n/a"; return 0; }
  usage_us="$(awk '/^usage_usec/ { print $2 }' "$cg_dir/cpu.stat")"
  awk -v u="$usage_us" -v a="$age_s" 'BEGIN { printf "%.0f%% of one cpu", u / 1e6 / a * 100 }'
}

# .what = seconds since a scope began, by the monotonic clock; named args: scope=
get_one_scope_age_s() {
  local born_us now_us
  born_us="$(systemctl_user show "${1#scope=}.scope" -p ActiveEnterTimestampMonotonic --value 2>/dev/null)"
  now_us="$(awk '{ printf "%d", $1 * 1000000 }' /proc/uptime)"
  echo $(( (now_us - ${born_us:-$now_us}) / 1000000 ))
}

# .what = say one scope: its unit, its use, and every process inside;
#         named args: scope=<name> pad=<indent>
say_scope() {
  local scope="" pad="" arg props active sub result cg cg_dir age_s mem_mb share procs pid j plast pglyph cmd ppid aff
  for arg in "$@"; do
    case "$arg" in
      scope=*) scope="${arg#scope=}" ;;
      pad=*) pad="${arg#pad=}" ;;
    esac
  done
  props="$(systemctl_user show "$scope.scope" -p ActiveState -p SubState -p ControlGroup -p Result 2>/dev/null)"
  active="$(get_one_unit_value key=ActiveState text="$props")"
  sub="$(get_one_unit_value key=SubState text="$props")"
  result="$(get_one_unit_value key=Result text="$props")"
  cg="$(get_one_unit_value key=ControlGroup text="$props")"
  echo "$pad├─ unit: active=$active · sub=$sub · result=${result:-none}"
  cg_dir="/sys/fs/cgroup$cg"
  if [[ -n "$cg" && -r "$cg_dir/cpu.stat" ]]; then
    age_s="$(get_one_scope_age_s scope="$scope")"
    share="$(get_one_scope_share cg_dir="$cg_dir" age_s="$age_s")"
    mem_mb=$(( $(cat "$cg_dir/memory.current" 2>/dev/null || echo 0) / 1048576 ))
    echo "$pad├─ use: age ${age_s}s · cpu ${share} on average · ram ${mem_mb}M"
  fi
  procs=""
  [[ -n "$cg" && -r "$cg_dir/cgroup.procs" ]] && procs="$(cat "$cg_dir/cgroup.procs")"
  if [[ -z "$procs" ]]; then
    echo "$pad└─ processes: none"
    return
  fi
  echo "$pad└─ processes"
  mapfile -t pids <<< "$procs"
  plast=$(( ${#pids[@]} - 1 ))
  for j in "${!pids[@]}"; do
    pid="${pids[$j]}"
    pglyph="├─"; [[ "$j" -eq "$plast" ]] && pglyph="└─"
    cmd="$(get_one_pid_cmd pid="$pid")"
    ppid="$(get_one_pid_status pid="$pid" field=PPid)"
    aff="$(get_one_pid_status pid="$pid" field=Cpus_allowed_list)"
    echo "$pad   $pglyph pid $pid · ppid ${ppid:-?} · cpus ${aff:-?} · ${cmd:-exited}"
  done
}

echo "🐢 lets read the slots..."
echo ""
echo "🐚 testbound.slots.get"
echo "   ├─ table: $SLOTS_FILE"
mapfile -t lines < <(grep -v '^\s*$' "$SLOTS_FILE")
last=$(( ${#lines[@]} - 1 ))
for i in "${!lines[@]}"; do
  read -r name cpus <<< "${lines[$i]}"
  glyph="├─"; pad="│  "
  [[ "$i" -eq "$last" ]] && { glyph="└─"; pad="   "; }
  echo "   $glyph $name · cores $cpus"
  # every live scope of this slot: its own name, -g<N>, -o<pid>
  mapfile -t scopes < <(systemctl_user list-units --all --plain --no-legend \
    "$name.scope" "$name-g*.scope" "$name-o*.scope" 2>/dev/null | awk '{ sub(/\.scope$/, "", $1); print $1 }')
  if [[ ${#scopes[@]} -eq 0 || -z "${scopes[0]}" ]]; then
    echo "   $pad└─ free: no scope lives on these cores"
    continue
  fi
  slast=$(( ${#scopes[@]} - 1 ))
  for k in "${!scopes[@]}"; do
    sglyph="├─"; spad="│  "
    [[ "$k" -eq "$slast" ]] && { sglyph="└─"; spad="   "; }
    echo "   $pad$sglyph ${scopes[$k]}"
    say_scope scope="${scopes[$k]}" pad="   $pad$spad"
  done
done
