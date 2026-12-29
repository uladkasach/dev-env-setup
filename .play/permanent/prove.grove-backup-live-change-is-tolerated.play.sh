#!/usr/bin/env bash
######################################################################
# .what = which paths tar saw change a pack may treat as a live brain at work
#
# .why `.rhachet` has skill outboxes that a timed skill fills and empties every few minutes, so
#   tar met `…/skill=git.pull.watch/…/outbox` change mid-read on each pass, and the unit
#   `home=.rhachet` never landed (📜 2026-12-24, the hetzner grove: 1 of 576 subjects failed,
#   every pass). `.claude` was the one dir the tolerance named
#
# guarantee:
#   - no network, no credential: the function reads only the paths it is given
######################################################################

set -u

HERE="$(cd "$(dirname "${BASH_SOURCE[0]}")/../.." && pwd)"

echo "🌲 prove.grove-backup-live-change-is-tolerated"

# shellcheck source=/dev/null
source "$HERE/src/grove.provision/5.devtools/5.27.backup/grove.backup.sh"

failed=0
claim() { # <name> <want rc> <got rc>
  if [[ "$2" == "$3" ]]; then echo "   • $1 ✔"; else echo "   💥 MalfunctionError: $1 · rc $3, want $2" >&2; failed=1; fi
}

fixture="$(mktemp -d)"
trap 'rm -rf "$fixture"' EXIT
mkdir -p "$fixture/h/.rhachet/skill/outbox" "$fixture/h/.claude/projects" "$fixture/h/.other/d"
: >"$fixture/h/.rhachet/skill/lease.json"
: >"$fixture/h/.rhachet/skill/log.jsonl"
: >"$fixture/h/.claude/projects/a.jsonl"
: >"$fixture/h/.claude/settings.json"

echo "   .rhachet"
grove_backup_pack_change_is_live "$fixture/h/.rhachet" "skill/outbox"; claim "a dir that came or went is live" 0 $?
grove_backup_pack_change_is_live "$fixture/h/.rhachet" "skill/lease.json"; claim "a file rewritten mid-read is not live" 1 $?
grove_backup_pack_change_is_live "$fixture/h/.rhachet" "skill/gone-outbox"; claim "an entry gone by the time we ask is live (an outbox emptied and removed)" 0 $?
grove_backup_pack_change_is_live "$fixture/h/.rhachet" "skill/outbox" "skill/lease.json"; claim "one file among dirs fails the unit" 1 $?
grove_backup_pack_change_is_live "$fixture/h/.rhachet" "skill/log.jsonl"; claim "a jsonl file there is no conversation append" 1 $?

echo "   .claude"
grove_backup_pack_change_is_live "$fixture/h/.claude" "projects/a.jsonl"; claim "a jsonl append is live" 0 $?
grove_backup_pack_change_is_live "$fixture/h/.claude" "projects"; claim "a dir is live" 0 $?
grove_backup_pack_change_is_live "$fixture/h/.claude" "settings.json"; claim "a settings file is not live" 1 $?
# it goes up whole, so a session's lock let go as tar reads must not fail it
grove_backup_pack_change_is_live "$fixture/h/.claude" "projects/gone"; claim "an entry gone by the time we ask is live (a session's lock let go)" 0 $?

echo "   a tree's conversation"
talk="$fixture/h/git/acme/widget/.agent/.actors"
mkdir -p "$talk/projects" && : >"$talk/projects/s.jsonl" && : >"$talk/settings.json"
grove_backup_pack_change_is_live "$talk" "projects/s.jsonl" "projects" "projects/gone"; claim "a jsonl append, a dir, and an entry gone are live" 0 $?
grove_backup_pack_change_is_live "$talk" "settings.json"; claim "a settings file there is not live" 1 $?

echo "   any other dir"
grove_backup_pack_change_is_live "$fixture/h/.other" "d"; claim "a dir outside the two is not live" 1 $?

[[ "$failed" -ne 0 ]] && exit 1
echo "🌲 all claims passed ✔"
exit 0
