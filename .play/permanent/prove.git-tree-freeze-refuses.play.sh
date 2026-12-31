#!/usr/bin/env bash
######################################################################
# .what = each cause that refuses a freeze, one at a time: it says so, and the crew is as it was
#
# .why a crew put down is deleted from its grove. so all that no pack carries, and each clone still at work, must
#   stop it before the first act, and never halfway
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
  if [[ "$2" == "$3" ]]; then echo "   • $1 ✔"; else echo "   💥 MalfunctionError: $1 · got '$2', want '$3'" >&2; failed=1; fi
}

echo "🌲 prove.git-tree-freeze-refuses"

# shellcheck source=/dev/null
source "$HERE/.play/permanent/play.grove.operations.sh"
# shellcheck source=/dev/null
source "$HERE/.play/permanent/play.crew.operations.sh"
# shellcheck source=/dev/null
source "$HERE/.agent/repo=.this/role=any/skills/git.tree.freeze.sh"
# shellcheck source=/dev/null
source "$BUNDLE/grove.backup.frozen.acts.sh"
# shellcheck source=/dev/null
source "$HERE/.play/permanent/play.snap.operations.sh"
crew_seams_set
set +o pipefail
CREW_END_WAIT_SECS=5

said=""
snap() { play_snap_verify dir="$HERE/.play/permanent/prove.git-tree-freeze-refuses.snap" name="$1" actual="$said" || failed=1; said=""; }
freeze() { ( freeze_main "$@" ) >"$fixture/out" 2>&1; }

# .what = what a crew is, whole: its files, what git says, its clones and windows, and naught beside it
crew_whole() { # <tree>
  crew_digest "$1" 2>/dev/null
  crew_up_count "$1"
  find "$(tree_of "$1")" -printf '%P\n' 2>/dev/null | sort
  find "$seat/.local/share/grove-freeze" 2>/dev/null
}

# .what = one cause: set it up, ask for deep, and find the crew as it was. then once more with it cleared
refuses() { # <name> <tree> <tier> <rc>
  local before
  before="$(crew_whole "$2")"
  freeze set --name "$2" --into "$3" --mode apply
  claim "$1" "$? · $([[ "$(crew_whole "$2")" == "$before" ]] && echo 'as it was')" "$4 · as it was"
  said+="## $1"$'\n'"$(crew_masked <"$fixture/out")"$'\n\n'
}
goes() { freeze set --name "$1" --into deep; claim "$2" "$?" 0; }

