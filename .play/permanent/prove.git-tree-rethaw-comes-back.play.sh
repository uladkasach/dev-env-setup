#!/usr/bin/env bash
######################################################################
# .what = a frozen crew comes back whole, from every tier: each file as it was, and each clone in the duct and the
#   conversation it left, told what it slept through. and one that cannot is as it was, with its cause
#
# .why the freeze that puts each one down is the real verb: a crew laid by hand here would prove the fixture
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
trap 'cd "$HERE"; crews_down; chmod -R u+rwX "$fixture" 2>/dev/null; rm -rf "$fixture"' EXIT

failed=0
claim() { # <name> <got> <want>
  if [[ "$2" == "$3" ]]; then echo "   • $1 ✔"; else echo "   💥 MalfunctionError: $1 · got '$2', want '$3'" >&2; tail -n 14 "$fixture/out" >&2; failed=1; fi
}

echo "🌲 prove.git-tree-rethaw-comes-back"

# each case takes a whole crew down and up, so the parts of this play run side by side, each on a grove of its own
if [[ -z "${PLAY_SHARE:-}" ]]; then
  parts=(tiers seats refuses away install repo)
  for part in "${parts[@]}"; do PLAY_SHARE="$part" bash "${BASH_SOURCE[0]}" >"$fixture/share.$part" 2>&1 & done
  for part in "${parts[@]}"; do wait -n || failed=1; done
  for part in "${parts[@]}"; do grep -v '^🌲' "$fixture/share.$part"; grep -q '^🌲 all claims passed' "$fixture/share.$part" || failed=1; done
  crews_down() { :; }
  [[ "$failed" -ne 0 ]] && { echo "💥 MalfunctionError: a claim failed" >&2; exit 1; }
  echo "🌲 all claims passed ✔"
  exit 0
fi
part() { [[ "$PLAY_SHARE" == "$1" ]]; }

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
crew_seams_set
crew_duct_seam_set
set +o pipefail
CREW_END_WAIT_SECS=5 CREW_BOOT_WAIT_SECS=20

said=""
snap() { play_snap_verify dir="$HERE/.play/permanent/prove.git-tree-rethaw-comes-back.snap" name="$1" actual="$said" || failed=1; said=""; }
note() { said+="## $1"$'\n'"$(crew_masked <"$fixture/out" | sed -E 's#[0-9]{4}-[0-9]{2}-[0-9]{2}T[0-9]{6}Z#<when>#g; s#\b[0-9]{4}-[0-9]{2}-[0-9]{2}\b#<day>#g; s#--resume [0-9a-f-]{36}#--resume <session>#g')"$'\n\n'; }
freeze() { ( freeze_main set --name "$1" --into "$2" --mode apply ) >"$fixture/out" 2>&1 || { echo "   💥 MalfunctionError: the freeze of $1 to $2 failed" >&2; cat "$fixture/out" >&2; failed=1; }; }
rethaw() { local tree="$1"; shift; ( rethaw_main --name "$tree" "$@" ) >"$fixture/out" 2>&1; }
back() { rethaw "$@" --mode apply; }
has() { [[ -e "$1" || -L "$1" ]] && echo yes || echo no; }
frozen_of() { printf '%s/.local/share/grove-freeze/acme/gadget/%s' "$seat" "$1"; }
bucket_of() { printf '%s/grove=%s/bound=inside/user=%s/org=acme/repo=gadget/tree=%s' "$BUCKET" "${2:-grove-1}" "$ME" "$1"; }

session_a=0b7ef5f1-1c1b-4c5e-9f51-0123456789ab session_b=1c8ef5f1-1c1b-4c5e-9f51-0123456789ab
# .what = a crew with two clones and a window at rest, as a human leaves one
crew_up() { crew_make "$1" && clone_up "$1" mechanic "$session_a" && clone_up "$1" reviewer "$session_b" waiting && window_up "$1" foreman; } # <tree>

# .what = who is up in a crew: each clone as role:its session's first letters, and each window with a shell alone
who() { # <tree>
  local file pid name
  {
    for file in "$(tree_of "$1")"/.agent/.actors/*/brain/.claude/sessions/*.json; do
      [[ -f "$file" ]] && pid="$(jq .pid "$file")" && kill -0 "$pid" 2>/dev/null && jq -r '"\(.tmux | sub(":.*$"; "") | sub("^.*/"; "")):\(.sessionId[0:4])"' "$file"
    done
    while IFS=$'\t' read -r name pid; do [[ "$name" == "${1//[.:]/_}/"* && "$pid" == bash ]] && ! pgrep -P "$(crew_tmux display-message -p -t "=$name:" '#{pane_pid}')" >/dev/null && echo "${name##*/}"; done \
      < <(crew_tmux list-panes -a -F $'#{session_name}\t#{pane_current_command}' 2>/dev/null)
  } | sort -u | paste -sd' '
}
all_up="foreman mechanic:0b7e reviewer:1c8e"
talk_of() { printf '%s/%s/projects/p/%s.jsonl' "$(tree_of "$1")" "$ACTOR_AMBIENT" "$2"; } # <tree> <session>
told() { grep -c "called back" "$(talk_of "$1" "$2")"; }                                    # <tree> <session>
unlike() { diff <(printf '%s\n' "$1") <(crew_digest "$2" 2>&1) | head -n 4 | paste -sd'|'; } # <what it was> <tree>

