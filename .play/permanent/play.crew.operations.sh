#!/usr/bin/env bash
######################################################################
# .what = crews to put down and call back: a repo, its trees, and in each a clone at work in a window
#
# .why  = the freeze, the rethaw, and the journey each act on a whole crew. one home for how one is made, so
#         each play meets the same one
#
# .how  = a play sources play.grove.operations.sh, then this, then the verb it proves. it gives back
#         crew_make · clone_up · clone_say · window_up · crews_down · crew_digest, and `gadget`, the repo
#
# guarantee:
#   - the tmux server is the play's own, on a socket under $fixture; the box's own is never asked
#   - `claude` is a stand-in: it writes the records claude writes, and waits
######################################################################

# .what = this box, as the verb asks for it: the play's own tmux server, its own /tmp, a pnpm that only notes
#   that it was called, and a label on an object as a file beside it
# .why called again by a play once it has the verb: the verb declares some of these itself
crew_seams_set() {
  # a socket's path must be short, and a play's fixture dir is
  crew_tmux() { env -u TMUX -u TMUX_PANE TMUX_TMPDIR="$fixture" tmux -L play -f /dev/null "$@"; }
  crew_tmp_dir() { printf '%s/tmp' "$fixture"; }
  grove_backup_tag_set() { [[ "${STUB_TAG:-0}" -eq 0 ]] || return "$STUB_TAG"; printf '%s\n' "$2" >"$BUCKET/$1.tag"; }
}
crew_seams_set
mkdir -p "$fixture/tmp" "$fixture/bin"
# an install makes the packages a crew was made with. a play that wants another one writes $fixture/pnpm.act, and
#   that is run in its place, from the crew's dir; $fixture/pnpm.build is its build
cat >"$fixture/bin/pnpm" <<PNPM
#!/bin/bash
printf '%s\n' "\$*" >>"$fixture/pnpm.calls"
[[ "\$1" == run && -f "$fixture/pnpm.build" ]] && { source "$fixture/pnpm.build"; exit; }
[[ "\$1" == install ]] || exit 0
[[ -f "$fixture/pnpm.act" ]] && { source "$fixture/pnpm.act"; exit; }
mkdir -p node_modules/dep && printf 'dep\n' >node_modules/dep/index.js
PNPM
chmod +x "$fixture/bin/pnpm"
PATH="$fixture/bin:$PATH"

gadget="$seat/git/acme/gadget"
gadget_origin="$fixture/origin/gadget.git"
gx init -q --bare "$gadget_origin"
gx clone -q "$gadget_origin" "$gadget" 2>/dev/null
printf 'node_modules/\n.temp/\n.log/\n.env\n.agent/.actors/\n' >"$gadget/.gitignore"
printf '{ "name": "gadget", "dependencies": {} }\n' >"$gadget/package.json"
printf 'lockfileVersion: 9\n' >"$gadget/pnpm-lock.yaml"
mkdir -p "$gadget/src" && printf 'export const quote = 1;\n' >"$gadget/src/quote.ts"
gx -C "$gadget" add -A && gx -C "$gadget" commit -qm 'the gadget' && gx -C "$gadget" push -q origin main 2>/dev/null

ACTOR_AMBIENT=.agent/.actors/actor.via.repo=ambient/brain/.claude

# .what = one tree with a crew's whole life in it: a branch with a commit no one has seen, an edit, a file git
#   does not know, scratch, a login, a log, packages, and a conversation dir
crew_make() { # <tree>
  local tree="$seat/git/acme/_worktrees/$1" branch="${1#*.}"
  gx -C "$gadget" worktree add -q -b "$branch" "$tree" origin/main
  printf 'export const quote = 2;\n' >"$tree/src/quote.ts" && gx -C "$tree" commit -qam 'a commit no one has seen'
  printf '// an edit\n' >>"$tree/src/quote.ts"
  printf 'notes\n' >"$tree/notes.md"
  mkdir -p "$tree/.temp" "$tree/.log" "$tree/node_modules/dep" "$tree/$ACTOR_AMBIENT/sessions"
  printf 'scratch\n' >"$tree/.temp/plan.md"
  printf 'a log line\n' >"$tree/.log/run.log"
  printf 'TOKEN=fixture\n' >"$tree/.env"
  printf 'dep\n' >"$tree/node_modules/dep/index.js"
  printf '{ "roles": ["mechanic"], "rolesDelta": null }\n' >"$tree/.agent/.actors/actor.via.repo=ambient/actor.json"
}
tree_of() { printf '%s/git/acme/_worktrees/%s' "$seat" "$1"; }

