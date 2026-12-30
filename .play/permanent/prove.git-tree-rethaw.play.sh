#!/usr/bin/env bash
######################################################################
# .what = a frozen crew comes back: each clone in its own duct and session, each file as it was left
#
# .why the record first: a rethaw builds a path, a tmux session, and a clone's boot line from it, and it
#   comes back from a bucket a second box may have written
#
# guarantee:
#   - no network, no credential
######################################################################
set -u

HERE="$(cd "$(dirname "${BASH_SOURCE[0]}")/../.." && pwd)"

failed=0
claim() { # <name> <got> <want>
  if [[ "$2" == "$3" ]]; then echo "   • $1 ✔"; else echo "   💥 MalfunctionError: $1 · got '$2', want '$3'" >&2; failed=1; fi
}

echo "🌲 prove.git-tree-rethaw"

# shellcheck source=/dev/null
source "$HERE/src/grove.provision/5.devtools/5.27.backup/grove.backup.sh"

fixture="$(mktemp -d)"
trap 'rm -rf "$fixture"' EXIT

######################################################################
# the record: the one door in, and each field judged
######################################################################
echo "   the record"
session=0b7ef5f1-1c1b-4c5e-9f51-0123456789ab
jq -n --arg s "$session" '{ v: 1, grove: "grove-1", org: "acme", repo: "widget", tree: "widget.feat-x", path: "/home/u/git/acme/_worktrees/widget.feat-x",
  branch: "refs/heads/beav/feat-x", head_sha: ("a" * 40), upstream: "origin/beav/feat-x", git_entry: "widget.feat-x",
  put_down: { at: "2026-12-27T09:12:33Z", by: "set --idle 2d --into deep" }, freeze: "2026-12-27T091240Z",
  seats: [{ role: "mechanic", ran: true, session: $s, config_dir: ".agent/.actors/actor.via.repo=ambient/brain/.claude", mode: "acceptEdits",
            enroll: ["--roles", "-driver"], tmux: { socket: "/tmp/tmux-1000/default", session: "widget_feat-x/mechanic" } },
          { role: "foreman", session: null }],
  files: { contribution: { sha256: ("b" * 64), bytes: 10 }, conversation: { sha256: ("c" * 64), bytes: 20 } },
  bytes: { laid: 1, modules: 2, ram: 3 }, let_go: [".env", ".log: 38 files, 12 MB"],
  counts: { uncommitted: 3, unpushed: 2, conversations: 2, temp: 12 } }' >"$fixture/good.json"

read_as() { # <file>, at its own address in the bucket
  grove_backup_frozen_record_get "$1" acme widget widget.feat-x grove-1 2026-12-27T091240Z >"$fixture/out"
}
read_as "$fixture/good.json"; claim "a record of ours reads" "$?" 0
claim "it keeps each clone's session" "$(jq -r '.seats[0].session' "$fixture/out")" "$session"
claim "it keeps the enroll words in order" "$(jq -c '.seats[0].enroll' "$fixture/out")" '["--roles","-driver"]'
claim "a seat with a shell alone reads" "$(jq -c '.seats[1] | [.role, .ran, .session, .enroll]' "$fixture/out")" '["foreman",false,null,[]]'
claim "a field no engine of ours writes is dropped" "$(jq '.evil = "x" | .seats[0].evil = "y"' "$fixture/good.json" >"$fixture/extra.json"; read_as "$fixture/extra.json"; jq -c '[.evil, .seats[0].evil]' "$fixture/out")" '[null,null]'

# <name> <why it names> <the edit>
refuses() {
  local rc
  jq "$3" "$fixture/good.json" >"$fixture/bad.json"
  read_as "$fixture/bad.json"; rc=$?
  claim "refused · $1" "$rc · $GROVE_BACKUP_FROZEN_WHY" "1 · $2"
  [[ -s "$fixture/out" ]] && claim "refused · $1 · prints naught" "$(cat "$fixture/out")" ""
}
esc="$(printf '\033')"