######################################################################
echo "   [freeze.i003] whose each process, clone, and window is, from the tables alone"
######################################################################
t="$fixture/tables" x=/s/git/acme/_worktrees/a.x y=/s/git/acme/_worktrees/a_x
mkdir -p "$t"
# two trees whose names tmux writes alike
printf '%s\ta_x\n' "$x" "$y" >"$t/crews"
: >"$t/clients"
proc() { # <pid> <parent> <start> <comm> <cgroup> <cwd> [<command line>]
  printf '%s\t%s\t%s\t10\t%s\n' "$1" "$2" "$3" "$4" >>"$t/procs"
  printf '%s\t%s\n' "$1" "${7:-$4}" >>"$t/args"; printf '%s\t%s\n' "$1" "$5" >>"$t/cgroups"; printf '%s\tcwd\t%s\n' "$1" "$6" >>"$t/places"
}
pane() { printf '100\t%s\t%s\t%s\t%s\t%s\t%s\t/sock\t5\n' "$1" "$2" "$3" "$4" "$4" "$5" >>"$t/panes"; } # <pane> <session> <pid> <dir> <command>
proc 100 1 1 "tmux: server" user.slice "$x"
proc 101 100 2 zsh tmux-spawn-1.scope "$x";      pane %1 a_x/mechanic 101 "$x" claude
proc 102 101 7 claude tmux-spawn-1.scope "$x"
proc 103 1 8 node tmux-spawn-1.scope "$x"
proc 104 1 8 chrome init.scope "$x"
proc 105 1 8 node user.slice "$x";               printf '105\tTMUX\t/sock,100,0\n105\tTMUX_PANE\t%%1\n' >"$t/env"
proc 200 1 1 sshd session-3.scope /s;            proc 201 200 9 vim session-3.scope "$x"
proc 301 100 2 zsh tmux-spawn-3.scope /s;        pane %3 elsewhere/shell 301 /s zsh;  proc 302 301 9 sleep tmux-spawn-3.scope "$x"
proc 401 100 2 zsh tmux-spawn-4.scope "$y";      pane %4 a_x/foreman 401 "$y" zsh
# its clone crashed, and its pid is a neighbor's by now
proc 402 401 99 node tmux-spawn-4.scope "$y"
proc 500 1 1 node user.slice /s "node $x/node_modules/rhachet/startKeyrackDaemon.js"
for r in "102 7" "402 5"; do printf '%s/.agent/.actors/a/brain/.claude/sessions/%s.json\t%s\t%s\tidle\t1\t1\tcli\ts\ta_x/mechanic:0.0\n' "$x" "${r% *}" "${r% *}" "${r#* }"; done >"$t/records"
crew_lines_of "$t" 201 >"$t/lines"
whose() { awk -F'\t' -v c="$1" -v k="$2" '$2 == c && $1 == k { print (k == "P" ? $3 ":" $4 : k == "C" ? $3 ":" $4 : $3) }' "$t/lines" | sort | paste -sd' '; } # <crew> <kind of line>
claim "its shell, its clone, a server with no parent, a browser left over, and one its environment names" "$(whose "$x" P | tr ' ' '\n' | grep crew | paste -sd' ')" "101:crew 102:crew 103:crew 104:crew 105:crew"
claim "one of another window is a stray; the keyrack daemon that runs from its packages is told apart" "$(whose "$x" P | tr ' ' '\n' | grep -v crew | paste -sd' ')" "302:stray 500:keyrack"
claim "its clone is up, and the one whose pid is a neighbor's by now has crashed" "$(whose "$x" C)" "crashed:402 live:102"
claim "that neighbor's process is the neighbor's" "$(whose "$y" P)" "401:crew 402:crew"
claim "each window is of the tree it was opened in, though tmux writes both names alike" "$(whose "$x" S) · $(whose "$y" S)" "mechanic · foreman"
claim "the tmux server is no crew's" "$(grep -c -F $'\t100\t' "$t/lines")" 0
claim "a verb of another login, from within it" "$(grep -c "^X"$'\t'"$x" "$t/lines")" 1
crew_lines_of "$t" 1 >"$t/lines"
claim "the same process, where it is not the verb: a stray" "$(whose "$x" P | tr ' ' '\n' | grep -c '^201:stray$')" 1
# pnpm starts claude by a shell of its own: one with a record, then one with none
proc 106 101 6 claude tmux-spawn-1.scope "$x" "/bin/sh /s/pnpm/claude --resume s"
proc 107 106 7 claude.exe tmux-spawn-1.scope "$x" "/s/pnpm/claude.exe --resume s"
printf '%s/.agent/.actors/a/brain/.claude/sessions/107.json\t107\t7\tidle\t1\t1\tcli\ts\ta_x/mechanic:0.0\n' "$x" >>"$t/records"
proc 403 401 6 claude tmux-spawn-4.scope "$y" "/bin/sh /s/pnpm/claude"
proc 404 403 7 claude.exe tmux-spawn-4.scope "$y" "/s/pnpm/claude.exe"
crew_lines_of "$t" 1 >"$t/lines"
claim "the shell pnpm starts claude by is no clone of its own" "$(whose "$x" U)" ""
claim "a claude under one, with no record, is told by its own pid" "$(whose "$y" U)" 404
# tmux begun from a window of another: a window it has just opened is in its scope still, and so is the verb
printf '100\ttmux-spawn-9.scope\n' >>"$t/cgroups"
proc 601 100 2 zsh tmux-spawn-9.scope "$y";      pane %6 a_x/reviewer 601 "$y" zsh
proc 700 1 9 bash tmux-spawn-9.scope /s
crew_lines_of "$t" 700 >"$t/lines"
claim "[freeze.a002] a window that has just opened claims none of the scope tmux itself is in" "$(whose "$y" P) · $(grep -c '^X' "$t/lines")" "401:crew 402:crew 403:crew 404:crew 601:crew · 0"

