#!/usr/bin/env bash
######################################################################
# .what = `git.tree.freeze set --idle`: each idle crew of a grove goes, smallest first, and each other one is as it was
#
# .why a sweep acts on hundreds of crews that no one looks at one by one. so what it leaves alone matters as much as
#   what it takes, and one fault they share must never put a whole grove down
#
# guarantee:
#   - no network, no credential: the bucket is a dir, and the tmux server is the play's own
######################################################################
set -u

HERE="$(cd "$(dirname "${BASH_SOURCE[0]}")/../.." && pwd)"
BUNDLE="$HERE/src/grove.provision/5.devtools/5.27.backup"
export GROVE_ENV_SERVER=cloud@aws.ec2
fixture="$(mktemp -d)"
ME="$(id -un)"
viewer() { env -u TMUX -u TMUX_PANE TMUX_TMPDIR="$fixture" tmux -L viewer -f /dev/null "$@"; }
trap 'cd "$HERE"; viewer kill-server 2>/dev/null; crews_down; chmod -R u+rwX "$fixture" 2>/dev/null; rm -rf "$fixture"' EXIT

failed=0
claim() { # <name> <got> <want>
  if [[ "$2" == "$3" ]]; then echo "   • $1 ✔"; return; fi
  echo "   💥 MalfunctionError: $1 · got '$2', want '$3'" >&2; failed=1
  # what the verb said, so a red claim is read with no second run
  [[ ! -f "$fixture/out" ]] || tail -n 30 "$fixture/out" | sed 's/^/        /' >&2
}

echo "🌲 prove.git-tree-freeze-sweep"

# shellcheck source=/dev/null
source "$HERE/.play/permanent/play.grove.operations.sh"
# shellcheck source=/dev/null
source "$HERE/.play/permanent/play.crew.operations.sh"
# shellcheck source=/dev/null
source "$HERE/.agent/repo=.this/role=any/skills/git.tree.freeze.sh"
# shellcheck source=/dev/null
source "$HERE/.agent/repo=.this/role=any/skills/git.tree.rethaw.sh"
# shellcheck source=/dev/null
source "$BUNDLE/grove.backup.frozen.acts.sh"
# shellcheck source=/dev/null
source "$BUNDLE/grove.backup.frozen.back.sh"
# shellcheck source=/dev/null
source "$HERE/.play/permanent/play.snap.operations.sh"
# shellcheck source=/dev/null
source "$HERE/.play/permanent/play.cut.operations.sh"
crew_seams_set
crew_duct_seam_set
set +o pipefail
CREW_END_WAIT_SECS=5 CREW_BOOT_WAIT_SECS=20

# .what = its text, less how long ago each act was: that differs by run
masked() { crew_masked <"$fixture/out"; }
snap() { play_snap_verify dir="$HERE/.play/permanent/prove.git-tree-freeze-sweep.snap" name="$1" actual="$(masked)" || failed=1; }
# with the option the verb itself runs with
freeze() { ( set -o pipefail; freeze_main "$@" ) >"$fixture/out" 2>&1; }
sweep() { freeze set --idle 2d --into deep "$@"; }
frozen_of() { printf '%s/.local/share/grove-freeze/acme/gadget/%s' "$seat" "$1"; }
deep_of() { find "$BUCKET/grove=grove-1/bound=inside/user=$ME/org=acme/repo=gadget/tree=$1" -path '*/freeze=*' -name crew.json 2>/dev/null | wc -l; }

# .what = where a crew is, by a read of its own: live, cold, deep, or lost
where() { # <tree>
  [[ -d "$(tree_of "$1")" ]] && { printf 'live'; return; }
  [[ -d "$(frozen_of "$1")/packed" ]] && { printf 'cold'; return; }
  [[ "$(deep_of "$1")" -gt 0 ]] && { printf 'deep'; return; }
  printf 'lost'
}
wheres() { local t; for t in "$@"; do where "gadget.$t"; echo; done | paste -sd' '; }
# .what = the grove, whole: its files, its clones and windows, and the bucket
grove_whole() { find "$seat" "$BUCKET" -type f ! -path '*/.git/index' -exec sha256sum {} + | sort -k2; crew_tmux list-sessions -F '#{session_name}' 2>/dev/null | sort; }

