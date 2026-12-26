#!/usr/bin/env bash
######################################################################
# .what = prove `git.grove.sshd.caps` sends the bundle's plan to a grove's GROUND
#         seat, reads this box through the forwarder when no grove is named, and
#         refuses every call it cannot route
#
# .why  = only the ground seat can run `sshd -T`, so a read routed to the camper
#         seat would report 🌙 where the director asked for a verdict. a grove's `rhx`
#         resolves no repo skill, so the send must name the driver by path. and a bare
#         `--grove` that fell through to "read this box" would answer for the wrong box
#
# .the claims — every output a caller can reach
#   --help · an unknown flag · a valueless --skill · a --skill with its value ·
#   --grove with no name · an unregistered grove · no ground seat ·
#   a registered grove (both forms) · no grove named
#
# guarantee:
#   - HERMETIC. a copy of the skill runs beside stub `git.grove.send.sh` and
#     `grove.provision.sh` that print their args; the forest is a mktemp dir.
#     no ssh, no network
######################################################################

set -uo pipefail

HERE="$(cd "$(dirname "${BASH_SOURCE[0]}")/../.." && pwd)"
SKILL="$HERE/.agent/repo=.this/role=any/skills/git.grove.sshd.caps.sh"
[[ -r "$SKILL" ]] || { echo "✋ ConstraintError: the subject is absent: $SKILL" >&2; exit 2; }

fixture="$(mktemp -d)" || { echo "💥 MalfunctionError: could not make a temp dir" >&2; exit 1; }
trap 'rm -rf "$fixture"' EXIT

mkdir -p "$fixture/skills" "$fixture/forest/groves"
cp "$SKILL" "$fixture/skills/git.grove.sshd.caps.sh"
# the stub names itself, so a path form in its payload reads as a send (carve-out 3)
printf '%s\n' '#!/usr/bin/env bash' 'echo "git.grove.send $*"' > "$fixture/skills/git.grove.send.sh"
printf '%s\n' '#!/usr/bin/env bash' 'echo "provision: $*"' > "$fixture/skills/grove.provision.sh"
echo '{}' > "$fixture/forest/groves/grove-a.json"
echo '{}' > "$fixture/forest/groves/grove-a.ground.json"
echo '{}' > "$fixture/forest/groves/grove-b.json"

failed=0
transcript=""
echo "🌲 prove.sshd-caps-reads-through-the-ground-seat"

caps() { GIT_FOREST_DIR="$fixture/forest" timeout -k 5 10 bash "$fixture/skills/git.grove.sshd.caps.sh" "$@" 2>&1; }

# .what = one claim, by name: label · want (exit) · contains (text) · then `--` and the skill's args
claim() {
  local label="" want="" contains="" pair out rc
  while [[ $# -gt 0 && "$1" != "--" ]]; do
    pair="$1"; shift
    case "$pair" in
      label=*) label="${pair#label=}" ;;
      want=*) want="${pair#want=}" ;;
      contains=*) contains="${pair#contains=}" ;;
      *) echo "   💥 MalfunctionError: claim takes no input '${pair%%=*}'" >&2; failed=1; return 1 ;;
    esac
  done
  shift
  out="$(caps "$@")" && rc=0 || rc=$?
  transcript+=$'\n'"## $label"$'\n'"rc=$rc"$'\n'"$out"$'\n'
  if [[ "$rc" -eq "$want" && "$out" == *"$contains"* ]]; then
    echo "   • $label → rc=$rc ✔"
    return 0
  fi
  echo "   💥 MalfunctionError: $label → rc=$rc (want $want); wanted text: $contains" >&2
  printf '%s\n' "$out" | sed 's/^/      │ /' >&2
  failed=1
}

claim label="--help → usage, every form, an example" want=0 contains="rhx git.grove.sshd.caps <grove>" -- --help
claim label="an unknown flag → refused, names --help" want=2 contains="unknown arg: --nope" -- --nope
claim label="a valueless --skill → refused, never a hang" want=2 contains="--skill needs a value" -- --skill
claim label="--skill with its value → passed over" want=0 contains="git.grove.send grove-a.ground --reply" -- --skill git.grove.sshd.caps --grove grove-a
claim label="--grove with no name → refused" want=2 contains="--grove needs a grove name" -- --grove
claim label="an unregistered grove → refused" want=2 contains="grove 'grove-z' is not registered" -- --grove grove-z
claim label="no ground seat → refused, says why" want=2 contains="sshd -T needs root" -- --grove grove-b
claim label="a registered grove → the driver by path, sent to its ground seat" want=0 \
  contains='git.grove.send grove-a.ground --reply --what bash $HOME/git/more/dev-env-setup/src/grove.provision._.sh --what 2.10.sshd --mode plan' -- --grove grove-a
claim label="the positional form → the same send" want=0 contains="git.grove.send grove-a.ground --reply" -- grove-a
claim label="no grove named → this box, through the forwarder" want=0 contains="provision: --what 2.10.sshd --mode plan" --

# shellcheck source=/dev/null
source "$HERE/.play/permanent/play.snap.operations.sh"
play_snap_verify dir="$HERE/.play/permanent/prove.sshd-caps-reads-through-the-ground-seat.snap" name=transcript actual="$transcript" \
  || failed=1

[[ "$failed" -eq 0 ]] && echo "🌲 all claims passed ✔"
exit "$failed"