######################################################################
echo "   what refuses, from the facts alone"
######################################################################
refusal() { # <name> <into> <facts, over a crew at rest> <what it must say, or naught>
  local got
  got="$(jq -nc '{ facts: ({ name: "a.b", org: "acme", repo: "a", tree: "a.b", kind: "worktree", path: "/s/git/acme/_worktrees/a.b", tier: "live", beside: "none", beside_branch: null, branch: "refs/heads/b",
    git_dir: "/g", put_down: null, record_why: null, in_way: false, self: false, now: 1800000000, modules: true, lockfile: true, clones: [], windows: [], strays: [], unread: [], keyrack: [] } | '"$3"'), engine: [] }' \
    | freeze_refusals_of_facts "$2" "cd <here> &&")"
  claim "$1" "$([[ -n "$got" ]] && jq -r .what <<<"$got")" "$4"
  [[ -z "$got" ]] || said+="## $1"$'\n'"$(jq -r '"✋ \(.what)", (.fix[] | "   ├─ \(.)")' <<<"$got")"$'\n\n'
}
clone='{ pid: 7, role: "mechanic", status: "idle", status_at: 1799990000000, entrypoint: "cli" }'
typed='[{ role: "mechanic", command: "claude", key: 1799999940 }]'
refusal "with no cause" deep '.' ""
refusal "a rethaw that was cut" warm '.tier = "rethaw unfinished"' "a rethaw of a.b was cut, and laid it in part"
refusal "a restore that was cut" warm '.tier = "restore unfinished"' "a restore of a.b was cut, and laid it in part"
refusal "another crew of its name, at cold" warm '.beside = "cold" | .beside_branch = "refs/heads/b-1"' "another crew of this name is frozen on this grove"
refusal "another crew of its name, at deep" deep '.beside = "deep" | .beside_branch = "refs/heads/b-1"' "another crew of this name is deep in the backup"
refusal "the same, into cold: it goes" cold '.beside = "deep"' ""
refusal "the keyrack daemon runs from its packages" cool '.keyrack = [500]' "the keyrack daemon of every crew here runs from its packages: pid 500"
refusal "the same, into warm: it goes" warm '.keyrack = [500]' ""
refusal "a clone in no window" warm '.clones = ['"$clone"' | .role = ""]' "a clone of it sits in no window of its own: pid 7"
refusal "typed a minute ago, and not sent" warm '.clones = ['"$clone"'] | .windows = '"$typed" "someone typed to its mechanic 1m ago, and naught was sent"
refusal "typed, and sent since: it goes" warm '.clones = ['"$clone"' | .status_at = 1799999950000] | .windows = '"$typed" ""
refusal "two causes: the first alone is told" deep '.strays = [{ pid: 9, args: "vim", why: "of a login or a service" }] | .keyrack = [500]' "a stray works in it: pid 9, \`vim\`, of a login or a service"
refusal "at cool, put down, into warm: that is up" warm '.tier = "cool" | .put_down = {}' "a.b is at cool already, below warm"
refusal "one that never had its packages, into warm: it goes" warm '.tier = "cool"' ""
snap refusals.facts