######################################################################
echo "   what a sweep does with one crew, by its facts alone"
######################################################################
now=1800000000
base="$(jq -nc --argjson now "$now" '{ name: "a.b", org: "acme", repo: "a", tree: "a.b", kind: "worktree", now: $now, tier: "live", self: false, put_down: null, packed: null, why: null,
  clones: [], crashed: [], windows: [], unread: [], processes: [], signs: { conversation: null, git: ($now - 400000) } }')"
class() { # <name> <edit of the facts> <want: class target idle> [<into>] [<skip>]
  local wait=172800
  [[ "${4:-}" != age ]] || wait="$(( FREEZE_AGE_COLD_DAYS * 86400 ))"
  claim "$1" "$(jq -c --argjson now "$now" "def day: 86400; def clone(\$status; \$ago): { pid: 1, status: \$status, status_at: ((\$now - \$ago) * 1000), started_at: 0, entrypoint: \"cli\" }; $2" <<<"$base" \
    | freeze_class_of_facts "${4:-deep}" "$wait" "${5:-[]}" | jq -r '"\(.class) \(.target) \(.idle // "none")"')" "$3"
}
class "idle past the wait"                      '.' "go deep 400000"
class "for less"                                '.signs.git = $now - 100000' "young deep 100000"
class "its newest sign counts"                  '.signs.conversation = $now - 5' "young deep 5"
class "no sign at all"                          '.signs.git = null' "unread deep none"
class "a clone at rest, idle past the wait"     '.clones = [clone("idle"; 3 * day)]' "go deep 259200"
class "its files say naught where a clone runs" '.clones = [clone("idle"; 3 * day)] | .signs.git = $now' "go deep 259200"
class "a clone that asks a human, for days"     '.clones = [clone("waiting"; 3 * day)]' "go deep 259200"
class "mid-turn"                                '.clones = [clone("busy"; 60)]' "work deep 60"
class "mid-turn for 47 hours"                   '.clones = [clone("busy"; 47 * 3600)]' "work deep 169200"
class "mid-turn for 3 days: a human hears of it" '.clones = [clone("busy"; 3 * day)]' "go deep 259200"
claim "the same, under a longer wait: left alone" "$(jq -c '.clones = [{ pid: 1, status: "busy", status_at: ((.now - 259200) * 1000), started_at: 0, entrypoint: "cli" }]' <<<"$base" | freeze_class_of_facts deep 7776000 '[]' | jq -r .class)" "work"
class "two clones, one at work"                 '.clones = [clone("idle"; 9 * day), clone("shell"; 60)]' "work deep 60"
class "a headless clone"                        '.clones = [clone("idle"; 60) | .entrypoint = "sdk-cli"]' "work deep 60"
class "a clone that says a word we do not know" '.clones = [clone("dreamy"; 3 * day)]' "unread deep 259200"
class "a clone with no record"                  '.unread = [{ pid: 4 }]' "unread deep 400000"
class "one that could not be read"              '.why = "x" | .tier = "unread"' "unread deep 400000"
class "a window someone looked at just now, no clone" '.windows = [{ active: ($now - 9) }]' "young deep 9"
class "the same, beside a clone at rest"        '.windows = [{ active: $now }] | .clones = [clone("idle"; 3 * day)]' "go deep 259200"
class "crashed days ago"                        '.crashed = [clone("idle"; 3 * day)] | .signs.git = null' "go deep 259200"
class "named by --skip"                         '.' "skipped deep 400000" deep '["a.b"]'
class "named by --skip, with its org"           '.' "skipped deep 400000" deep '["acme/a.b"]'
class "the crew the sweep runs in"              '.self = true' "own deep 400000"
class "a dir with no git"                       '.kind = "orphan"' "orphan deep 400000"
class "a repo's own clone goes to warm"         '.kind = "clone"' "go warm 400000"
class "a repo's own clone, there already"       '.kind = "clone" | .tier = "warm" | .put_down = { at: "2027-01-01T00:00:00Z" } | .signs.git = null' "down warm 1238400"
class "at deep already"                         '.tier = "deep"' "down deep 400000"
class "a name with no crew"                     '.tier = "none"' "down deep 400000"
class "at cold, on its way to deep"             '.tier = "cold" | .packed = { put_down: { at: "2027-01-15T07:59:00Z", idle_since: "2027-01-10T08:00:00Z" } }' "go deep 432000"
class "the same, into cold"                     '.tier = "cold" | .packed = { put_down: { at: "2027-01-10T08:00:00Z", idle_since: null } }' "down cold 432000" cold
class "stopped at cool a minute ago, idle since days: a rerun takes it on" '.tier = "cool" | .put_down = { at: "2027-01-15T07:59:00Z", idle_since: "2027-01-10T08:00:00Z" } | .signs = { conversation: ($now - 60), git: null }' "go deep 432000"
class "put down, then worked on by hand"        '.tier = "warm" | .put_down = { at: "2027-01-10T08:00:00Z", idle_since: "2027-01-10T08:00:00Z" } | .signs.git = $now - 60' "young deep 60"
class "into warm, with no clone and no window"  '.tier = "warm"' "down warm 400000" warm
class "into warm, with a window left"           '.tier = "warm" | .windows = [{ active: ($now - 3 * day) }]' "go warm 259200" warm
class "into warm, at cool, put down"            '.tier = "cool" | .put_down = { at: "2027-01-10T08:00:00Z" }' "down warm 400000" warm
class "a freeze that was cut"                   '.tier = "freeze unfinished"' "go deep none"
class "a freeze that was cut, into cool"        '.tier = "freeze unfinished"' "down cool none" cool
class "a rethaw that was cut: a human hears of it" '.tier = "rethaw unfinished"' "go deep 400000"
echo "   with no tier named: by its age, cold at 3 days and deep at 14"
class "by age, under 3 days"                    '.signs.git = $now - (3 * day - 1)' "young cold 259199" age
class "by age, at 3 days"                       '.signs.git = $now - 3 * day' "go cold 259200" age
class "by age, just under 14 days"              '.signs.git = $now - (14 * day - 1)' "go cold 1209599" age
class "by age, at 14 days"                      '.signs.git = $now - 14 * day' "go deep 1209600" age
class "by age, a clone at rest for 14 days"     '.clones = [clone("idle"; 14 * day)]' "go deep 1209600" age
class "by age, a clone mid-turn"                '.clones = [clone("busy"; 60)]' "work cold 60" age
class "by age, with no sign at all"             '.signs.git = null' "unread cold none" age
class "by age, a repo's own clone"              '.kind = "clone" | .signs.git = $now - 20 * day' "go warm 1728000" age
class "by age, at cold, idle 5 days"            '.tier = "cold" | .packed = { put_down: { at: "2027-01-15T07:59:00Z", idle_since: "2027-01-10T08:00:00Z" } }' "down cold 432000" age
class "by age, at cold, idle 15 days"           '.tier = "cold" | .packed = { put_down: { at: "2027-01-15T07:59:00Z", idle_since: "2026-12-31T08:00:00Z" } }' "go deep 1296000" age
class "by age, at deep, idle 5 days: it never comes up" '.tier = "deep" | .signs.git = $now - 5 * day' "down cold 432000" age
for case in "2d 172800" "12h 43200" "30m 1800" "0d " "2 " "2w " "-1d " "1.5h "; do claim "--idle ${case%% *}" "$(freeze_idle_secs "${case%% *}")" "${case#* }"; done