# .what = what sits where a crew has its dir, by a read of the play's own: a dir, the tombstone a freeze leaves, or no
sits() { # <path>
  [[ -d "$1" ]] && { echo dir; return; }
  [[ -f "$1" ]] && head -n 1 "$1" | grep -q 'frozen, not lost' && { echo tombstone; return; }
  [[ -e "$1" || -L "$1" ]] && echo another || echo no
}
# .what = a hand deletes the tombstone of a crew, so another tree may take its place
tombstone_out() { [[ "$(sits "$(tree_of "$1")")" == tombstone ]] && command rm -f -- "$(tree_of "$1")"; } # <tree>

# the stand-in. its name in the process table is `claude`, as the real one's is
cat >"$fixture/bin/claude" <<'CLAUDE'
#!/bin/bash
# usage: claude <session id> [<status>] [<entrypoint>]
session="$1" status="${2:-idle}" entrypoint="${3:-cli}"
start="$(cut -d' ' -f22 "/proc/$$/stat")"
now="$(date +%s%3N)"
talk="$CLAUDE_CONFIG_DIR/projects/p/$session.jsonl"
mkdir -p "$CLAUDE_CONFIG_DIR/sessions" "$CLAUDE_CONFIG_DIR/projects/p"
# a conversation it left goes on, and is not begun again
[[ -s "$talk" || -n "${PLAY_UNTYPED:-}" ]] || printf '{"type":"permission-mode","permissionMode":"%s"}\n{"type":"user","text":"hello"}\n' "${PLAY_MODE:-plan}" >"$talk"
# with no newline at its end, as claude writes it
jq -ncj --argjson pid "$$" --arg start "$start" --arg status "$status" --argjson now "$now" --arg entry "$entrypoint" --arg session "$session" --arg tmux "${PLAY_SEAT:-}" \
  '{ pid: $pid, procStart: $start, status: $status, statusUpdatedAt: $now, startedAt: $now, entrypoint: $entry, sessionId: $session, tmux: $tmux, kind: "interactive" }' \
  >"$CLAUDE_CONFIG_DIR/sessions/$$.json.new" && mv "$CLAUDE_CONFIG_DIR/sessions/$$.json.new" "$CLAUDE_CONFIG_DIR/sessions/$$.json"
trap 'exit 0' TERM
# a server a clone starts, which outlives it
sleep 300 &
# each line typed to it is one line of its conversation
while IFS= read -r line; do jq -nc --arg text "$line" '{ type: "user", text: $text }' >>"$talk"; done
wait
CLAUDE
chmod +x "$fixture/bin/claude"

# the stand-in of `rhx enroll claude`: it picks the config dir as rhachet does, by how the clone is enrolled, and
#   notes the line it was given. a role named in $fixture/boot.fail does not come up. where $fixture/boot.ask is
#   there, it asks first what claude asks of a long conversation
cat >"$fixture/bin/rhx" <<RHX
#!/bin/bash
fixture="$fixture"
RHX
cat >>"$fixture/bin/rhx" <<'RHX'
printf '%s\n' "$*" >>"$fixture/rhx.calls"
[[ "$1 $2" == "enroll claude" ]] || exit 1
shift 2
dir="actor.via.repo=ambient" session="" role=""
while [[ $# -gt 0 ]]; do
  case "$1" in
    @*) dir="actor.via.slug=${1#@}"; shift; continue ;;
    --roles) dir="$(cd .agent/.actors && grep -lF "\"$2\"" actor.via.roles=*/actor.json | head -n 1)"; dir="${dir%/actor.json}" ;;
    --as) role="${2#@:}" ;;
    --resume) session="$2" ;;
    --permission-mode) export PLAY_MODE="$2" ;;
  esac
  shift 2