if part tiers; then
######################################################################
echo "   from each tier, into warm and then live"
######################################################################
for tier in warm cool cold deep; do
  t="gadget.from-$tier"
  crew_up "$t"
  was="$(crew_digest "$t")"
  freeze "$t" "$tier"
  touch -d '40 days ago' "$(talk_of "$t" "$session_a")" 2>/dev/null
  rethaw "$t"; claim "$tier: its plan" "$?" 0; note "from $tier, the plan"
  claim "$tier: a plan boots no one" "$(crew_up_count "$t")" "0 0"
  back "$t" --into warm; claim "$tier → warm" "$? · $(crew_up_count "$t") · $(unlike "$was" "$t") · $(has "$(tree_of "$t")/node_modules/dep/index.js")" "0 · 0 0 ·  · yes"
  note "from $tier, into warm"
  claim "$tier: at warm it still reads as put down" "$(jq -r '.put_down.at != null' "$gadget/.git/worktrees/$t/grove-freeze.json")" true
  claim "$tier: naught of it under grove-freeze, and the bucket was told where it had it" "$(has "$(frozen_of "$t")") · $(find "$(bucket_of "$t")" -name rethaw.json 2>/dev/null | wc -l)" "no · $([[ "$tier" == deep ]] && echo 1 || echo 0)"
  back "$t"; claim "$tier → live, each in its own duct and conversation" "$? · $(who "$t")" "0 · $all_up"
  note "then into live"
  claim "$tier: each clone is told, once" "$(told "$t" "$session_a") $(told "$t" "$session_b")" "1 1"
  claim "$tier: no record of the freeze is left" "$(has "$gadget/.git/worktrees/$t/grove-freeze.json")" no
  back "$t"; claim "$tier: once more, naught to do" "$? · $(tail -n 1 "$fixture/out") · $(told "$t" "$session_a")" "0 ·    └─ it is at live already: naught to do · 1"
done
snap tiers
said="$(jq -r 'select(.type == "user") | .text' "$(talk_of gadget.from-deep "$session_a")" | sed -E 's/[0-9]{4}-[0-9]{2}-[0-9]{2}( [0-9:]+Z)?/<when>/g')"; snap told
claim "the time it slept is given back to its files" "$([[ "$(stat -c %Y "$(talk_of gadget.from-warm "$session_b")")" -ge "$(stat -c %Y "$(tree_of gadget.from-warm)/$ACTOR_AMBIENT/../../actor.json")" ]] && echo yes)" yes

echo "   [freeze.i005] deep to live in one line, then down and up again"
t=gadget.round
crew_up "$t"; was="$(crew_digest "$t")"
log="$(gx -C "$(tree_of "$t")" reflog --format='%H %gs' round)"
freeze "$t" deep
back "$t"; claim "deep → live" "$? · $(who "$t")" "0 · $all_up"; note "from deep, in one line"; snap live
claim "the log of its branch reads as it did" "$(gx -C "$(tree_of "$t")" reflog --format='%H %gs' round)" "$log"
was="$(crew_digest "$t")"
freeze "$t" deep
claim "frozen again: two addresses" "$(find "$(bucket_of "$t")" -mindepth 1 -maxdepth 1 -name 'freeze=*' | wc -l)" 2
back "$t" --into warm; claim "and back again, the same crew" "$? · $(unlike "$was" "$t")" "0 · "
fi

