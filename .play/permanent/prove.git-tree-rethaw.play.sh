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
  branch: "refs/heads/beav/feat-x", head_sha: ("a" * 40), git_entry: "widget.feat-x",
  put_down: { at: "2026-12-27T09:12:33Z", by: "set --idle 2d --into deep", idle_since: "2026-12-24T09:12:33Z" }, freeze: "2026-12-27T091240Z",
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
refuses "an idle_since that is no time"      "put_down says no time it was idle since"     '.put_down.idle_since = "3 days"'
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

######################################################################
# the rules, each as a list of cases
######################################################################
# shellcheck source=/dev/null
source "$HERE/.agent/repo=.this/role=any/skills/git.tree.rethaw.sh"
set +o pipefail
two='[{"role":"mechanic","ran":true},{"role":"foreman","ran":false}]'

echo "   the steps up, from each tier"
steps() { # <name> <into> <facts, over a whole crew at rest> <want>
  claim "$1, into $2" "$(jq -nc --argjson owed "$two" '{ tier: "warm", lockfile: true, modules: true, install_begun: false, finish: false, owed: $owed } + '"$3" | rethaw_steps_of "$2" | paste -sd' ')" "$4"
}
steps "deep"                                        live '{ tier: "deep" }' "fetch lay finish install boot"
steps "deep"                                        warm '{ tier: "deep" }' "fetch lay finish install"
steps "cold"                                        live '{ tier: "cold" }' "lay finish install boot"
steps "a lay that was cut"                          live '{ tier: "rethaw unfinished" }' "lay finish install boot"
steps "cool"                                        live '{ tier: "cool", modules: false }' "install boot"
steps "cool"                                        warm '{ tier: "cool", modules: false }' "install"
steps "warm"                                        live '{}' "boot"
steps "warm"                                        warm '{}' ""
steps "warm, its install cut"                       live '{ install_begun: true }' "install boot"
steps "laid whole, and the bucket yet to be told"   live '{ tier: "cool", modules: false, finish: true }' "finish install boot"
steps "live, each seat up"                          live '{ tier: "live", owed: [] }' ""
steps "live in part"                                live '{ tier: "live" }' "boot"
steps "live in part, its install cut: a clone that runs moves its own packages" live '{ tier: "live", install_begun: true }' "boot"
steps "a repo with no lockfile"                     live '{ tier: "warm", lockfile: false, modules: false }' "boot"

echo "   the seats that are not up"
owed() { # <name> <clones up> <windows open> <want>
  claim "$1" "$(jq -nc --argjson c "$2" --argjson w "$3" '{ clones: [$c[] | { role: ., entrypoint: "cli" }], windows: [$w[] | { role: . }] }' | rethaw_owed_of "$two" | jq -r '[.[].role] | join(" ")')" "$4"
}
owed "none is up" '[]' '[]' "mechanic foreman"
owed "its clone ended, and its window is open" '[]' '["mechanic", "foreman"]' "mechanic"
owed "its clone is up" '["mechanic"]' '["mechanic"]' "foreman"
owed "a clone where a shell was" '["mechanic", "foreman"]' '["mechanic", "foreman"]' ""
claim "a headless clone is no seat's" "$(jq -nc '{ clones: [{ role: "mechanic", entrypoint: "sdk-cli" }], windows: [] }' | rethaw_owed_of "$two" | jq length)" 2

echo "   what refuses, and what does not"
refusal() { # <name> <facts, over a crew at deep> <what it must say, or naught>
  local got
  got="$(jq -nc --argjson owed "$two" '{ name: "widget.feat-x", org: "acme", repo: "widget", tree: "widget.feat-x", kind: "worktree", path: "/s/git/acme/_worktrees/widget.feat-x", tier: "deep", beside: "none",
    beside_branch: null, branch: null, git_dir: null, put_down: null, record_why: null, record_file: "/s/git/r.json", clones: [], windows: [], owed: $owed, tip: null, out_at: null,
    of: { branch: "refs/heads/beav/x", head_sha: ("a" * 40) } } | '"$2" | rethaw_refusals_of_facts "cd <here> &&" /s/git/acme/widget)"
  claim "$1" "$([[ -n "$got" ]] && jq -r .what <<<"$got")" "$3"
  [[ -z "$got" ]] || refused+="## $1"$'\n'"$(jq -r '"✋ \(.what)", (.fix[] | if startswith("\t") then "   │  ├─ \(ltrimstr("\t"))" else "   ├─ \(.)" end)' <<<"$got")"$'\n\n'
}
refused=""
a_head="$(printf 'a%.0s' {1..40})" b_head="$(printf 'b%.0s' {1..40})"
here='.git_dir = "/g" | .tier = "warm" | .branch = "refs/heads/beav/x-2"'
refusal "deep, its branch gone from the clone" '.' ""
refusal "deep, its branch there at the same commit" '.tip = "'"$a_head"'"' ""
refusal "deep, its branch there with other commits" '.tip = "'"$b_head"'"' "its branch moved since it was frozen: beav/x was at aaaaaaaaaaaa, and is at bbbbbbbbbbbb"
refusal "its branch, checked out in another tree" '.tip = "'"$a_head"'" | .out_at = "/s/other"' "its branch beav/x is checked out in another tree: /s/other"
refusal "at warm, its branch moves as it likes" '.git_dir = "/g" | .tier = "warm" | .put_down = {} | .tip = "'"$b_head"'"' ""
refusal "another tree at its path, that no freeze put down" "$here"' | .beside = "deep" | .beside_branch = "refs/heads/beav/x" | .clones = [{ role: "mechanic", entrypoint: "cli" }] | .windows = [{ role: "mechanic", command: "claude" }]' "another tree sits at widget.feat-x's path"
refusal "another tree at its path, that a freeze put down: it wakes" "$here"' | .beside = "deep" | .put_down = {}' ""
refusal "files with no git where it had its dir" '.in_way = true' "files that are no crew sit where widget.feat-x had its dir: /s/git/acme/_worktrees/widget.feat-x"
refusal "a dir with no git" '.kind = "orphan"' "widget.feat-x has no git of its own, so none was ever frozen, and no record says who worked there"
refusal "a restore that was cut" '.tier = "restore unfinished"' "a restore of widget.feat-x was cut, and laid it in part"
refusal "a record that cannot be read" '.tier = "warm" | .record_why = "v is no number"' "the record of its last freeze cannot be read: v is no number"
refusal "a command runs in the window of its clone" "$here"' | .put_down = {} | .windows = [{ role: "mechanic", command: "vim" }]' "its mechanic runs a command, where its clone would come back: \`vim\`"
refusal "a command runs in a window with no clone to come" "$here"' | .put_down = {} | .windows = [{ role: "foreman", command: "vim" }]' ""

