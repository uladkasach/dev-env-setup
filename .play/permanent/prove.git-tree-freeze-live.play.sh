#!/usr/bin/env bash
######################################################################
# .what = on a LIVE grove: one crew of its own, with a real claude in it, put down to each tier and called back,
#         then off the grove in one call and back. each time its files are equal, and claude is asked for a word
#         it was told before
#
# .why  = the other plays of the freeze prove its logic, over a stand-in clone and a dir that stands in for the
#         bucket. only this one shows that a real claude resumes, that real packages install, and that the real
#         bucket takes a crew and gives it back
#
# .how  = usage: rhx git.grove.send <grove> --reply --within 3600 --play prove.git-tree-freeze-live
#
# .the claims
#   the grant · this grove may write at its own address; where it may not, deep is not tried. it says too whether a
#     put under another grove's name is refused [freeze.a006]: no fault while this is the one remote grove there is
#   the ways down · warm, cool, cold, deep, each from live, in one call [freeze.i004]
#   the way back · each file, its mode, the branch, the commit no one pushed, and `.temp` are equal [freeze.i001];
#     the conversation goes on from its own bytes; the clone is in its own duct [freeze.i005], and knows the word
#
# guarantee:
#   - runs on the camper seat alone; declines, exit 2, on any other
#   - it makes one tree, dev-env-setup.freeze-live, with a branch no one pushes, and takes both away at its end.
#     a run that failed leaves them as they are, to be read; the next run says so, and touches naught
#   - it acts on no other crew
#   - 📌 the two files and the record of its deep stay in the bucket, marked frozen: no grove may delete there
######################################################################
set -uo pipefail

if [[ "$(id -un)" != camper ]]; then
  echo "🌙 prove.git-tree-freeze-live declines: $(id -un) is not the camper seat"
  echo "   run it there: rhx git.grove.send <grove> --reply --within 3600 --play prove.git-tree-freeze-live"
  exit 2
fi

NAME=dev-env-setup.freeze-live
BRANCH=freeze-live
# the code that was pushed is no git repo, so the crew is made from the clone
CODE="$HOME/git/more/dev-env-setup"
CLONE="$HOME/git/uladkasach/dev-env-setup"
TREE="$HOME/git/uladkasach/_worktrees/$NAME"
PACKED="$HOME/.local/share/grove-freeze/uladkasach/dev-env-setup/$NAME"
WINDOW="${NAME//[.:]/_}/mechanic"
WORD="kelp-$RANDOM"
failed=0
good() { echo "   • $1 ✔"; }
miss() { echo "   💥 MalfunctionError: $1"; failed=1; }
halt() { echo "   └─ ✋ ConstraintError: $1"; echo "      └─ $2"; exit 2; }
shown() { sed 's/^/   │ /' "$1"; }
# a run that cannot go on leaves its crew as it is, and says where
stop() { miss "$1"; echo "   └─ left as it is, to be read: $TREE"; echo "💥 MalfunctionError: prove.git-tree-freeze-live — a claim failed, named above"; exit 1; }

echo "🔬 prove.git-tree-freeze-live"
cd "$CODE" 2>/dev/null || halt "no checkout at $CODE" "rhx git.grove.provision boot <grove> --what 5.27.backup --mode apply"
[[ -d "$CLONE/.git" ]] || halt "no clone at $CLONE, to make a crew from" "git clone https://github.com/uladkasach/dev-env-setup.git $CLONE"
# shellcheck source=/dev/null
source /usr/local/lib/grove-backup/grove.backup.sh || halt "this grove has no backup engine yet" "from ground: rhx grove.provision --what 5.27.backup --mode apply"
[[ ! -e "$TREE" && ! -e "$PACKED" ]] \
  || halt "a run before this one left its crew" "read it, then: rhx git.tree.rethaw --name $NAME --into warm --mode apply, then git -C $CLONE worktree remove --force $TREE, then git -C $CLONE branch -D $BRANCH"
scratch="$(mktemp -d "$HOME/.cache/freeze-live.XXXXXX")" || halt "no scratch dir could be made in ~/.cache" "read its owner and its free disk"
trap 'rm -rf -- "$scratch"' EXIT