refuses "a later version"                    "it is of version 2, and this engine reads up to 1: upgrade the engine of this box" '.v = 2'
refuses "no version"                         "v is no number"                              'del(.v)'
refuses "another grove's record here"        "grove is not the one it sits under"          '.grove = "grove-2"'
refuses "another org's"                      "org is not the one it sits under"            '.org = "other"'
refuses "another crew's"                     "tree is not the one it sits under"           '.tree = "widget.feat-y"'
refuses "an older freeze's"                  "freeze is not the one it sits under"         '.freeze = "2026-12-01T091240Z"'
refuses "a freeze that is no time"           "freeze is no time of a freeze"               '.freeze = "2026-12-27T091240Z/../x"'
refuses "a path elsewhere"                   "path is not where a crew of that name sits"  '.path = "/home/u/.ssh"'
refuses "a path with a line in it"           "path is not where a crew of that name sits"  '.path = "/x\ny/git/acme/_worktrees/widget.feat-x"'
refuses "a branch outside refs/heads"        "branch is no branch"                         '.branch = "refs/tags/x"'
refuses "a branch that climbs"               "branch is no ref git would make"             '.branch = "refs/heads/../../config"'
refuses "a branch that reads as a flag"      "branch is no branch"                         '.branch = "--exec=x"'
refuses "a head that is no commit"           "head_sha is no commit"                       '.head_sha = "HEAD; rm -rf ~"'
refuses "an upstream with a command in it"   "upstream is no branch"                       '.upstream = "origin/$(x)"'
refuses "a git entry that climbs"            "git_entry is not a plain name"               '.git_entry = "../../hooks"'
refuses "a role that climbs"                 "a seat's role is not a plain name"           '.seats[0].role = "../x"'
refuses "a role with a command in it"        "a seat's role is not a plain name"           '.seats[0].role = "m;x"'
refuses "a role with a line in it"           "a seat's role is no text"                    '.seats[0].role = "m\nx"'
refuses "a session that is no id"            "a seat's session is no session id"           '.seats[0].session = "--print"'
refuses "a session with a line after it"     "a seat's session is no session id"           '.seats[0].session += "\n"'
refuses "a config dir outside the crew's"    "a seat's config_dir is outside the crew's own" '.seats[0].config_dir = "/home/u/.claude"'
refuses "a config dir that climbs"           "a seat's config_dir is outside the crew's own" '.seats[0].config_dir = ".agent/.actors/a/../../../.claude"'
refuses "a mode claude has not"              "a seat's mode is not one claude has"         '.seats[0].mode = "all"'
refuses "an enroll flag of another kind"     "a seat's enroll is not one rhachet takes"    '.seats[0].enroll = ["--dangerously-skip-permissions"]'
refuses "an enroll value with a command"     "a seat's enroll is not one rhachet takes"    '.seats[0].enroll = ["--roles", "a;b"]'
refuses "an enroll of three words"           "a seat's enroll is not one rhachet takes"    '.seats[0].enroll = ["--roles", "a", "--x"]'
refuses "a tmux socket that is no path"      "a seat's tmux is not a session of ours"      '.seats[0].tmux.socket = "x"'
refuses "a tmux session with a target in it" "a seat's tmux is not a session of ours"      '.seats[0].tmux.session = "a/b:1.2"'
refuses "a hash that is none"                "files has no hash and size"                  '.files.contribution.sha256 = "zz"'
refuses "a size below naught"                "a count is no number"                        '.bytes.laid = -1'
refuses "a put_down with no time"            "put_down has no time"                        '.put_down = { by: "x" }'
refuses "seats that are no list"             "seats is no list"                            '.seats = {}'
refuses "a list, where one object is due"    "it is not one json object"                   '[.]'

printf '{"v":1' >"$fixture/torn.json"; read_as "$fixture/torn.json"; claim "refused · a torn file" "$? · $GROVE_BACKUP_FROZEN_WHY" "1 · it is not one json object"
cat "$fixture/good.json" "$fixture/good.json" >"$fixture/two.json"; read_as "$fixture/two.json"; claim "refused · two records in one file" "$? · $GROVE_BACKUP_FROZEN_WHY" "1 · it is not one json object"
read_as "$fixture/none.json"; claim "refused · no file" "$? · $GROVE_BACKUP_FROZEN_WHY" "1 · it is absent, or cannot be read"

# what is told to a clone, or drawn, comes back as plain text
jq --arg e "$esc" '.let_go = [$e + "]52;c;x"] | .put_down.by = "set" + $e + "[2J"' "$fixture/good.json" >"$fixture/told.json"
read_as "$fixture/told.json"
claim "an escape in a let-go name comes back as ?" "$(jq -r '.let_go[0], .put_down.by' "$fixture/out" | paste -sd' ')" "?]52;c;x set?[2J"

jq '.seats[0].mode = "bypassPermissions"' "$fixture/good.json" >"$fixture/bypass.json"; read_as "$fixture/bypass.json"
claim "a clone that asked no one boots in acceptEdits, and it says so" "$(jq -r '.seats[0] | "\(.mode) \(.mode_was)"' "$fixture/out")" "acceptEdits bypassPermissions"
jq '.seats[0].enroll = ["@mechanic-lead"]' "$fixture/good.json" >"$fixture/actor.json"; read_as "$fixture/actor.json"; claim "a declared actor reads" "$?" 0
jq '.seats[0].enroll = []' "$fixture/good.json" >"$fixture/bare.json"; read_as "$fixture/bare.json"; claim "a clone of the whole repo reads" "$?" 0
jq '.branch = null | .freeze = null | .files = {}' "$fixture/good.json" >"$fixture/warm.json"
grove_backup_frozen_record_get "$fixture/warm.json" acme widget widget.feat-x >"$fixture/out"; claim "a record at warm, on no branch, reads" "$?" 0
jq '.grove = "grove-0"' "$fixture/good.json" >"$fixture/old.json"
grove_backup_frozen_record_get "$fixture/old.json" acme widget widget.feat-x >"$fixture/out"; claim "a crew of the grove this one replaced reads, on the grove" "$?" 0
jq '.repo = "widget" | .tree = "widget" | .path = "/home/u/git/acme/widget"' "$fixture/good.json" >"$fixture/clone.json"
grove_backup_frozen_record_get "$fixture/clone.json" acme widget widget >"$fixture/out"; claim "a repo's own clone reads" "$?" 0

[[ "$failed" -ne 0 ]] && { echo "💥 MalfunctionError: a claim failed" >&2; exit 1; }
echo "🌲 all claims passed ✔"
exit 0