echo "   the one question claude asks of a long conversation"
keys() { claim "$1" "$(printf '%b' "$2" | crew_dialog_keys_of | paste -sd' ')" "$3"; } # <name> <screen> <want>
keys "with numbers" '  This session is old.\n ❯ 1. Resume from summary (instant, recommended)\n   2. Resume full session as-is\n   3. Don'"'"'t ask me again\n' "2"
keys "with none" ' ❯ Resume from summary\n   Resume full session as-is\n   Don'"'"'t ask me again\n' "Down Enter"
keys "in a box, the choice above the cursor" '│   Resume                    │\n│ ❯ Start a new conversation  │\n│   Resume from summary       │\n' "Up Enter"
keys "another question is a human's" ' ❯ 1. Yes, I trust this folder\n   2. No, exit\n' ""
keys "a conversation that talks of it" 'then pick Resume full session as-is\n ❯ \n' ""

echo "   who comes back"
seats() { # <name> <facts> <want: role:session, a shell as role:->
  claim "$1" "$(jq -nc '{ tree: "t", record: null, clones: [], crashed: [], windows: [], history: null } + '"$2" | crew_seats_of | jq -r '[.[] | "\(.role):\(if .ran then .session // "none" else "-" end)"] | sort | join(" ")')" "$3"
}
c() { printf '{ role: "%s", session: "%s", entrypoint: "%s", started_at: %s, socket: "/s", config_dir: "d", mode: "plan", enroll: [] }' "$1" "$2" "${3:-cli}" "${4:-5000}"; }
record='{ put_down: { at: "2026-01-01T00:00:00Z" }, seats: [{ role: "mechanic", ran: true, session: "r1" }, { role: "reviewer", ran: true, session: "r2" }, { role: "foreman", ran: false }] }'
w() { printf '{ role: "%s", socket: "/s" }' "$1"; }
seats "two clones up" "{ clones: [$(c mechanic a), $(c reviewer b)] }" "mechanic:a reviewer:b"
seats "one up, one crashed" "{ clones: [$(c mechanic a)], crashed: [$(c reviewer b)] }" "mechanic:a reviewer:b"
seats "both crashed" "{ crashed: [$(c mechanic a), $(c reviewer b)] }" "mechanic:a reviewer:b"
seats "a freeze cut once its first clone had ended" "{ record: $record, clones: [$(c reviewer r2)], crashed: [] }" "foreman:- mechanic:r1 reviewer:r2"
seats "a headless one, beside its mechanic's record" "{ crashed: [$(c mechanic a cli 1), $(c mechanic h sdk-cli 9)] }" "mechanic:a"
seats "a crash, then a fresh boot in the same duct" "{ clones: [$(c mechanic new cli 9)], crashed: [$(c mechanic old cli 1)] }" "mechanic:new"
seats "put down, then booted by hand, then crashed" "{ record: $record, crashed: [$(c mechanic hand cli 9000000000000)] }" "foreman:- mechanic:hand reviewer:r2"
seats "put down, with a crash from before it" "{ record: $record, crashed: [$(c mechanic older cli 1)] }" "foreman:- mechanic:r1 reviewer:r2"
seats "a window with a shell alone" "{ windows: [$(w foreman)] }" "foreman:-"
seats "no record at all: its newest conversation" "{ windows: [$(w foreman)], history: { session: \"h1\", config_dir: \"d\", mode: \"plan\", enroll: [] } }" "foreman:- mechanic:h1"
seats "no one ever typed there" "{}" ""

# shellcheck source=/dev/null
source "$HERE/.play/permanent/play.snap.operations.sh"
play_snap_verify dir="$HERE/.play/permanent/prove.git-tree-rethaw.snap" name=refusals actual="$refused" || failed=1
play_snap_verify dir="$HERE/.play/permanent/prove.git-tree-rethaw.snap" name=help actual="$( ( rethaw_main --help ) )" || failed=1
play_snap_verify dir="$HERE/.play/permanent/prove.git-tree-rethaw.snap" name=no-name actual="$( ( rethaw_main ) 2>&1; echo "exit $?" )" || failed=1

[[ "$failed" -ne 0 ]] && { echo "💥 MalfunctionError: a claim failed" >&2; exit 1; }
echo "🌲 all claims passed ✔"
exit 0