######################################################################
echo "   [freeze.i003] a full grove"
######################################################################
day=86400
uuid() { printf '%08d-1c1b-4c5e-9f51-0123456789ab' "$1"; }
n=0
idle_up() { n=$((n + 1)); crew_make "gadget.$1" && clone_up "gadget.$1" mechanic "$(uuid "$n")" "${3:-idle}"; crew_sat "gadget.$1" "$2"; } # <tree> <secs> [<status>]
fat() { head -c "$2" /dev/zero | tr '\0' 'x' >"$(tree_of "gadget.$1")/.temp/fat.txt"; } # <tree> <bytes>

# those that go: each is larger than the one before it
crew_make gadget.ended; mkdir -p "$(tree_of gadget.ended)/$ACTOR_AMBIENT/projects/p"
printf '{"type":"user","text":"hello"}\n' >"$(tree_of gadget.ended)/$ACTOR_AMBIENT/projects/p/$(uuid 90).jsonl"; crew_sat gadget.ended $((9 * day))
idle_up up $((5 * day)); window_up gadget.up foreman; fat up 200000
idle_up crashed $((4 * day)); crew_tmux kill-session -t '=gadget_crashed/mechanic'; fat crashed 500000
idle_up cut $((3 * day)); fat cut 900000
crew_freeze_cut gadget.cut
idle_up cold $((3 * day)); freeze set --name gadget.cold --into cold --mode apply
was_up="$(crew_digest gadget.up)"
# those it is refused, each named
idle_up stray $((3 * day)); idle_up turn $((3 * day)) busy; idle_up typed $((3 * day))
# those it leaves alone
idle_up busy 60 busy; idle_up young 3600; idle_up unread $((3 * day)) dreamy; idle_up kept $((7 * day))
idle_up deep $((3 * day)); freeze set --name gadget.deep --into deep --mode apply
window_up gadget.young foreman; crew_keys gadget.young foreman "cd '$(tree_of gadget.stray)' && exec sleep 3000"
viewer new-session -d -s v -c "$fixture" "env -u TMUX -u TMUX_PANE TMUX_TMPDIR='$fixture' tmux -L play attach -t '=gadget_typed/mechanic'"
sleep 1.2; viewer send-keys -t v 'half a thought'; sleep 0.5
# a repo's own clone, with a window of its own
crew_tmux new-session -d -s gadget/foreman -c "$gadget" 'exec bash --norc --noprofile'
clone_idle() {
  local cfg="$gadget/$ACTOR_AMBIENT"
  mkdir -p "$cfg/sessions"
  printf '{ "roles": ["mechanic"], "rolesDelta": null }\n' >"$gadget/.agent/.actors/actor.via.repo=ambient/actor.json"
  crew_tmux send-keys -t '=gadget/foreman:' "CLAUDE_CONFIG_DIR='$cfg' PLAY_SEAT='gadget/foreman:0.0' exec '$fixture/bin/claude' $(uuid 91) idle cli" Enter
  for _ in {1..100}; do compgen -G "$cfg/sessions/*.json" >/dev/null && break; sleep 0.05; done
  crew_sat gadget $((6 * day))
}
clone_idle