######################################################################
echo "   [freeze.i006] what no pack carries: each stops it before a clone ends"
######################################################################
r=gadget.feat-r
rdir="$(tree_of "$r")"
crew_make "$r"
clone_up "$r" mechanic 0b7ef5f1-1c1b-4c5e-9f51-0123456789ab
gd="$gadget/.git/worktrees/$r"
goes "$r" "with none of them, it goes"

gx -C "$rdir" branch side HEAD~1 && gx -C "$rdir" rev-parse side >"$gd/MERGE_HEAD"
refuses "a merge in hand" "$r" deep 2; rm "$gd/MERGE_HEAD"
mkdir "$gd/rebase-merge" && : >"$gd/rebase-merge/done"
refuses "a rebase in hand" "$r" deep 2
goes_cool() { freeze set --name "$r" --into cool; claim "$1" "$?" 0; }
goes_cool "cool keeps the tree, so it asks for none of these"
rm -r "$gd/rebase-merge"

ln -s /etc/hostname "$gd/notes"; refuses "a link in its git dir" "$r" deep 2; rm "$gd/notes"
printf 'ghp_%s\n' "$(printf 'a%.0s' {1..36})" >"$gd/notes"; refuses "a token in its git dir" "$r" deep 2; rm "$gd/notes"
printf '[core]\n\tpager = less\n' >"$gd/config.worktree"; refuses "a git config of this one worktree" "$r" deep 2; rm "$gd/config.worktree"
printf 'work\n' >"$gd/worktree.exclude" && printf '[core]\n\texcludesFile = %s/worktree.exclude\n' "$gd" >"$gd/config.worktree"
mkdir "$gd/aside" && printf 'set aside\n' >"$gd/aside/work.patch"
goes "$r" "a list of what git passes over, and a file a tool left there: both ride"
rm -r "$gd/worktree.exclude" "$gd/config.worktree" "$gd/aside"

gx -c protocol.file.allow=always -C "$rdir" submodule add -q "$gadget_origin" sub 2>/dev/null
refuses "a submodule" "$r" deep 2
gx -C "$rdir" rm -qf sub .gitmodules; rm -rf "$gd/modules" "$rdir/sub"
gx -C "$gadget" worktree add -q --detach "$rdir/inner"
refuses "a worktree inside it" "$r" deep 2; gx -C "$gadget" worktree remove --force "$rdir/inner"

printf 'token=ghp_%s\n' "$(printf 'a%.0s' {1..36})" >"$rdir/draft.txt"; refuses "a file with a token in it" "$r" deep 2; rm "$rdir/draft.txt"
printf '{}\n' >"$rdir/terraform.tfstate"; refuses "a file no login gives back" "$r" deep 2; rm "$rdir/terraform.tfstate"
printf 'A=\n' >"$rdir/.env.example"; refuses "a template of a secret" "$r" deep 2; rm "$rdir/.env.example"
printf 'x\n' >"$rdir/.npmrc"; goes "$r" "a login file git does not know is let go"
gx -C "$rdir" add -f .npmrc; refuses "the same, staged" "$r" deep 2
gx -C "$rdir" commit -qm 'npmrc'; goes "$r" "the same, committed: it is in the branch"
printf 'y\n' >>"$rdir/.npmrc"; refuses "the same, with an edit" "$r" deep 2
gx -C "$rdir" checkout -q -- .npmrc
printf 'x\n' >"$rdir/$(printf 'a\nb')"; refuses "a name no pack can lay" "$r" deep 2; rm "$rdir/$(printf 'a\nb')"
if [[ "$(id -u)" -ne 0 ]]; then
  mkdir "$rdir/shut" && : >"$rdir/shut/f" && chmod 000 "$rdir/shut"
  freeze set --name "$r" --into deep --mode apply; claim "a dir this seat cannot read" "$? · $(crew_up_count "$r")" "2 · 1 1"
  said+="## a dir this seat cannot read"$'\n'"$(crew_masked <"$fixture/out")"$'\n\n'
  chmod 755 "$rdir/shut"; rm -r "$rdir/shut"
