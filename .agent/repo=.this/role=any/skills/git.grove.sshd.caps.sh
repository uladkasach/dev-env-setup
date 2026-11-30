#!/usr/bin/env bash
######################################################################
# .what = read a grove's sshd caps — MaxSessions and MaxStartups, the files that
#         declare them, and the connections that predate them — with a verdict
#
# .why  = the acceptance read for the 2.10.sshd bundle. a director asks one
#         question of a grove: does its sshd take 64 sessions per connection, from
#         a file this repo writes? this answers it from the laptop, in one call
#
# .why it rides the GROUND seat
#   - `sshd -T` reads the host keys, which only root may read
#   - so only the ground seat can read the EFFECTIVE value; the camper seat
#     reads the files alone and declines the effective claim 🌙
#
# .why it reuses the bundle's verify, never a second reader
#   - a plan runs every verify and skips every upsert, so it writes naught
#   - one reader means the read and the provision can never disagree
#
# .why the grove send names the driver by its path
#   - a grove's `rhx` resolves no repo skill (rule.forbid.the-driver-by-path,
#     carve-out 3), so `rhx grove.provision` there answers "no skill found"
#   - the ground seat runs the checkout at ~/git/more/dev-env-setup; push to it first
#
# usage:
#   rhx git.grove.sshd.caps --grove <grove>   # from the laptop, via the grove's ground seat
#   rhx git.grove.sshd.caps <grove>           # the same, positional
#   rhx git.grove.sshd.caps                   # on a grove itself: read the box it stands on
#
# guarantee:
#   - READ-ONLY: a plan writes no file and reloads no daemon
#   - exit 0 = this repo's file is current and no claim failed; on the ground seat
#     (the --grove form) that includes the effective caps, on camper they are 🌙 unread
#   - exit 1 = a claim failed, and the verify names which, with its fix
#   - exit 2 = a constraint: a bad arg, no such grove, or no ground seat registered
######################################################################

set -uo pipefail

SKILLS="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
SEND="$SKILLS/git.grove.send.sh"
PROVISION="$SKILLS/grove.provision.sh"
# carve-out 3: this payload lands on a grove, whose rhx resolves no repo skill
READ_ON_GROVE='bash $HOME/git/more/dev-env-setup/src/grove.provision._.sh --what 2.10.sshd --mode plan'

GROVE=""
while [[ $# -gt 0 ]]; do
  case "$1" in
    --help|-h)
      echo "🔭 git.grove.sshd.caps — does a grove's sshd take the caps this repo declares?"
      echo ""
      echo "usage:"
      echo "  rhx git.grove.sshd.caps --grove <grove>   # from the laptop, via its ground seat"
      echo "  rhx git.grove.sshd.caps <grove>           # the same, positional"
      echo "  rhx git.grove.sshd.caps                   # on a grove: read this box"
      echo ""
      echo "note: the ground seat reads its checkout at ~/git/more/dev-env-setup; push to it first"
      echo ""
      echo "example:"
      echo "  rhx git.grove.sshd.caps --grove <grove>"
      exit 0 ;;
    --repo|--role|--skill)
      [[ $# -ge 2 ]] || { echo "✋ ConstraintError: $1 needs a value" >&2; echo "   fix: rhx git.grove.sshd.caps --help" >&2; exit 2; }
      shift 2 ;;
    --grove)   # the wish's own form of the call
      [[ -n "${2:-}" && "${2:-}" != -* ]] || { echo "✋ ConstraintError: --grove needs a grove name" >&2; echo "   fix: rhx git.grove.list" >&2; exit 2; }
      GROVE="$2"; shift 2 ;;
    -*) echo "✋ ConstraintError: unknown arg: $1" >&2; echo "   fix: rhx git.grove.sshd.caps --help" >&2; exit 2 ;;
    *) GROVE="$1"; shift ;;
  esac
done

# no grove named: read the box this shell stands on, through the forwarder beside this skill
if [[ -z "$GROVE" ]]; then
  echo "🔭 git.grove.sshd.caps (this box)" >&2
  exec bash "$PROVISION" --what 2.10.sshd --mode plan
fi

forest="${GIT_FOREST_DIR:-$HOME/.git.forest}/groves"
if [[ ! -f "$forest/$GROVE.json" ]]; then
  echo "✋ ConstraintError: grove '$GROVE' is not registered" >&2
  echo "   fix: rhx git.grove.list" >&2
  exit 2
fi
if [[ ! -f "$forest/$GROVE.ground.json" ]]; then
  echo "✋ ConstraintError: grove '$GROVE' has no ground seat registered" >&2
  echo "   ⇒ only the ground seat can read the effective caps (sshd -T needs root)" >&2
  echo "   fix: rhx git.grove.seat.get $GROVE" >&2
  exit 2
fi

echo "🔭 git.grove.sshd.caps $GROVE (via $GROVE.ground)" >&2
exec bash "$SEND" "$GROVE.ground" --reply --what "$READ_ON_GROVE"