######################################################################
# the grant: may this grove write under another one's name? [freeze.a006]
# .how the hash sent cannot match. s3 asks the grant first and hashes the bytes after, so no object ever lands
######################################################################
grove_backup_reach_check yes || halt "$GROVE_BACKUP_CAUSE" "${GROVE_BACKUP_FIX:-read the last pass: rhx git.tree.backup.get}"
printf 'a probe that never lands\n' >"$scratch/probe"
put_asked() { # <a grove's name> → denied | admitted | landed | the error
  local key="grove=$1/$GROVE_BACKUP_BOUND_INSIDE/user=camper/org=probe/repo=probe/tree=freeze-probe/freeze=2000-01-01T000000Z/crew.json"
  grove_backup_aws s3:PutObject /dev/null s3api put-object --bucket "$GROVE_BACKUP_BUCKET" --key "$key" \
    --body "$scratch/probe" --checksum-algorithm SHA256 --checksum-sha256 "$(head -c 32 /dev/zero | base64)" && { echo landed; return; }
  case "$GROVE_BACKUP_AWS_ERR" in
    *AccessDenied*|*"(403)"*) echo denied ;;
    *BadDigest*|*hecksum*) echo admitted ;;
    *) printf '%s' "$GROVE_BACKUP_AWS_ERR" | sed -E 's/[0-9]{12}/<acct>/g; s#arn:[^ ]*#<arn>#g' | head -c 200 ;;
  esac
}
deep_may=1
own="$(put_asked "$GROVE_BACKUP_GROVE")"
other="$(put_asked freeze-live-is-no-grove)"
[[ "$own" == admitted ]] && good "this grove may write at a frozen crew's address of its own" || { miss "a put at this grove's own address: $own"; deep_may=0; }
[[ "$other" == denied ]] && good "[freeze.a006] a put under another grove's name is refused" \
  || echo "   • 🌙 [freeze.a006] a put under another grove's name is not refused: $other. so a second grove could swap a crew's files. owed by ahbode/infrastructure before there is one"

######################################################################
# the crew: a tree off main, its packages, a clone that was told a word, and a shell beside it
######################################################################
git -C "$CLONE" fetch -q origin main && git -C "$CLONE" worktree add -q -b "$BRANCH" "$TREE" origin/main || stop "the tree could not be made"
(cd "$TREE" && pnpm install --frozen-lockfile </dev/null) >"$scratch/install" 2>&1 || { shown <(tail -n 5 "$scratch/install"); stop "its packages did not install"; }
for role in mechanic foreman; do
  (cd "$TREE" && bash "$CODE/.agent/repo=.this/role=any/skills/duct.open.sh" --on "duct:///$NAME/$role" </dev/null) >"$scratch/open" 2>&1 \
    || { shown "$scratch/open"; stop "the duct of its $role did not open"; }
done