fi
mv "$gadget_origin" "$gadget_origin.away"; refuses "its origin is silent" "$r" deep 2; mv "$gadget_origin.away" "$gadget_origin"
STUB_LIST=5 GROVE_BACKUP_AWS_ERR="the endpoint reset the connection"; refuses "the bucket does not answer" "$r" deep 1; STUB_LIST=0
goes "$r" "each one cleared, it goes"
snap refusals.files

######################################################################
echo "   [freeze.i003] [freeze.i007] who is at work in it"
######################################################################
l=gadget.feat-l
ldir="$(tree_of "$l")"
crew_make "$l"
uuid=2d9ef5f1-1c1b-4c5e-9f51-0123456789ab
keys() { crew_tmux send-keys -t "=${1//[.:]/_}/$2:" "$3" Enter; sleep 0.3; }
at_work() { clone_up "$l" mechanic "$uuid" "$2" "${3:-cli}"; refuses "$1" "$l" warm 2; crews_down; rm -f "$ldir/$ACTOR_AMBIENT"/sessions/*.json; }
at_work "a clone mid-turn" busy
at_work "a clone whose shell runs a command" shell
at_work "a clone that says a word we do not know" dreamy
at_work "a headless clone" idle sdk-cli
window_up "$l" mechanic; keys "$l" mechanic 'exec -a claude sleep 300'
refuses "a clone with no record of its own" "$l" warm 2; crews_down
window_up "$l" foreman; keys "$l" foreman 'sleep 300'
refuses "a window that runs a command" "$l" warm 2; crews_down
window_up "$r" foreman; keys "$r" foreman "cd '$ldir' && exec sleep 300"
refuses "a process of another crew's window" "$l" warm 2; crews_down
cd "$ldir"; refuses "the verb itself, run from within" "$l" warm 2; cd "$HERE"

# a real client, whose keys a second server types: only an attached client's key counts as a human's
clone_up "$l" mechanic "$uuid"
viewer() { env -u TMUX -u TMUX_PANE TMUX_TMPDIR="$fixture" tmux -L viewer -f /dev/null "$@"; }
viewer new-session -d -s v -c "$fixture" "env -u TMUX -u TMUX_PANE TMUX_TMPDIR='$fixture' tmux -L play attach -t '=gadget_feat-l/mechanic'"
sleep 1.2
freeze set --name "$l" --into warm; claim "[freeze.a005] a window that was opened, and never typed in" "$?" 0
sleep 1.1; viewer send-keys -t v 'half a thought'; sleep 0.5
refuses "someone typed, and naught was sent" "$l" warm 2
FREEZE_TYPED_WAIT_SECS=0; freeze set --name "$l" --into warm; claim "[freeze.a005] that key, once it is older than the wait: it goes" "$?" 0; FREEZE_TYPED_WAIT_SECS=600
viewer kill-server; crews_down; rm -f "$ldir/$ACTOR_AMBIENT"/sessions/*.json
snap refusals.at-work

######################################################################
echo "   [freeze.i004] what it is, and what is there of that name"
######################################################################
refuses "a clone's own dir goes to warm at most" gadget cool 2
refuses "a dir git dropped" widget.dropped warm 2
gx -C "$ldir" rm -q --cached pnpm-lock.yaml && mv "$ldir/pnpm-lock.yaml" "$fixture/lock"
refuses "a node_modules, and no lockfile to make it from" "$l" cool 2
mv "$fixture/lock" "$ldir/pnpm-lock.yaml"; gx -C "$ldir" add pnpm-lock.yaml
printf 'not json\n' >"$gadget/.git/worktrees/$l/grove-freeze.json"
refuses "a record that cannot be read" "$l" warm 2; rm "$gadget/.git/worktrees/$l/grove-freeze.json"
GROVE_BACKUP_DISK_FLOOR_KB=99999999999999
freeze set --name "$l" --into cold --mode apply; claim "no room for its pack: it stops at cool, whole" "$? · $([[ "$(sits "$ldir")" == dir && ! -d "$seat/.local/share/grove-freeze/acme" ]] && echo whole)" "2 · whole"
said+="## no room for its pack"$'\n'"$(crew_masked <"$fixture/out")"$'\n\n'
GROVE_BACKUP_DISK_FLOOR_KB=0
STUB_PUT=3; freeze set --name "$l" --into deep --mode apply; claim "a put denied: it stops at cold, whole" "$? · $(find "$seat/.local/share/grove-freeze/acme/gadget/$l/packed" -type f | wc -l)" "2 · 3"
said+="## a put denied"$'\n'"$(crew_masked <"$fixture/out")"$'\n\n'
for fault in "s3 took other bytes than were sent|An error occurred (BadDigest): The SHA256 you specified did not match the calculated checksum." "the backup goes out of reach at the put|the endpoint reset the connection"; do
  STUB_PUT=5 GROVE_BACKUP_AWS_ERR="${fault#*|}"
  freeze set --name "$l" --into deep --mode apply; claim "${fault%%|*}: it stops at cold, whole" "$? · $(find "$seat/.local/share/grove-freeze/acme/gadget/$l/packed" -type f | wc -l)" "1 · 3"
  said+="## ${fault%%|*}"$'\n'"$(crew_masked <"$fixture/out")"$'\n\n'
done
STUB_PUT=0
file="$seat/.local/share/grove-freeze/acme/gadget/$l/packed/contribution.tar.gz"
cp "$file" "$fixture/whole.gz"; printf 'x' >>"$file"
freeze set --name "$l" --into deep --mode apply; claim "its packed file is not the one that was proven: naught goes up, and naught is deleted" "$? · $(find "$BUCKET" -path "*$l*" -type f 2>/dev/null | wc -l) · $([[ -f "$file" ]] && echo kept)" "1 · 0 · kept"
said+="## its packed file was torn on the disk"$'\n'"$(crew_masked <"$fixture/out")"$'\n\n'; cp "$fixture/whole.gz" "$file"
gx -C "$gadget" branch -q -f feat-l main
freeze set --name "$l" --into deep --mode apply; claim "its branch moved since it was packed" "$? · $(find "$BUCKET/grove=grove-1/bound=inside/user=$ME/org=acme/repo=gadget" -path '*feat-l*' -type f 2>/dev/null | wc -l)" "2 · 0"
said+="## its branch moved since it was packed"$'\n'"$(crew_masked <"$fixture/out")"$'\n\n'
tombstone_out "$l"; gx -C "$gadget" worktree add -q --detach "$ldir"
refuses "a new tree of that name, beside a cold one" "$l" cool 2
snap refusals.names

######################################################################
echo "   what it was told"
######################################################################
told() { local name="$1"; shift; freeze "$@"; claim "$name" "$?" 2; said+="## $name"$'\n'"$(crew_masked <"$fixture/out")"$'\n\n'; }
told "no word" --name "$r" --into deep
told "no name" set --into deep
told "no tier" set --name "$r"
told "a tier that is none" set --name "$r" --into frozen
told "up is no way down" set --name "$r" --into live
told "a crew that is none" set --name gadget.feat-zz --into warm
gx clone -q "$gadget_origin" "$seat/git/other/gadget" 2>/dev/null
told "a name in two orgs" set --name gadget --into warm
freeze set --name acme/gadget --into warm; claim "the org told too: it is found" "$?" 0
said+="## the org told too"$'\n'"$(crew_masked <"$fixture/out")"$'\n'
rm -rf "$seat/git/other"
snap refusals.told
( freeze_main --help ) >"$fixture/out"; said="$(crew_masked <"$fixture/out")"; snap help

[[ "$failed" -ne 0 ]] && { echo "💥 MalfunctionError: a claim failed" >&2; exit 1; }
echo "🌲 all claims passed ✔"
exit 0