if part seats; then
######################################################################
echo "   [freeze.i008] who comes back, and how"
######################################################################
pid_of() { jq -r --arg s "$2" 'select(.sessionId == $s) | .pid' "$(tree_of "$1")/$ACTOR_AMBIENT"/sessions/*.json | tail -n 1; } # <tree> <session>

t=gadget.part; crew_up "$t"
mechanic="$(pid_of "$t" "$session_a")"
kill "$(pid_of "$t" "$session_b")"; sleep 0.3
back "$t"; claim "one up, one crashed: the crashed one alone is booted" "$? · $(who "$t") · $([[ "$(pid_of "$t" "$session_a")" == "$mechanic" ]] && echo 'the same')" "0 · $all_up · the same"; note "one of its clones had crashed"
claim "the one that ran is told naught" "$(told "$t" "$session_a") $(told "$t" "$session_b")" "0 1"

kill "$(pid_of "$t" "$session_a")" "$(pid_of "$t" "$session_b")"; sleep 0.3
back "$t"; claim "both crashed, and no freeze put them down: both" "$? · $(who "$t")" "0 · $all_up"; note "both had crashed"

t=gadget.stuck; crew_up "$t"; freeze "$t" cool
echo reviewer >"$fixture/boot.fail"
CREW_BOOT_WAIT_SECS=4 back "$t"; claim "a clone that will not boot: 💥 by name, and the other is up" "$? · $(who "$t")" "1 · foreman mechanic:0b7e reviewer"; note "a clone will not boot"
mechanic="$(pid_of "$t" "$session_a")"
rm "$fixture/boot.fail"
back "$t"; claim "run again: that one alone" "$? · $(who "$t") · $([[ "$(pid_of "$t" "$session_a")" == "$mechanic" ]] && echo 'the same')" "0 · $all_up · the same"

t=gadget.asks; crew_up "$t"; freeze "$t" warm
printf '  This session is 41 days old.\n\n ❯ 1. Resume from summary (instant, recommended)\n   2. Resume full session as-is\n   3. Don'"'"'t ask me again\n' >"$fixture/boot.ask"
back "$t"; claim "claude asks whether to go on: all of it, as it is" "$? · $(who "$t") · $(paste -sd' ' "$fixture/boot.keys")" "0 · $all_up · 2 2"
rm "$fixture/boot.ask"

t=gadget.kinds
crew_make "$t"
roles="$(tree_of "$t")/.agent/.actors/actor.via.roles=a1b2"
mkdir -p "$roles/brain/.claude/sessions" && printf '{ "roles": ["mechanic"], "rolesDelta": ["-driver"] }\n' >"$roles/actor.json"
ACTOR_AMBIENT="${roles#"$(tree_of "$t")/"}/brain/.claude" clone_up "$t" mechanic "$session_a"
crew_tmux set-environment -g PLAY_MODE bypassPermissions; clone_up "$t" reflector "$session_b"; crew_tmux set-environment -gu PLAY_MODE
crew_tmux set-environment -g PLAY_UNTYPED 1; clone_up "$t" scout 2d9ef5f1-1c1b-4c5e-9f51-0123456789ab; crew_tmux set-environment -gu PLAY_UNTYPED
: >"$fixture/rhx.calls"
freeze "$t" deep; back "$t"
claim "one under roles of its own, one that asked no human, one no one had typed to" "$? · $(who "$t" | sed -E 's/scout:[0-9a-f]{4}/scout:new/')" "0 · mechanic:0b7e reflector:1c8e scout:new"; note "three kinds of clone"
said+="## the lines typed"$'\n'"$(sort "$fixture/rhx.calls")"$'\n\n'

t=gadget.alone; crew_make "$t"; window_up "$t" foreman; freeze "$t" cool
back "$t"; claim "a window with a shell alone" "$? · $(who "$t")" "0 · foreman"; note "a foreman alone"

t=gadget.no-one; crew_make "$t"
back "$t"; claim "no one ever worked there" "$? · $(crew_up_count "$t")" "0 · 0 0"; note "no crew to boot"

t=gadget.older; crew_make "$t"
for n in 1 2 3; do
  id="${n}aaef5f1-1c1b-4c5e-9f51-0123456789ab"
  mkdir -p "$(dirname "$(talk_of "$t" "$id")")" && printf '{"type":"permission-mode","permissionMode":"plan"}\n{"type":"user","text":"hello"}\n' >"$(talk_of "$t" "$id")"
  jq -nc --arg p "$(tree_of "$t")" --arg s "$id" --argjson at "${n}000" '{ display: "hello", timestamp: $at, project: $p, sessionId: $s }' >>"$(tree_of "$t")/$ACTOR_AMBIENT/history.jsonl"
done
back "$t"; claim "closed with no record: its newest conversation, each other one named" "$? · $(who "$t")" "0 · mechanic:3aae"; note "no record of who was open"
snap seats
fi

if part refuses; then
######################################################################
echo "   what refuses it, and leaves it as it was"
######################################################################
crew_now() { find "$seat" "$BUCKET" -not -path "$STATE/*" -printf '%P %s\n' 2>/dev/null | grep -v -e '/\.git/index' | sort; }
refuses() { # <name> <rc> [<rethaw words>…]
  local name="$1" rc="$2" got
  shift 2
  crew_now >"$fixture/now.before"
  back "$t" "$@"
  got="$?"; crew_now >"$fixture/now.after"
  claim "$name, and all else is as it was" "$got · $(diff "$fixture/now.before" "$fixture/now.after" | grep '^[<>]' | grep -v -e "${BUT:-(none)}" | head -n 5)" "$rc · "; note "$name"
}
t=gadget.r; crew_up "$t"; was="$(crew_digest "$t")"; freeze "$t" deep
key="$(find "$(bucket_of "$t")" -mindepth 1 -maxdepth 1 -name 'freeze=*')"

STUB_LIST=5 GROVE_BACKUP_AWS_ERR="the endpoint reset the connection"; refuses "at deep, and the backup is out of reach" 1; STUB_LIST=0
claim "it says that naught was changed, and what to do next" "$(grep -c -e 'naught was changed' -e 'run this again' "$fixture/out")" 2
cp "$key/crew.json" "$fixture/crew.json"
jq '.seats[0].session = "--print"' "$fixture/crew.json" >"$key/crew.json"; refuses "a field of its record that no crew could have" 2; cp "$fixture/crew.json" "$key/crew.json"
STUB_CLASS=DEEP_ARCHIVE; refuses "in the slow archive" 2
STUB_RESTORE='ongoing-request="true"'; refuses "in the slow archive, its thaw under way" 2; STUB_CLASS=STANDARD STUB_RESTORE=None
GROVE_BACKUP_DISK_FLOOR_KB=99999999999999; refuses "too little room" 2; GROVE_BACKUP_DISK_FLOOR_KB=0
mv "$key/conversation.tar.gz" "$fixture/talk.gz"; refuses "one of its two files is not in the backup" 1; mv "$fixture/talk.gz" "$key/conversation.tar.gz"
cp "$key/contribution.tar.gz" "$fixture/whole.gz"; printf 'x' >>"$key/contribution.tar.gz"; refuses "what came down is not what its record names" 1; cp "$fixture/whole.gz" "$key/contribution.tar.gz"
STUB_GET=3; refuses "the backup lets no one read it" 2; STUB_GET=0
gx -C "$gadget" branch r origin/main; refuses "its branch is there, with other commits" 2; gx -C "$gadget" branch -q -D r
tombstone_out "$t"; crew_make gadget.r-2 && mv -T "$(tree_of gadget.r-2)" "$(tree_of "$t")" && gx -C "$gadget" worktree repair "$(tree_of "$t")" >/dev/null 2>&1
refuses "another tree at its path, that no freeze put down" 2
clone_up "$t" mechanic 3aaef5f1-1c1b-4c5e-9f51-0123456789ab; freeze "$t" warm
back "$t"; claim "another tree at its path, that a freeze put down: it wakes, and the deep one is named" "$? · $(who "$t") · $(has "$key/rethaw.json")" "0 · mechanic:3aae · no"; note "another tree at its path, that a freeze put down"
crews_down; gx -C "$gadget" worktree remove --force "$(tree_of "$t")"
back "$t" --into warm; claim "with none of them, it comes back, the same crew" "$? · $(unlike "$was" "$t")" "0 · "

echo "   its branch, at the same commit, checked out in another tree"
freeze "$t" cold
packed="$(frozen_of "$t")/packed/contribution.tar.gz"; cp -p "$packed" "$fixture/whole.gz"; printf 'x' >>"$packed"; refuses "at cold, its packed file is not the one its record names" 1; cp -p "$fixture/whole.gz" "$packed"
gx -C "$gadget" worktree add -q "$seat/elsewhere" r; refuses "from cold" 2
gx -C "$gadget" worktree remove --force "$seat/elsewhere"
freeze "$t" deep
gx -C "$gadget" branch r "$(jq -r .head_sha "$fixture/crew.json")" && gx -C "$gadget" worktree add -q "$seat/elsewhere" r; refuses "from deep" 2
gx -C "$gadget" worktree remove --force "$seat/elsewhere"
back "$t" --into warm; claim "and back" "$? · $(unlike "$was" "$t")" "0 · "

echo "   its packed file is torn, and the way back it prints is typed, line by line"
t=gadget.torn; crew_up "$t"; run; freeze "$t" cold; printf 'x' >>"$(frozen_of "$t")/packed/contribution.tar.gz"
back "$t"; claim "no line sends it back to the same refusal" "$? · $(grep -c 'the same line goes on' "$fixture/out")" "1 · 0"
mapfile -t lines < <(sed -nE 's/^ +(├|└)─ ((mkdir|cd) .*)$/\2/p' "$fixture/out")
# a line to copy names the one dir its verb runs from, and the play has no such dir
typed() {
  cd() { [[ "$1" == "$HOME/git/more/dev-env-setup" ]] || builtin cd "$@"; }
  rhx() { local verb="$1"; shift; case "$verb" in git.tree.backup.restore) restore_main "$@" ;; git.tree.rethaw) rethaw_main "$@" ;; *) return 1 ;; esac; }
  eval "$1"
}
rc=""; for line in "${lines[@]}"; do ( typed "$line" ) >"$fixture/out" 2>&1; rc+="$? "; done
claim "three lines, and the crew is back from its daily copy, the torn pack whole beside it" \
  "$rc· $(who "$t" | grep -o 'mechanic:....') · $(tail -n 1 "$(tree_of "$t")/src/quote.ts") · $(gx -C "$(tree_of "$t")" log -1 --format=%s) · $(has "$(frozen_of "$t")") · $(has "$seat/aside/$t.torn/packed/contribution.tar.gz")" \
  "0 0 0 · mechanic:0b7e · // an edit · a commit no one has seen · no · yes"; note "the last of the three lines"

echo "   the same of one in the backup: what its line lays aside is its last daily copy"
freeze "$t" deep
key="$(find "$(bucket_of "$t")" -mindepth 1 -maxdepth 1 -name 'freeze=*')"
printf 'x' >>"$key/contribution.tar.gz"
back "$t"; claim "torn in the backup: no line says it goes on from there" "$? · $(grep -c 'the same line goes on' "$fixture/out")" "1 · 0"
line="$(sed -nE 's/^.* can be laid aside: (cd .*)$/\1/p' "$fixture/out")"
( typed "$line" ) >"$fixture/out" 2>&1
claim "its line is typed: the crew's files are aside, and it is at deep as it was" \
  "$? · $(tail -n 1 "$seat/aside/$t/src/quote.ts") · $(gx -C "$seat/aside/$t" log -1 --format=%s) · $(has "$key/crew.json") · $(has "$key/rethaw.json")" "0 · // an edit · a commit no one has seen · yes · no"; note "a deep one is torn, and its daily copy is laid aside"

echo "   two acts on one crew: the second waits, and reads again where it is"
t=gadget.twice; crew_up "$t"; freeze "$t" deep
eval "lock_as_ever$(declare -f grove_backup_crew_lock_set | sed '1s/^grove_backup_crew_lock_set//')"
# the first act goes, whole, as the second one waits for the lock
grove_backup_crew_lock_set() {
  [[ -n "${FIRST:-}" ]] || { lock_as_ever "$@"; return; }
  [[ "$3" != 0 ]] || { GROVE_BACKUP_CREW_LOCK_WHO="the first one"; return 1; }
  local first="$FIRST"; FIRST=""
  ( eval "$first" ) >"$fixture/first" 2>&1 || cat "$fixture/first" >&2
  lock_as_ever "$@"
}
FIRST="rethaw_main --name $t --mode apply" back "$t"; claim "two rethaws: the second finds it live" "$? · $(tail -n 1 "$fixture/out") · $(who "$t")" "0 ·    └─ it is at live already: naught to do · $all_up"
FIRST="freeze_main set --name $t --into deep --mode apply" freeze "$t" deep; claim "two freezes to deep: the second finds it there" "$(grep -c 'it is at deep already: naught to do' "$fixture/out") · $(find "$(bucket_of "$t")" -mindepth 1 -maxdepth 1 -name 'freeze=*' | wc -l)" "1 · 2"
back "$t" --into warm; ( FIRST="freeze_main set --name $t --into deep --mode apply"; freeze_main set --name "$t" --into warm --mode apply ) >"$fixture/out" 2>&1
claim "a freeze to warm that waited on one to deep: refused, and it says the crew is at deep" "$? · $(grep -c 'is at deep already, below warm' "$fixture/out")" "2 · 1"

echo "   a commit that no one has any more"
t=gadget.lost
# origin's main had a commit as the crew was packed, so its pack leans on it; then main is made anew without it
gx -C "$gadget" commit -q --allow-empty -m 'a base' && gx -C "$gadget" push -q origin main 2>/dev/null
gx clone -q "$gadget_origin" "$fixture/another" 2>/dev/null
crew_make "$t"; was="$(crew_digest "$t")"
freeze "$t" deep
gx -C "$gadget_origin" update-ref refs/heads/main refs/heads/main~1; gx -C "$gadget_origin" reflog expire --expire=now --all; gx -C "$gadget_origin" gc -q --prune=now
gx -C "$gadget" fetch -q --prune; gx -C "$gadget" reset -q --hard origin/main; rm -f "$gadget/.git/ORIG_HEAD" "$gadget/.git/FETCH_HEAD"; gx -C "$gadget" reflog expire --expire=now --all; gx -C "$gadget" gc -q --prune=now
# its commits were unpacked into the clone to be checked. no ref names them, so git's own gc lets them go
BUT='\.git/objects/pack/pack-' refuses "neither the clone beside it nor origin has a commit of it" 1
read -ra line < <(grep -oE 'git push origin [0-9a-f]{40}:[^ ,]+' "$fixture/out")
gx -C "$fixture/another" "${line[@]:1}" 2>/dev/null; back "$t" --into warm
claim "the line it gives, typed in a clone that has it, and then the same line again: the same crew" "$? · $(unlike "$was" "$t")" "0 · "

echo "   the words it is called with"
t=gadget.r
refuses "a tier that is no way up" 2 --into cool
t=gadget.none; refuses "no crew of that name" 2
snap refuses
fi

if part away; then
######################################################################
echo "   the backup is out of reach, or takes no word"
######################################################################
silent() { STUB_LIST=5 GROVE_BACKUP_AWS_ERR="the endpoint reset the connection"; }
for tier in warm cool cold; do
  t="gadget.away-$tier"; crew_up "$t"; was="$(crew_digest "$t")"; freeze "$t" "$tier"
  silent; back "$t" --into warm; claim "$tier: as asked, with a word that no deep one was looked for" "$? · $(unlike "$was" "$t") · $(grep -c '🌙 the backup is out of reach' "$fixture/out")" "0 ·  · 1"; STUB_LIST=0
  [[ "$tier" == warm ]] || note "from $tier, the backup out of reach"
done

t=gadget.begun; crew_up "$t"; was="$(crew_digest "$t")"; freeze "$t" cold; : >"$(frozen_of "$t")/put-begun"
silent; back "$t"; claim "at cold, and its put had begun: laid, at cool, and it says so" "$? · $(unlike "$was" "$t") · $(crew_up_count "$t") · $(has "$(frozen_of "$t")/packed")" "1 ·  · 0 0 · yes"; note "its put had begun, the backup out of reach"; STUB_LIST=0
back "$t"; claim "once it answers, the same line goes on" "$? · $(who "$t") · $(has "$(frozen_of "$t")")" "0 · $all_up · no"; note "then it answers"

t=gadget.denied; crew_up "$t"; was="$(crew_digest "$t")"; freeze "$t" deep
STUB_PUT=3; back "$t"; claim "from deep, puts denied: laid, at cool, the grant named" "$? · $(unlike "$was" "$t") · $(crew_up_count "$t")" "2 ·  · 0 0"; note "from deep, puts denied"
printf 'work since\n' >>"$(tree_of "$t")/notes.md"; was="$(crew_digest "$t")"
back "$t"; claim "work done in it since is as it was" "$? · $(unlike "$was" "$t")" "2 · "
STUB_PUT=0; run; STUB_PUT=3; claim "and a pass backs it up" "$(tar -xzOf "$(find "$(bucket_of "$t")" -maxdepth 1 -name '*.tar.gz' | sort | tail -n 1)" --wildcards '*notes.md' 2>/dev/null | tail -n 1)" "work since"
STUB_PUT=0
back "$t"; claim "once it takes the word, the same line goes on" "$? · $(who "$t") · $(tail -n 1 "$(tree_of "$t")/notes.md") · $(find "$(bucket_of "$t")" -name rethaw.json | wc -l)" "0 · $all_up · work since · 1"
t=gadget.denied-cold; crew_up "$t"; freeze "$t" cold
STUB_PUT=3; back "$t"; claim "from cold, puts denied: as asked, for it owes the bucket no word" "$? · $(who "$t")" "0 · $all_up"; STUB_PUT=0

echo "   a grove that replaced the first"
t=gadget.moved; crew_up "$t"; was="$(crew_digest "$t")"; freeze "$t" deep
printf 'grove-2\n' >"$fixture/etc/name"; printf 'grove-1\n' >"$fixture/etc/predecessor"
back "$t"; claim "its crew comes back there" "$? · $(who "$t")" "0 · $all_up"; note "on the grove that replaced the first"
claim "the word goes to the new grove's own address, and none to the old" "$(find "$(bucket_of "$t" grove-1)" -name rethaw.json 2>/dev/null | wc -l) $(find "$(bucket_of "$t" grove-2)" -name rethaw.json 2>/dev/null | wc -l)" "0 1"
rethaw "$t" --into warm; claim "and it is asked of both: it is deep no more" "$? · $(grep -c deep "$fixture/out")" "0 · 0"
snap away
fi

if part install; then
######################################################################
echo "   an install that fails, or was cut"
######################################################################
lock_of() { cat "$(tree_of "$1")/pnpm-lock.yaml"; }
t=gadget.behind; crew_up "$t"
printf '{ "name": "gadget", "dependencies": { "x": "1" } }\n' >"$(tree_of "$t")/package.json"; printf '# mine\n' >>"$(tree_of "$t")/pnpm-lock.yaml"
was="$(crew_digest "$t")"; freeze "$t" deep
cat >"$fixture/pnpm.act" <<'ACT'
# pnpm's own shape: a thin space on each side of the error's name
[[ "$*" == *--no-frozen-lockfile* ]] || { printf '\xe2\x80\x89ERR_PNPM_OUTDATED_LOCKFILE\xe2\x80\x89 Cannot install with frozen-lockfile\n'; exit 1; }
printf 'lockfileVersion: 9\nwritten by an install\n' >pnpm-lock.yaml; mkdir -p node_modules/dep; exit 0
ACT
back "$t" --into warm; claim "its lockfile is behind its package.json: 🌙, and the crew's own lockfile stays" "$? · $(unlike "$was" "$t")" "0 · "; note "the first try fails, into warm"
freeze "$t" cool; back "$t"; claim "each clone is told" "$? · $(grep -c 'went on with no scripts' "$(talk_of "$t" "$session_a")")" "0 · 1"; note "the first try fails, into live"

t=gadget.both; crew_up "$t"; printf '# mine\n' >>"$(tree_of "$t")/pnpm-lock.yaml"; was="$(crew_digest "$t")"; freeze "$t" cold
printf '[[ "$*" == *--no-frozen-lockfile* ]] && printf "torn" >pnpm-lock.yaml; mkdir -p node_modules/half; echo "ERR_PNPM_FETCH_404  the registry has no x"; exit 1\n' >"$fixture/pnpm.act"
back "$t"; claim "both tries fail: 💥 with the install's own error, its files laid, no one up" "$? · $(unlike "$was" "$t") · $(crew_up_count "$t")" "1 ·  · 0 0"; note "both tries fail"
rm "$fixture/pnpm.act"
back "$t"; claim "run again: on from the install, though a half node_modules was there" "$? · $(who "$t") · $(has "$(tree_of "$t")/node_modules/dep/index.js")" "0 · $all_up · yes"

t=gadget.login; crew_up "$t"; was="$(crew_digest "$t")"; freeze "$t" cool
printf 'mkdir -p node_modules/half; echo "ERR_PNPM_FETCH_401  GET https://registry.example.com/x: Unauthorized - 401"; exit 1\n' >"$fixture/pnpm.act"
back "$t"; claim "its login lapsed: ✋, for the human to renew it, its files laid, no one up" "$? · $(unlike "$was" "$t") · $(crew_up_count "$t")" "2 ·  · 0 0"; note "the registry refuses its login"
rm "$fixture/pnpm.act"
back "$t"; claim "once it is renewed, the same line goes on" "$? · $(who "$t")" "0 · $all_up"

t=gadget.cut; crew_up "$t"; printf '# mine\n' >>"$(tree_of "$t")/pnpm-lock.yaml"; mine="$(lock_of "$t")"; freeze "$t" warm
gd="$gadget/.git/worktrees/$t"
cp "$(tree_of "$t")/pnpm-lock.yaml" "$gd/install-begun"; printf 'a human wrote this one since\n' >"$(tree_of "$t")/pnpm-lock.yaml"
back "$t"; claim "its second try was cut: the crew's own lockfile is back, and the one that was there is kept" \
  "$? · $([[ "$(lock_of "$t")" == "$mine" ]] && echo mine) · $(cat "$(tree_of "$t")"/.temp/pnpm-lock.*.yaml) · $(has "$gd/install-begun")" "0 · mine · a human wrote this one since · no"; note "a second try was cut"

t=gadget.built; crew_up "$t"; printf '{ "name": "gadget", "scripts": { "build": "x" } }\n' >"$(tree_of "$t")/package.json"
was="$(crew_digest "$t")"; freeze "$t" cool
cat >"$fixture/pnpm.act" <<'ACT'
mkdir -p node_modules/dep; [[ "$*" == *--ignore-scripts* || -e node_modules/built ]] && exit 0
printf '+ helpful-errors 1.7.3\nIgnored build scripts: @acme/error-fns\nMalfunctionError: no dist to link from\n'; exit 1
ACT
printf 'echo "src/a.ts(1,1): error TS2322"; exit 1\n' >"$fixture/pnpm.build"
back "$t" --into warm; claim "its install needs its build, and that fails: 🌙, with the error, and no package's name" "$? · $(unlike "$was" "$t") · $(grep -c 'no scripts: MalfunctionError: no dist' "$fixture/out")" "0 ·  · 1"
freeze "$t" cool; printf ': >node_modules/built\n' >"$fixture/pnpm.build"
back "$t"; claim "its install needs its build: built, then installed whole" "$? · $(has "$(tree_of "$t")/node_modules/built") · $(grep -c 'no scripts' "$fixture/out")" "0 · yes · 0"; note "its install needs its build"
rm "$fixture/pnpm.act" "$fixture/pnpm.build"

t=gadget.prepare; crew_up "$t"; freeze "$t" cool
printf 'printf "// by prepare\\n" >>src/quote.ts; printf "made\\n" >made.md; mkdir -p node_modules/dep; sleep 200 & exit 0\n' >"$fixture/pnpm.act"
back "$t"; claim "its own prepare writes a file: named, and the clones told" "$? · $(grep -c 'the install changed: made.md' "$(talk_of "$t" "$session_a")")" "0 · 1"; note "its own prepare writes a file"
began="$SECONDS"; back "$t"; claim "a daemon its install left has no lock of ours" "$? · $([[ $((SECONDS - began)) -lt 20 ]] && echo 'at once')" "0 · at once"
snap install
fi

if part repo; then
######################################################################
echo "   its repo's clone, and its neighbors"
######################################################################
t=gadget.beside; crew_up "$t"; was="$(crew_digest "$t")"; freeze "$t" deep
printf 'x\n' >>"$gadget/package.json"; gx -C "$gadget" stash -q; printf 'a neighbor line\n' >>"$gadget/.git/info/exclude"
mv "$gadget_origin" "$gadget_origin.away"
back "$t" --into warm; claim "origin is silent, and the clone beside it has what it needs" "$? · $(unlike "$was" "$t")" "0 · "
mv "$gadget_origin.away" "$gadget_origin"
claim "a neighbor's stash and excludes are as they were" "$(gx -C "$gadget" stash list | wc -l) · $(tail -n 1 "$gadget/.git/info/exclude")" "1 · a neighbor line"

t=gadget.vendor; crew_up "$t"
vendor="$(tree_of "$t")/vendor/lib"
mkdir -p "$vendor" && gx -C "$vendor" init -q && printf 'v\n' >"$vendor/v.txt" && gx -C "$vendor" add v.txt && gx -C "$vendor" commit -qm v
printf '#!/bin/sh\necho hook\n' >"$vendor/.git/hooks/pre-commit" && chmod +x "$vendor/.git/hooks/pre-commit"
gx -C "$vendor" config core.fsmonitor "touch $fixture/ran"
freeze "$t" cold; back "$t" --into warm
claim "a repo within it: its hook and its odd key come back with no force, and are named" "$? · $([[ -x "$vendor/.git/hooks/pre-commit" ]] && echo armed) · $(gx -C "$vendor" config --get core.fsmonitor) · $(grep -c "touch $fixture/ran" "$vendor/.git/config")" "0 ·  ·  · 1"; note "a repo within it"
claim "and no act of ours ran what its config names" "$(has "$fixture/ran")" no

crews_down
t=gadget.absent; crew_up "$t"; was="$(crew_digest "$t")"
u=gadget.absent-2; crew_make "$u"; was_u="$(crew_digest "$u")"
freeze "$t" deep; freeze "$u" deep
for tree in gadget.beside gadget.vendor; do gx -C "$gadget" worktree remove --force "$(tree_of "$tree")"; done
rm -rf "$gadget"
( rethaw_main --name "$t" --into warm --mode apply ) >"$fixture/out.t" 2>&1 & one=$!
( rethaw_main --name "$u" --into warm --mode apply ) >"$fixture/out.u" 2>&1 & two=$!
wait "$one"; rc="$?"; wait "$two"; rc="$rc $?"
cat "$fixture/out.t" "$fixture/out.u" >"$fixture/out"
claim "the repo's clone is absent, and two of its crews are called back at once: both, over one clone" "$rc · $(unlike "$was" "$t") · $(unlike "$was_u" "$u") · $(gx -C "$gadget" worktree list | wc -l)" "0 0 ·  ·  · 3"
cp "$fixture/out.t" "$fixture/out"; note "the repo's clone is absent"
# a neighbor's git has the clone's config for a moment, as the crew is called back
freeze "$u" cold; gx -C "$gadget" config --remove-section "branch.${u#gadget.}" 2>/dev/null
: >"$gadget/.git/config.lock"; ( sleep 4; rm -f "$gadget/.git/config.lock" ) &
back "$u" --into warm
claim "another git has the clone's config locked for 4 seconds: it waits, and the crew is back" "$? · $(unlike "$was_u" "$u")" "0 · "
: >"$gadget/.git/config.lock"; ( sleep 6; rm -f "$gadget/.git/config.lock" ) &
freeze "$u" deep
claim "the same, as it is frozen to deep: naught of its branch is left there" "$(gx -C "$gadget" config --get-regexp "^branch\.${u#gadget.}\." | wc -l)" 0
snap repo
fi

[[ "$failed" -ne 0 ]] && { echo "💥 MalfunctionError: a claim failed" >&2; exit 1; }
echo "🌲 all claims passed ✔"
exit 0