goers=(ended up crashed cut cold) others=(stray turn typed busy young unread kept)
others_whole() { local t; for t in "${others[@]}"; do crew_digest "gadget.$t"; crew_up_count "gadget.$t"; done; }
grove_was="$(grove_whole)" others_was="$(others_whole)"
sweep --skip gadget.kept; claim "the plan: three would be refused" "$?" 2; snap plan
sweep --skip gadget.kept --all; claim "the plan, each crew by name" "$?" 2; snap plan.all
claim "a plan changes naught" "$(diff <(printf '%s\n' "$grove_was") <(grove_whole) | head -n 3)" ""

sweep --skip gadget.kept --mode apply; claim "the sweep, applied: three refused" "$?" 2; snap apply
claim "each idle one is deep" "$(wheres "${goers[@]}")" "deep deep deep deep deep"
claim "smallest first, and one whose freeze was cut by the weight of its files, which wait aside" "$(grep -oE '[0-9]+ of [0-9]+ · gadget\.[a-z]+ · deep' "$fixture/out" | grep -oE 'gadget\.(ended|up|crashed|cut)' | paste -sd' ')" "gadget.ended gadget.up gadget.crashed gadget.cut"
claim "each other one is as it was" "$(diff <(printf '%s\n' "$others_was") <(others_whole) | head -n 3)" ""
claim "the repo's own clone is at warm, its dir here" "$([[ -d "$gadget/src" ]] && echo here) $(jq -r '.put_down.by' "$gadget/.git/grove-freeze.json") $(crew_tmux has-session -t '=gadget/foreman' 2>/dev/null || echo ended)" "here set --idle 2d --into deep ended"
claim "naught of one that went is left" "$(crew_tmux list-sessions -F '#{session_name}' | grep -cE '^gadget_(ended|up|crashed|cut|cold)/') $(gx -C "$gadget" worktree list | grep -cE 'gadget\.(ended|up|crashed|cut|cold) ') $(gx -C "$gadget" branch --list ended up crashed cut cold | wc -l)" "0 0 0"

