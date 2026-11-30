#!/usr/bin/env bash
######################################################################
# .what = prove `grove.sshd.capacity.apply` sends the apply only where no file
#         but this repo's drop-in declares MaxSessions or MaxStartups
#
# .why  = the go for the live apply is bound to that gate. a gate that passed on
#         a foreign declarer would land a drop-in a later Match block overrides;
#         a gate that passed on an unread dir would judge files it never saw
#
# .the claims
#   no declarer → apply · ours alone → apply · a foreign declarer → no apply ·
#   a foreign declarer beside ours → no apply · an unread dir → no apply ·
#   a plan that never reached the bundle → no apply · plan mode → never an apply ·
#   a failed apply → its exit · --mode with no value → refused · --help
#
# guarantee:
#   - HERMETIC. a copy of the skill and the real 2.10.sshd operations run in a
#     fixture checkout whose driver is a stub that logs each apply; the sshd dir
#     is a mktemp dir. no sshd, no sudo, no network
######################################################################

set -uo pipefail

HERE="$(cd "$(dirname "${BASH_SOURCE[0]}")/../.." && pwd)"
SKILL="$HERE/.agent/repo=.this/role=any/skills/grove.sshd.capacity.apply.sh"
BUNDLE="$HERE/src/grove.provision/2.shell/2.10.sshd"
[[ -r "$SKILL" && -r "$BUNDLE/_.sh" ]] || { echo "✋ ConstraintError: the subject is absent: $SKILL" >&2; exit 2; }

fixture="$(mktemp -d)" || { echo "💥 MalfunctionError: could not make a temp dir" >&2; exit 1; }
trap 'rm -rf "$fixture"' EXIT

repo="$fixture/repo"
mkdir -p "$repo/.agent/repo=.this/role=any/skills" "$repo/src/grove.provision/2.shell/2.10.sshd"
cp "$SKILL" "$repo/.agent/repo=.this/role=any/skills/grove.sshd.capacity.apply.sh"
cp "$BUNDLE/_.sh" "$BUNDLE/configure.verify.sh" "$repo/src/grove.provision/2.shell/2.10.sshd/"
# the stub driver: a plan names the bundle's verify (unless told not to); an apply logs itself
printf '%s\n' '#!/usr/bin/env bash' \
  'mode="${*: -1}"' \
  'if [[ "$mode" == apply ]]; then echo applied >> "$STUB_LOG"; echo "stub: the apply ran"; exit "${STUB_APPLY_RC:-0}"; fi' \
  '[[ "${STUB_PLAN:-bundle}" == bundle ]] && echo "├─ 2.10.sshd.configure.verify"' \
  'echo "stub: the plan ran"' \
  'exit "${STUB_PLAN_RC:-1}"' > "$repo/src/grove.provision._.sh"

failed=0
transcript=""
echo "🌲 prove.sshd-capacity-apply-gates-on-one-declarer"

# .what = a fresh sshd dir for one claim; each arg is `file=line`, the file under sshd_config.d
# .why  = `sshd_config` is the main file; `none` omits it, so the declarer read faults
sshd_dir_of() {
  local dir="$fixture/ssh.$1" pair; shift
  mkdir -p "$dir/sshd_config.d"
  for pair in "$@"; do
    [[ "$pair" == none ]] && continue
    printf '%s\n' "${pair#*=}" >> "$dir/sshd_config.d/${pair%%=*}"
  done
  [[ " $* " == *" none "* ]] || echo "Include /etc/ssh/sshd_config.d/*.conf" > "$dir/sshd_config"
  printf '%s' "$dir"
}

# .what = mask the fixture path, so the snapshot is stable across runs
as_snappable() { local text=""; text="$1"; printf '%s\n' "${text//$fixture/<fixture>}"; }