done
grep -qsx "$role" "$fixture/boot.fail" && { echo "error: $role has no such conversation"; exit 1; }
if [[ -f "$fixture/boot.ask" ]]; then
  cat "$fixture/boot.ask"
  IFS= read -rsn 1 key
  printf '%s\n' "$key" >>"$fixture/boot.keys"
  clear
fi
[[ -n "$session" ]] || { export PLAY_UNTYPED=1; session="$(cat /proc/sys/kernel/random/uuid)"; }
export CLAUDE_CONFIG_DIR="$PWD/.agent/.actors/$dir/brain/.claude" PLAY_SEAT="$(tmux display-message -p '#{session_name}:0.0')"
exec "$fixture/bin/claude" "$session"
RHX
chmod +x "$fixture/bin/rhx"

# .what = the window a rethaw opens, on the play's own server. with none of the verb's locks, as ductwork's is
crew_duct_seam_set() { crew_duct_open() { crew_free_run crew_tmux new-session -d -s "$(crew_window_name "$1" "$2")" -c "$1" 'exec bash --norc --noprofile'; }; }

# .what = a window of a crew, with a shell at rest
window_up() { # <tree> <role>
  crew_tmux new-session -d -s "${1//[.:]/_}/$2" -c "$(tree_of "$1")" 'exec bash --norc --noprofile'
  mkdir -p "$seat/.ductwork/ducts/$1" && printf '{}\n' >"$seat/.ductwork/ducts/$1/$2.json"
}

# .what = a clone at work in a window of its own, and wait until its record is there
clone_up() { # <tree> <role> <session id> [<status>] [<entrypoint>]
  local tree dir before
  tree="$(tree_of "$1")" dir="$ACTOR_AMBIENT"
  before="$(find "$tree/$dir/sessions" -name '*.json' | wc -l)"
  window_up "$1" "$2"
  crew_tmux send-keys -t "=${1//[.:]/_}/$2:" "CLAUDE_CONFIG_DIR='$tree/$dir' PLAY_SEAT='${1//[.:]/_}/$2:0.0' exec '$fixture/bin/claude' $3 ${4:-idle} ${5:-cli}" Enter
  for _ in {1..200}; do [[ "$(find "$tree/$dir/sessions" -name '*.json' | wc -l)" -gt "$before" ]] && return 0; sleep 0.05; done
  echo "   💥 MalfunctionError: the stand-in clone of $1 did not come up" >&2
  return 1
}