freeze get --name gadget.up; claim "one that went says who put it down, and its way back" "$? · $(grep -c 'by `set --idle 2d --into deep`' "$fixture/out") · $(grep -c 'rethaw --name gadget.up --mode apply' "$fixture/out")" "0 · 1 · 1"
sweep --skip gadget.kept --mode apply; claim "again: only the refused are tried" "$? · $(grep -oE '[0-9]+ of [0-9]+ · gadget\.[a-z]+' "$fixture/out" | sed 's/.* · //' | sort | paste -sd' ')" "2 · gadget.stray gadget.turn gadget.typed"; snap apply.again
( rethaw_main --name gadget.up --mode apply ) >"$fixture/out" 2>&1
claim "one comes back, the same crew, each seat up" "$? · $(diff <(printf '%s\n' "$was_up") <(crew_digest gadget.up) | grep -vc '/projects/p/\|^[0-9,acd]*$\|^---$') · $(crew_up_count gadget.up)" "0 · 0 · 1 2"

######################################################################
echo "   it runs within a crew, or finds none to take"
######################################################################
cd "$(tree_of gadget.kept)"; sweep; cd "$HERE"; claim "from within one: that one is left alone, by name" "$(grep -c 'left alone: .*1 your own, gadget.kept' "$fixture/out")" 1
freeze set --idle 90d --into deep; claim "none sat still that long" "$?" 0; snap none

######################################################################
echo "   the words it is called with, each before any act"
######################################################################
grove_was="$(grove_whole)"
said=""
word() { local name="$1"; shift; freeze "$@"; claim "$name" "$? · $(diff <(printf '%s\n' "$grove_was") <(grove_whole) | head -n 3)" "2 · "; said+="## $name"$'\n'"$(crew_masked <"$fixture/out")"$'\n\n'; }
word "--skip names no crew here" set --idle 2d --into deep --skip gadget.kapt --mode apply
word "--idle is no time" set --idle soon --into deep
word "--name and --idle" set --name gadget.kept --idle 2d --into deep
word "neither" set --into deep
word "--skip with --name" set --name gadget.kept --skip gadget.up --into deep
word "no tier" set --idle 2d
word "a tier that is no way down" set --idle 2d --into live
word "no word of what to do" --idle 2d
play_snap_verify dir="$HERE/.play/permanent/prove.git-tree-freeze-sweep.snap" name=words actual="$said" || failed=1