# .what = one claim, by name: label · want (exit) · contains (text) · applied (yes|no) · dir · env · then `--` and args
claim() {
  local label="" want="" contains="" applied="" dir="" env="" pair out rc log got
  while [[ $# -gt 0 && "$1" != "--" ]]; do
    pair="$1"; shift
    case "$pair" in
      label=*) label="${pair#label=}" ;;
      want=*) want="${pair#want=}" ;;
      contains=*) contains="${pair#contains=}" ;;
      applied=*) applied="${pair#applied=}" ;;
      dir=*) dir="${pair#dir=}" ;;
      env=*) env="${pair#env=}" ;;
      *) echo "   💥 MalfunctionError: claim takes no input '${pair%%=*}'" >&2; failed=1; return 1 ;;
    esac
  done
  shift
  log="$fixture/apply.$RANDOM.log"
  out="$(env STUB_LOG="$log" GROVE_SSHD_DIR="$dir" $env timeout -k 5 20 \
    bash "$repo/.agent/repo=.this/role=any/skills/grove.sshd.capacity.apply.sh" "$@" 2>&1)" && rc=0 || rc=$?
  got=no; [[ -s "$log" ]] && got=yes
  out="$(as_snappable "$out")"
  transcript+=$'\n'"## $label"$'\n'"rc=$rc applied=$got"$'\n'"$out"$'\n'
  if [[ "$rc" -eq "$want" && "$got" == "$applied" && "$out" == *"$contains"* ]]; then
    echo "   • $label → rc=$rc applied=$got ✔"
    return 0
  fi
  echo "   💥 MalfunctionError: $label → rc=$rc applied=$got (want $want, $applied); wanted text: $contains" >&2
  printf '%s\n' "$out" | sed 's/^/      │ /' >&2
  failed=1
}

ours='00-grove-capacity.conf=MaxSessions 64'
theirs='50-other.conf=MaxSessions 16'

claim label="no declarer → the gate passes, the apply runs" want=0 applied=yes \
  contains="✔ gate: no file but this repo's drop-in declares" dir="$(sshd_dir_of a)" -- --mode apply
claim label="ours alone → the gate passes, the apply runs" want=0 applied=yes \
  contains="✔ gate" dir="$(sshd_dir_of b "$ours")" -- --mode apply
claim label="a foreign declarer → no apply, the line named" want=2 applied=no \
  contains="50-other.conf:1   MaxSessions 16" dir="$(sshd_dir_of c "$theirs")" -- --mode apply
claim label="a foreign declarer beside ours → no apply" want=2 applied=no \
  contains="✋ gate: another file declares a cap" dir="$(sshd_dir_of d "$ours" "$theirs")" -- --mode apply
claim label="a foreign MaxStartups alone → no apply" want=2 applied=no \
  contains="MaxStartups 10:30:100" dir="$(sshd_dir_of e '50-other.conf=MaxStartups 10:30:100')" -- --mode apply
claim label="an unread dir → no apply" want=2 applied=no \
  contains="could not be read, so the declarers are unknown" dir="$(sshd_dir_of f none)" -- --mode apply
claim label="a plan that never reached the bundle → no apply" want=2 applied=no \
  contains="the plan never reached 2.10.sshd" dir="$(sshd_dir_of g)" env="STUB_PLAN=other" -- --mode apply
claim label="plan mode, a clean gate → no apply, the plan's exit" want=1 applied=no \
  contains="plan mode: no write. the plan exited 1; the gate exited 0" dir="$(sshd_dir_of h)" -- --mode plan
claim label="no --mode → plan mode" want=1 applied=no contains="--mode plan" dir="$(sshd_dir_of i)" --
claim label="a failed apply → its exit" want=1 applied=yes \
  contains="the apply exited 1" dir="$(sshd_dir_of j)" env="STUB_APPLY_RC=1" -- --mode apply
claim label="--mode with no value → refused" want=2 applied=no contains="--mode takes plan or apply" dir="$(sshd_dir_of k)" -- --mode
claim label="--help → usage, an example" want=0 applied=no contains="example: bash" dir="$(sshd_dir_of l)" -- --help

# the bite: cut the gate call, and a foreign declarer gets the apply — so the gate is what stops it
gate_call='grove_sshd_capacity_gate plan="$plan" sshd_dir="$SSHD_DIR" live="$LIVE"; gate_rc=$?'
body="$(<"$SKILL")"
[[ "$body" == *"$gate_call"* ]] || { echo "   💥 MalfunctionError: the bite cannot find the gate call" >&2; failed=1; }
printf '%s\n' "${body/"$gate_call"/gate_rc=0}" > "$repo/.agent/repo=.this/role=any/skills/grove.sshd.capacity.apply.sh"
claim label="the bite: gate cut → a foreign declarer gets the apply" want=0 applied=yes \
  contains="stub: the apply ran" dir="$(sshd_dir_of m "$theirs")" -- --mode apply

# shellcheck source=/dev/null
source "$HERE/.play/permanent/play.snap.operations.sh"
play_snap_verify dir="$HERE/.play/permanent/prove.sshd-capacity-apply-gates-on-one-declarer.snap" name=transcript actual="$transcript" \
  || failed=1

[[ "$failed" -eq 0 ]] && echo "🌲 all claims passed ✔"
exit "$failed"