# .what = the record claude keeps of the one clone that runs here → its file; rc 1 where none is up
clone_record() {
  local file
  for file in "$TREE"/.agent/.actors/*/brain/.claude/sessions/*.json; do
    [[ -f "$file" ]] && kill -0 "$(jq -r .pid "$file")" 2>/dev/null && [[ "$(jq -r .entrypoint "$file")" == cli ]] && { printf '%s' "$file"; return 0; }
  done
  return 1
}
clone_talk() { local file; for file in "$TREE"/.agent/.actors/*/brain/.claude/projects/*/"$session.jsonl"; do [[ -f "$file" ]] && printf '%s' "$file"; done; }
clone_window_shown() { shown <(tmux capture-pane -p -t "=$WINDOW:" 2>/dev/null | grep . | tail -n 12); }
# .what = wait until the clone is at rest; where it is not in time, show its window
clone_await() { # <secs>
  local until=$(( SECONDS + $1 )) file
  while [[ "$SECONDS" -lt "$until" ]]; do
    file="$(clone_record)" && [[ "$(jq -r '.status // ""' "$file")" == idle ]] && return 0
    sleep 1
  done
  clone_window_shown
  return 1
}
# .what = say one line to the clone, and wait until it answers with this text
# .why the text, never "the next answer": a clone just called back may still answer what the rethaw told it
clone_answers() { # <line> <text>
  local talk before=0 until
  talk="$(clone_talk)"
  [[ -n "$talk" ]] && before="$(wc -l <"$talk")"
  printf '%s' "$1" | tmux load-buffer -b freeze-live - && tmux paste-buffer -p -d -b freeze-live -t "=$WINDOW:" || return 1
  sleep 1
  tmux send-keys -t "=$WINDOW:" Enter
  until=$(( SECONDS + 180 ))
  while [[ "$SECONDS" -lt "$until" ]]; do
    sleep 2
    talk="$(clone_talk)"
    [[ -n "$talk" ]] && tail -n +"$((before + 1))" "$talk" | jq -r 'select(.type == "assistant") | .message.content[]? | select(.type == "text") | .text' 2>/dev/null | grep -ci -- "$2" >/dev/null && return 0
  done
  clone_window_shown
  return 1
}

tmux send-keys -t "=$WINDOW:" 'rhx enroll claude --as @:mechanic' Enter
clone_await 180 || stop "no claude came to rest in its mechanic's window"
session="$(jq -r .sessionId "$(clone_record)")"
clone_answers "remember this word: $WORD. it is asked of you later. answer with ok alone, and use no tool" ok || stop "claude did not answer when it was told the word"
good "a crew of its own: a tree, its packages, a shell, and a claude that was told a word"

# what a crew has in hand: a commit no one pushed, an edit that fails its own install, a new file, and scratch
printf 'a commit no one pushed\n' >"$TREE/freeze-live.md"
git -C "$TREE" add freeze-live.md && git -C "$TREE" -c user.name=freeze-live -c user.email=freeze-live@example.com commit -qm 'a commit no one pushed' || stop "its commit could not be made"
jq '.scripts.prepare = "exit 7"' "$TREE/package.json" >"$scratch/package.json" && cat "$scratch/package.json" >"$TREE/package.json"
printf 'a file git does not know\n' >"$TREE/freeze-live.notes.md"
mkdir -p "$TREE/.temp" && printf 'scratch\n' >"$TREE/.temp/plan.md"

# .what = all of it that must come back: each file with its mode and bytes, and what git says of it
# .why its conversations are apart: a clone that is up writes in them. they are compared from their start instead
# .why none of `.agent/.cache`: the hooks and the daemons of a clone that is up write in it, all the while
crew_digest() {
  (cd "$TREE" && find . \( -name node_modules -o -name .log -o -path ./.agent/.actors -o -path ./.agent/.cache \) -prune -o -path ./.git -prune -o -type f -printf '%m ' -exec sha256sum {} \; -o -type l -printf '%l %p\n' | sort -k3)
  git -C "$TREE" rev-parse HEAD && git -C "$TREE" symbolic-ref HEAD
  git -C "$TREE" status --porcelain=v1 --untracked-files=all
}

######################################################################
# down to a tier, and back
######################################################################
trip() { # <tier>
  local tier="$1" rc began="$SECONDS" down
  clone_await 60 || stop "claude was not at rest ahead of $tier"
  crew_digest >"$scratch/before"
  cp -- "$(clone_talk)" "$scratch/talk"
  rhx git.tree.freeze set --name "$NAME" --into "$tier" --mode apply </dev/null >"$scratch/out" 2>&1; rc=$?
  shown "$scratch/out"
  [[ "$rc" -eq 0 ]] || stop "$tier: the freeze ended with $rc"
  down=$(( SECONDS - began ))
  clone_record >/dev/null && stop "$tier: a clone still runs"
  [[ "$tier" =~ ^(warm|cool)$ || ! -d "$TREE" ]] || stop "$tier: its dir is still on this grove"
  [[ "$tier" =~ ^(warm|cool)$ ]] || grep -q -- "rethaw --name uladkasach/$NAME --mode apply\$" "$TREE" || stop "$tier: no tombstone where its dir was, or one that does not say the way back"
  [[ "$tier" != deep || ! -e "$PACKED" ]] || stop "deep: a packed copy is still on this grove"
  began="$SECONDS"
  rhx git.tree.rethaw --name "$NAME" --mode apply </dev/null >"$scratch/out" 2>&1; rc=$?
  shown "$scratch/out"
  [[ "$rc" -eq 0 ]] || stop "$tier: the rethaw ended with $rc"
  crew_digest >"$scratch/after"
  cmp -s "$scratch/before" "$scratch/after" || { shown <(diff "$scratch/before" "$scratch/after" | head -n 20); stop "$tier: what came back is not what went"; }
  good "$tier and back: each file, the branch, the commit, and .temp are equal. ${down}s down, $((SECONDS - began))s back"
  clone_await 180 || stop "$tier: claude did not come to rest"
  [[ "$(jq -r .sessionId "$(clone_record)")" == "$session" ]] || stop "$tier: another conversation is open than the one that left"
  [[ "$(jq -r '.tmux // ""' "$(clone_record)")" == "$WINDOW"* ]] || stop "$tier: its clone is not in its own duct"
  tmux has-session -t "=${WINDOW%/*}/foreman" 2>/dev/null || stop "$tier: its foreman's window did not come back"
  cmp -s -n "$(stat -c %s "$scratch/talk")" "$scratch/talk" "$(clone_talk)" || stop "$tier: its conversation does not begin with the bytes it had"
  clone_answers "which word were you asked to remember? answer with that word alone, and use no tool" "$WORD" || stop "$tier: claude was asked for its word, and did not say $WORD"
  good "$tier and back: the same claude, in its own duct, and it knows the word"
}
for tier in warm cool cold; do trip "$tier"; done
[[ "$deep_may" -eq 0 ]] && echo "   ├─ 🌙 deep was not tried: see the grant above"
[[ "$deep_may" -eq 1 ]] && trip deep

######################################################################
# what it made, gone
######################################################################
clone_await 60 || stop "claude was not at rest at the end"
rhx git.tree.freeze set --name "$NAME" --into warm --mode apply </dev/null >"$scratch/out" 2>&1 || { shown "$scratch/out"; stop "its clones could not be ended"; }
git -C "$CLONE" worktree remove --force "$TREE" && git -C "$CLONE" branch -q -D "$BRANCH" || stop "its tree could not be taken away"
good "its clones, its tree, and its branch are gone from this grove"

[[ "$failed" -eq 0 ]] || { echo "💥 MalfunctionError: prove.git-tree-freeze-live — a claim failed, named above"; exit 1; }
echo "🌲 prove.git-tree-freeze-live — each claim is true ✔"