######################################################################
echo "   a fault each crew would meet"
######################################################################
# a grove of idle crews alone
crews_down; viewer kill-server 2>/dev/null
for t in stray turn typed busy young unread kept; do rm -f "$(tree_of "gadget.$t")/$ACTOR_AMBIENT"/sessions/*.json; crew_sat "gadget.$t" 60; done
crew_sat gadget.stray $((3 * day)); crew_sat gadget.turn $((3 * day)); fat turn 300000
grove_was="$(grove_whole)"
STUB_LIST=5 GROVE_BACKUP_AWS_ERR="the endpoint reset the connection"; sweep --mode apply; rc=$?; STUB_LIST=0
claim "the backup is out of reach before it starts: no crew is touched" "$rc · $(diff <(printf '%s\n' "$grove_was") <(grove_whole) | head -n 3) · $(grep -c -e 'naught was changed' -e 'run this again' "$fixture/out")" "1 ·  · 2"; snap fault.before
eval "orig_$(declare -f crew_tmux)"
crew_tmux() { echo 'lost server' >&2; return 1; }; sweep --mode apply; rc=$?; eval "$(declare -f orig_crew_tmux | sed '1s/orig_//')"
claim "[freeze.i003] tmux does not answer, so no one can say who is at work: no crew is touched" "$rc · $(grep -c 'tmux did not answer' "$fixture/out") · $(grep -c -e 'naught was changed' -e 'run this again' "$fixture/out") · $(diff <(printf '%s\n' "$grove_was") <(grove_whole) | head -n 3)" "1 · 1 · 2 · "
mv "$gadget_origin" "$gadget_origin.away"; sweep --mode apply; rc=$?; mv "$gadget_origin.away" "$gadget_origin"
claim "their origin is silent: each is refused, live" "$rc · $(wheres stray turn) · $(grep -c 'its origin does not answer' "$fixture/out")" "2 · live live · 4"
STUB_PUT=3; sweep --mode apply; rc=$?; STUB_PUT=0
claim "a put is denied: the sweep ends there, and the next one is live" "$rc · $(wheres stray turn)" "2 · cold live"; snap fault.midway
sweep --mode apply; claim "the same line again: on from there, and both are deep" "$? · $(wheres stray turn)" "0 · deep deep"; snap fault.again

######################################################################
echo "   there is room for the pack of a small crew, and for none larger"
######################################################################
# the seat's other crews are young by now, so the queue is these four. the third is larger than the second, and is
#   at cold: it asks for no room, and gives some back
crew_make gadget.thin; crew_sat gadget.thin $((3 * day)); crew_make gadget.wide; fat wide 900000; crew_sat gadget.wide $((3 * day))
crew_make gadget.packed; head -c 1500000 /dev/urandom >"$(tree_of gadget.packed)/.temp/noise"; crew_sat gadget.packed $((3 * day)); freeze set --name gadget.packed --into cold --mode apply
idle_up broad $((3 * day)); fat broad 2400000
floor="$GROVE_BACKUP_DISK_FLOOR_KB"; GROVE_BACKUP_DISK_FLOOR_KB=0
df() { printf 'Filesystem 1024-blocks Used Available Capacity Mounted\nplay 4000000 3998000 2000 99%% /\n'; }
sweep --mode apply; rc=$?
claim "the small one goes, the next stops at cool, and a larger one keeps its clone: it is not put down in vain" \
  "$rc · $(wheres thin wide packed broad) · $(crew_up_count gadget.broad) · $(grep -c 'not begun: 1 crew' "$fixture/out") · $(grep -c 'those that went made room' "$fixture/out")" "2 · deep live deep live · 1 1 · 1 · 1"; snap fault.room
unset -f df; GROVE_BACKUP_DISK_FLOOR_KB="$floor"
sweep --mode apply; claim "the same line again, now that there is room: both are deep" "$? · $(wheres wide broad)" "0 · deep deep"

######################################################################
echo "   a fault of one alone, a lock that is taken, a cut"
######################################################################
crew_sat gadget.typed $((3 * day)); crew_sat gadget.busy $((3 * day)); fat busy 300000
clone_up gadget.young mechanic "$(uuid 92)" busy; crew_sat gadget.young $((3 * day))
eval "orig_$(declare -f crew_left_get)"
crew_left_get() { [[ "$3" == */gadget.typed ]] && echo "a trace: $3/.trace"; orig_crew_left_get "$@"; }
sweep --mode apply; rc=$?; eval "$(declare -f orig_crew_left_get | sed '1s/orig_//')"
claim "one 💥 and one ✋: the rest go, and it ends 1" "$rc · $(wheres typed busy young) · $(grep -c 'gadget.typed  at deep' "$fixture/out")" "1 · deep deep live · 1"; snap one-of-each

