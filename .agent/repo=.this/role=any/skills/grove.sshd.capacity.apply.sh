#!/usr/bin/env bash
######################################################################
# .what = on a grove's ground seat: plan the 2.10.sshd bundle, then apply
#         it only when no other file declares MaxSessions or MaxStartups
#
# .why  = the live apply is a box config write, and its go is bound to an
#         order: the plan first, the apply only where this repo's drop-in is
#         the one declarer. this skill is that order, so a sender runs one
#         line and no human reads the plan to decide
#
# usage (on the box, from a fresh clone of the branch):
#   bash <clone>/.agent/repo=.this/role=any/skills/grove.sshd.capacity.apply.sh --mode plan
#   bash <clone>/.agent/repo=.this/role=any/skills/grove.sshd.capacity.apply.sh --mode apply
#
# the gate, before any apply:
#   1. the plan ran this checkout's 2.10.sshd bundle (its verify spoke)
#   2. every file under sshd_config.d and sshd_config was read
#   3. no line in them, outside this repo's drop-in, declares either key
#   - the read is the bundle's own (grove_provision_2_10_sshd_declarers), so
#     the plan's claim 3 and this gate cannot disagree
#
# .why the driver is named by path
#   - carve-out 3: this runs on a grove, whose rhx resolves no repo skill
#
# exit:
#   0 = the plan passed (plan) · the apply passed (apply)
#   1 = the plan's verify failed (plan) · the apply failed (apply)
#   2 = refused: a bad flag, or the gate stopped the apply (no write)
######################################################################
set -uo pipefail

ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")/../../../.." && pwd)"
DRIVER="$ROOT/src/grove.provision._.sh"
BUNDLE="$ROOT/src/grove.provision/2.shell/2.10.sshd"
MODE="plan"

while [[ $# -gt 0 ]]; do
  case "$1" in
    --mode)
      [[ "${2:-}" == plan || "${2:-}" == apply ]] || {
        echo "✋ ConstraintError: --mode takes plan or apply" >&2
        echo "   fix: --mode plan, or --mode apply" >&2
        exit 2
      }
      MODE="$2"; shift 2 ;;
    # rhx passes its own address of the skill; it is not an input of this one
    --repo|--role|--skill)
      [[ $# -ge 2 ]] || { echo "✋ ConstraintError: $1 needs a value" >&2; echo "   fix: --help" >&2; exit 2; }
      shift 2 ;;
    --help|-h)
      echo "grove.sshd.capacity.apply — plan 2.10.sshd, then apply it only where no other file declares the caps"
      echo "  usage:   bash <clone>/.agent/repo=.this/role=any/skills/grove.sshd.capacity.apply.sh [--mode plan|apply]"
      echo "  inputs:  --mode plan (default: plan + the gate's verdict, no write) · apply (plan, gate, apply)"
      echo "  example: bash \$d/.agent/repo=.this/role=any/skills/grove.sshd.capacity.apply.sh --mode apply"
      exit 0 ;;
    *)
      echo "✋ ConstraintError: unknown input '$1'" >&2
      echo "   fix: bash $0 --help" >&2
      exit 2 ;;
  esac
done

if [[ ! -f "$DRIVER" || ! -f "$BUNDLE/_.sh" || ! -f "$BUNDLE/configure.verify.sh" ]]; then
  echo "💥 MalfunctionError: this checkout lacks the 2.10.sshd bundle" >&2
  echo "   ⇒ expected: $BUNDLE" >&2
  echo "   fix: clone the branch that carries it, then re-run from that clone" >&2
  exit 1
fi

# shellcheck source=/dev/null
source "$BUNDLE/_.sh"
# shellcheck source=/dev/null
source "$BUNDLE/configure.verify.sh"

# .what = true when the plan's output shows this bundle's verify ran
# .why  = a plan that never reached 2.10.sshd says naught about its declarers
grove_sshd_capacity_is_plan_of_the_bundle() {
  local plan=""
  grove_provision_2_10_sshd_args "$@" || return 1
  [[ "$plan" == *"2.10.sshd.configure.verify"* ]]
}

# .what = the gate: the plan ran the bundle, every file was read, no other declarer
# .why  = the apply is sent only where this repo's drop-in is the one declarer
grove_sshd_capacity_gate() {
  local plan="" sshd_dir="" live="" declarers foreign
  grove_provision_2_10_sshd_args "$@" || return 1

  if ! grove_sshd_capacity_is_plan_of_the_bundle plan="$plan"; then
    echo "   ✋ gate: the plan never reached 2.10.sshd, so it says naught of the declarers"
    return 2
  fi

  if ! declarers="$(grove_provision_2_10_sshd_declarers sshd_dir="$sshd_dir")"; then
    echo "   ✋ gate: a file under $sshd_dir could not be read, so the declarers are unknown"
    printf '      %s\n' "$declarers"
    return 2
  fi

  foreign="$(grove_provision_2_10_sshd_get_foreign_declarers declarers="$declarers" live="$live")"
  if [[ -n "$foreign" ]]; then
    echo "   ✋ gate: another file declares a cap, so this repo's drop-in would not be the one declarer"
    printf '      %s\n' "$foreign"
    echo "      fix: remove the line at its owner, then re-run"
    return 2
  fi

  echo "   ✔ gate: no file but this repo's drop-in declares MaxSessions or MaxStartups"
  return 0
}

SSHD_DIR="${GROVE_SSHD_DIR:-/etc/ssh}"
LIVE="$SSHD_DIR/sshd_config.d/00-grove-capacity.conf"

echo "🐢 heres the wave..."
echo ""
echo "🐚 grove.sshd.capacity.apply --mode $MODE"
echo "   ├─ checkout: $ROOT"
echo "   └─ 1. the plan"
plan="$(bash "$DRIVER" --what 2.10.sshd --mode plan </dev/null 2>&1)"; plan_rc=$?
printf '%s\n' "$plan"
echo ""
echo "🐚 2. the gate"
grove_sshd_capacity_gate plan="$plan" sshd_dir="$SSHD_DIR" live="$LIVE"; gate_rc=$?

if [[ "$MODE" == plan ]]; then
  echo ""
  echo "🌊 plan mode: no write. the plan exited $plan_rc; the gate exited $gate_rc"
  exit "$plan_rc"
fi

if [[ "$gate_rc" -ne 0 ]]; then
  echo ""
  echo "✋ ConstraintError: the gate stopped the apply; no file was written" >&2
  echo "   fix: read the gate above, fix at its owner, then re-run" >&2
  exit 2
fi

echo ""
echo "🐚 3. the apply"
bash "$DRIVER" --what 2.10.sshd --mode apply </dev/null 2>&1; apply_rc=$?
echo ""
echo "🌊 the apply exited $apply_rc"
exit "$apply_rc"