# .what = a crew that has sat still for this long: each sign of its work, moved back. a window has none of its own
#   where a clone runs
crew_sat() { # <tree> <secs>
  local dir file at=$(( $(grove_backup_now) - $2 ))
  dir="$(tree_of "$1")"
  [[ -d "$dir" ]] || dir="$seat/git/acme/$1"
  [[ ! -e "$dir/.git" ]] || sed -i -E "s/ [0-9]{9,} ([+-][0-9]{4}\t)/ $at \1/" "$(gx -C "$dir" rev-parse --absolute-git-dir)/logs/HEAD"
  find "$dir/.agent/.actors" -path '*/projects/*' -name '*.jsonl' -exec touch -d "@$at" {} + 2>/dev/null
  for file in "$dir/$ACTOR_AMBIENT"/sessions/*.json; do
    [[ -f "$file" ]] || continue
    jq -cj --argjson at "$(( at * 1000 ))" '.statusUpdatedAt = $at | .startedAt = $at' "$file" >"$file.new" && mv "$file.new" "$file"
  done
}

# .what = a freeze that is killed once its pack is whole, as it lets go of the tree
crew_freeze_cut() { # <tree>
  (
    mv() { [[ "$*" != *"/gone "*"/trash" ]] || builtin kill -9 "$BASHPID"; command mv "$@"; }
    freeze_main set --name "$1" --into deep --mode apply
  ) >"$fixture/out" 2>&1
  claim "a freeze of $1 is cut" "$([[ -d "$seat/.local/share/grove-freeze/acme/gadget/$1/gone" ]] && echo cut)" cut
}

# .what = one line typed in a window of a crew
crew_keys() { crew_tmux send-keys -t "=${1//[.:]/_}/$2:" "$3" Enter; sleep 0.3; } # <tree> <role> <line>

# .what = a verb's own text, less what differs by run and by box: for a snapshot
crew_masked() {
  # a line that says an act is still at work comes by the clock, and the pad after a size by how wide the size was
  sed -E -e '/ ⋯ /d' -e "s#$fixture#<fixture>#g" -e "s#claude-$(id -u)/#claude-<uid>/#g; s#${fixture//[^A-Za-z0-9]/-}-dead-$ME-#<home>-#g" -e "s#/$ME/#/<seat>/#g;s#as $ME\$#as <seat>#; s#user=$ME#user=<seat>#g" -e 's#pid [0-9]+#pid <pid>#g' \
    -e 's#[0-9.]+ (TB|GB|MB|KB|B)\b#<size>#g; s#<size> {3,}#<size>   #g' -e 's#\b[0-9a-f]{40}\b#<sha>#g; s#\b[0-9a-f]{12}\b#<sha>#g; s#\([0-9a-f]{8}\)#(<sha>)#g' -e 's#since [^ ]*Z#since <when>#g' -e 's#\b[0-9]+s\b#<secs>#g' \
    -e 's#(just now|(<secs>|[0-9]+m|[0-9]+ (second|minute)s?) ago)#<a while> ago#g; s# {3,}([0-9]+ uncommitted)#   \1#'
}

# .what = is each clone and window of a crew gone, and its record of what was open whole? prints "clones windows"
crew_up_count() { # <tree>
  local file up=0
  for file in "$(tree_of "$1")/$ACTOR_AMBIENT"/sessions/*.json; do
    [[ -f "$file" ]] && kill -0 "$(basename "$file" .json)" 2>/dev/null && up=$((up + 1))
  done
  printf '%s %s\n' "$up" "$(crew_tmux list-sessions -F '#{session_name}' 2>/dev/null | grep -c "^${1//[.:]/_}/")"
}

# .what = each process and window of the play's crews, ended
# .why its own reads run with no word of the fixture about them: they would end themselves
crews_down() { crew_tmux kill-server 2>/dev/null; sleep 0.1; local -x HOME=/ PATH=/usr/bin:/bin; { grep -lzs -F "$fixture" /proc/[0-9]*/environ || true; } | sed -n 's#^/proc/\([0-9]*\)/.*#\1#p' | grep -vx -e "$$" -e "$BASHPID" | xargs -r kill 2>/dev/null; return 0; }

# .what = what a crew must come back with, as one text: each file but what an install makes, its mode, its
#   bytes, and what git says of it
crew_digest() { crew_digest_at "$(tree_of "$1")"; } # <tree>
crew_digest_at() { # <the dir it sits in now>
  local tree="$1"
  (cd "$tree" && find . \( -name node_modules -o -name .log -o -name sessions \) -prune -o -path ./.git -prune -o -name .env -prune -o \( -type f -o -type l \) -printf '%m %l ' -exec sha256sum {} \; | sort -k3)
  gx -C "$tree" rev-parse HEAD && gx -C "$tree" symbolic-ref -q HEAD
  gx -C "$tree" status --porcelain=v1 --untracked-files=all
  gx -C "$tree" reflog --format='%H %gs'
}