crews_down; rm -f "$(tree_of gadget.young)/$ACTOR_AMBIENT"/sessions/*.json; crew_sat gadget.young $((3 * day)); crew_sat gadget.unread $((3 * day))
# a human calls it up after the sweep read it, ahead of its turn
eval "orig_$(declare -f freeze_sweep_one)"
freeze_sweep_one() { clone_up gadget.young mechanic "$(uuid 93)" busy >&2; orig_freeze_sweep_one "$@"; }
sweep --skip gadget.unread --mode apply; rc=$?; eval "$(declare -f orig_freeze_sweep_one | sed '1s/orig_//')"
claim "[freeze.i003] one that came to work since the sweep read it: left alone, its clone up" "$rc · $(wheres young) · $(crew_up_count gadget.young) · $(grep -c 'at work by now: left alone' "$fixture/out")" "0 · live · 1 1 · 1"
crews_down; rm -f "$(tree_of gadget.young)/$ACTOR_AMBIENT"/sessions/*.json; crew_sat gadget.young $((3 * day))
eval "orig_$(declare -f freeze_facts_set)"
freeze_facts_set() { : >"$GROVE_BACKUP_RUN_TMP/facts.json"; freeze_stop 1 "a read of it failed"; }
sweep --skip gadget.unread --mode apply; rc=$?; eval "$(declare -f orig_freeze_facts_set | sed '1s/orig_//')"
claim "its facts cannot be read at its turn: it is in the report all the same, and it ends 1" "$rc · $(wheres young) · $(grep -c 'gadget.young · 💥 a read of it failed' "$fixture/out")" "1 · live · 1"
said="$(
  GROVE_BACKUP_RUN_TMP="$fixture/note"; mkdir -p "$GROVE_BACKUP_RUN_TMP"; cd "$GROVE_BACKUP_RUN_TMP" || exit 1
  : >facts.json; : >record.json; jq -nc '{ name: "gadget.x", path: "/x", kind: "worktree", tier: "live", target: "deep", idle: 9, own: 1, processes: [] }' >line.json
  FREEZE_TOUCHED=1 FREEZE_SWEEP_CLASS="" FREEZE_WHY="its packages would not go" FREEZE_FIX=() FREEZE_LET_GO=(); freeze_sweep_note 1 0 | jq -r '"\(.name) \(.how) at \(.tier)"'
)"
claim "one that stopped partway, and cannot be read since: no tier is claimed of it" "$said" "gadget.x partway at a tier that could not be read"
# another act has its lock until a word ends it, so a slow box changes no claim
lock_till() { # <command that says the other act is over>
  rm -f "$fixture/locked"
  ( crew_look gadget.young && grove_backup_crew_lock_set "$CREW_UNIT" grove-backup 0 && : >"$fixture/locked" && for _ in {1..1200}; do "$@" && break; sleep 0.1; done ) &
  for _ in {1..600}; do [[ -e "$fixture/locked" ]] && return; sleep 0.1; done
}
over() { [[ -e "$fixture/over" ]]; }
asked() { grep -q '⏳ under another act' "$fixture/out"; }
lock_till over; GROVE_BACKUP_CREW_LOCK_WAIT_SECS=1; sweep --skip gadget.unread --mode apply; rc=$?; : >"$fixture/over"
claim "its lock is taken, past the wait: untouched, named" "$rc · $(wheres young) · $(grep -c 'another act is on this crew' "$fixture/out")" "2 · live · 2"; wait
: >"$fixture/out"; lock_till asked; GROVE_BACKUP_CREW_LOCK_WAIT_SECS=60; sweep --skip gadget.unread --mode apply; rc=$?
claim "it is let go within the wait: it goes" "$rc · $(wheres young) · $(grep -c '⏳ under another act' "$fixture/out")" "0 · deep · 1"; wait

# a cut in the midst: a whole crew at each moment is another play's claim (dies-midway); here, that the line goes on
crew_sat gadget.kept $((3 * day)); fat kept 300000
CUT_AT=9 verb_cut freeze_main set --idle 2d --into deep --mode apply; claim "cut in the midst of its first crew" "$?" 137
freeze get --name gadget.unread; claim "a read names the one it was cut at: where it is, by what command, and its way back" "$? · $(grep -c 'set --idle 2d --into deep' "$fixture/out") · $(grep -c 'rethaw --name gadget.unread' "$fixture/out")" "0 · 1 · 1"; snap cut.get
sweep --mode apply; claim "the same line again: both are deep" "$? · $(wheres unread kept)" "0 · deep deep"

######################################################################
echo "   with no word but set: each idle crew, to the tier of its age"
######################################################################
crews_down
command rm -f "$(tree_of gadget.kept)" "$(tree_of gadget.turn)"
# those of the grove the play was given sit still for as long as they like: this claim is about ours alone
for t in widget.feat-x widget.spike; do gx -C "$clone" worktree remove --force "$(tree_of "$t")"; done
rm -rf "$clone" "$solo" "$dropped"
crew_make gadget.day; crew_sat gadget.day $((2 * day))
crew_make gadget.week; crew_sat gadget.week $((7 * day)); crew_make gadget.month; crew_sat gadget.month $((30 * day)); fat month 300000
crew_make gadget.aged; crew_sat gadget.aged $((20 * day)); freeze set --name gadget.aged --into cold --mode apply
crew_make gadget.fresh; crew_sat gadget.fresh $((5 * day)); freeze set --name gadget.fresh --into cold --mode apply
grove_was="$(grove_whole)"
freeze set; claim "by age, the plan" "$?" 0; snap age.plan
claim "it changes naught, and puts no tombstone" "$(diff <(printf '%s\n' "$grove_was") <(grove_whole) | head -n 3) · $(sits "$(tree_of gadget.kept)")" " · no"
freeze set --mode apply; claim "by age: cold past 3 days, deep past 14, and one at cold goes on to deep" "$? · $(wheres day week month aged fresh)" "0 · live cold deep deep cold"; snap age.apply
claim "each frozen one has its tombstone, and one that had lost its own has it again" \
  "$(for t in week month aged fresh kept turn; do sits "$(tree_of "gadget.$t")"; done | sort | uniq -c | awk '{ print $1, $2 }')" "6 tombstone"
claim "each says the line that calls it back, by its own name" "$(for t in week month aged fresh kept turn; do grep -c "rethaw --name acme/gadget.$t --mode apply\$" "$(tree_of "gadget.$t")"; done | paste -sd' ')" "1 1 1 1 1 1"
freeze set --mode apply; claim "again: naught to do, and no tombstone to put" "$? · $(grep -c 'tombstones:' "$fixture/out")" "0 · 0"; snap age.again
freeze set --skip gadget.day --until-free 1mb --mode apply; claim "with a room to reach that is there already" "$? · $(grep -c 'naught to do' "$fixture/out")" "0 · 1"
grove_backup_now() { echo $(( $(date -u +%s) + 10 * day )); }
freeze set --mode apply; claim "ten days on: the two at cold are deep, and the one that was at work is cold" "$? · $(wheres day week fresh)" "0 · cold deep deep"
read -ra line < <(tail -n 1 "$(tree_of gadget.week)" | grep -o 'git.tree.rethaw .*')
( rethaw_main "${line[@]:1}" ) >"$fixture/out" 2>&1
claim "the line a tombstone says, as it says it: that crew is back" "$? · $(wheres week)" "0 · live"

[[ "$failed" -ne 0 ]] && { echo "💥 MalfunctionError: a claim failed" >&2; exit 1; }
echo "🌲 all claims passed ✔"
