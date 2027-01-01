#!/usr/bin/env bash
######################################################################
# .what = a crew's dir is deleted only once its pack is proven equal, and only if naught moved in it since; and
#   once it is at deep, naught of it is left on the grove
#
# .why each fault is planted one at a time: a proof that passes over one byte deletes that byte for good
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
  if [[ "$2" == "$3" ]]; then echo "   • $1 ✔"; else echo "   💥 MalfunctionError: $1 · got '$2', want '$3'" >&2; tail -n 12 "$fixture/out" >&2; failed=1; fi
}

echo "🌲 prove.git-tree-freeze-removal"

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
snap() { play_snap_verify dir="$HERE/.play/permanent/prove.git-tree-freeze-removal.snap" name="$1" actual="$said" || failed=1; said=""; }
freeze() { ( freeze_main "$@" ) >"$fixture/out" 2>&1; }
note() { said+="## $1"$'\n'"$(crew_masked <"$fixture/out")"$'\n\n'; }
has() { [[ -e "$1" || -L "$1" ]] && echo yes || echo no; }
frozen_of() { printf '%s/.local/share/grove-freeze/acme/gadget/%s' "$seat" "$1"; }
session=0b7ef5f1-1c1b-4c5e-9f51-0123456789ab

# the seams a case plants its fault at: what comes right after the pack is laid aside, right after it was found
#   equal, right after the dir was renamed, right after origin's part was fetched, and right before the pack
AFTER_LAY="" AFTER_EQUAL="" AFTER_RENAME="" AFTER_ORIGIN="" BEFORE_PACK=""
eval "orig_$(declare -f grove_backup_frozen_lay_aside)"
grove_backup_frozen_lay_aside() { orig_grove_backup_frozen_lay_aside "$@" || return; [[ -z "$AFTER_LAY" ]] || "$AFTER_LAY" "$5" >&2; }
eval "orig_$(declare -f grove_backup_frozen_disk_differ)"
grove_backup_frozen_disk_differ() { orig_grove_backup_frozen_disk_differ "$@" || return; [[ -z "$AFTER_EQUAL" ]] || { sleep 0.05; "$AFTER_EQUAL" "$2" >&2; }; }
eval "orig_$(declare -f grove_backup_frozen_moved_since)"
grove_backup_frozen_moved_since() { [[ -z "$AFTER_RENAME" ]] || "$AFTER_RENAME" "$1" >&2; orig_grove_backup_frozen_moved_since "$@"; }
eval "orig_$(declare -f grove_backup_frozen_base_ask)"
grove_backup_frozen_base_ask() { orig_grove_backup_frozen_base_ask "$@" || return; [[ -z "$AFTER_ORIGIN" ]] || "$AFTER_ORIGIN" "$(grove_backup_frozen_base_dir "$1")" >&2; }
eval "orig_$(declare -f grove_backup_frozen_pack)"
grove_backup_frozen_pack() { [[ -z "$BEFORE_PACK" ]] || "$BEFORE_PACK" >&2; orig_grove_backup_frozen_pack "$@"; }

crew_with_talk() { crew_make "$1" && mkdir -p "$(tree_of "$1")/$ACTOR_AMBIENT/projects/p" && printf '{"type":"user","text":"hello"}\n' >"$(tree_of "$1")/$ACTOR_AMBIENT/projects/p/$session.jsonl"; }

# each case takes a whole crew down, so the parts of this play run side by side, each on a grove of its own
if [[ -z "${PLAY_SHARE:-}" ]]; then
  parts=(unlike moved goes left)
  for part in "${parts[@]}"; do PLAY_SHARE="$part" bash "${BASH_SOURCE[0]}" >"$fixture/share.$part" 2>&1 & done
  for part in "${parts[@]}"; do wait -n || failed=1; done
  for part in "${parts[@]}"; do grep -v '^🌲' "$fixture/share.$part"; grep -q '^🌲 all claims passed' "$fixture/share.$part" || failed=1; done
  [[ "$failed" -ne 0 ]] && { echo "💥 MalfunctionError: a claim failed" >&2; exit 1; }
  echo "🌲 all claims passed ✔"
  exit 0
fi
part() { [[ "$PLAY_SHARE" == "$1" ]]; }

r=gadget.feat-r
rdir="$(tree_of "$r")"
rgd="$gadget/.git/worktrees/$r"
printf 'mine.md\n' >>"$gadget/.git/info/exclude"
crew_with_talk "$r"
printf 'a note git passes over\n' >"$rdir/mine.md"
printf '#!/bin/sh\n' >"$rdir/tool.sh" && chmod +x "$rdir/tool.sh"
ln -s notes.md "$rdir/link"
gx -C "$rdir" update-index --skip-worktree package.json && printf ' ' >>"$rdir/package.json"
whole="$(crew_digest "$r")"

if part unlike; then
######################################################################
echo "   [freeze.i001] its pack is unlike it by one part: naught is deleted"
######################################################################
# .what = one fault in the laid copy → 💥 by the name of the part, and the crew is whole with no pack beside it
unlike() { # <name> <fault> <the part it must name>
  AFTER_LAY="$2" freeze set --name "$r" --into cold --mode apply
  claim "$1" "$? · $(grep -c "its pack does not read back equal: $3" "$fixture/out") · $([[ "$(crew_digest "$r")" == "$whole" ]] && echo whole) · $(has "$(frozen_of "$r")")" "1 · 1 · whole · no"
  note "$1"
}
byte() { printf 'x' >>"$1"; }
in_tracked()  { byte "$1/src/quote.ts"; };                 unlike "a byte, in a tracked file" in_tracked src/quote.ts
in_quiet()    { byte "$1/.gitignore"; };                   unlike "a byte, in a tracked file with no edit" in_quiet .gitignore
in_untold()   { byte "$1/notes.md"; };                     unlike "a byte, in a file git does not know" in_untold notes.md
in_ignored()  { byte "$1/mine.md"; };                      unlike "a byte, in a note git passes over" in_ignored mine.md
in_temp()     { byte "$1/.temp/plan.md"; };                unlike "a byte, in its scratch" in_temp .temp/plan.md
in_skipped()  { byte "$1/package.json"; };                 unlike "a byte, in a file git was told to pass over" in_skipped package.json
in_talk()     { byte "$1/$ACTOR_AMBIENT/projects/p/$session.jsonl"; }; unlike "a byte, in a conversation" in_talk "$ACTOR_AMBIENT/projects/p/$session.jsonl"
no_run_bit()  { chmod -x "$1/tool.sh"; };                  unlike "a run bit lost" no_run_bit tool.sh
link_moved()  { ln -sfn elsewhere "$1/link"; };            unlike "a link that leads elsewhere" link_moved link
file_gone()   { rm "$1/notes.md"; };                       unlike "a file gone" file_gone notes.md
commit_old()  { gx -C "$1" update-ref --no-deref HEAD HEAD~1; };      unlike "the commit it is at" commit_old "the commit it is at"
staged_more() { gx -C "$1" add notes.md; };                unlike "its index" staged_more "its index, at notes.md"
log_short()   { : >"$1/.git/logs/HEAD"; };                 unlike "its reflog" log_short "its reflog"

# a pack that forgot the rule that carries `.temp`: the pack itself names it as left out, and is not believed
RULES_BY=""
eval "orig_$(declare -f grove_backup_frozen_by_rules)"
unruled() { [[ "$2" == grove_backup_pack_tree ]] && { shift; "$@"; return; }; orig_grove_backup_frozen_by_rules "$@"; }
grove_backup_frozen_by_rules() { "${RULES_BY:-orig_grove_backup_frozen_by_rules}" "$@"; }
RULES_BY=unruled; unlike "a pack that forgot its scratch" "" .temp/plan.md; RULES_BY=""
snap unlike

echo "   a commit that only a neighbor's pack has"
s=gadget.feat-s
crew_with_talk "$s"
sdir="$(tree_of "$s")"
gx -C "$sdir" reset -q --hard "$(gx -C "$rdir" rev-parse HEAD)" && gx -C "$sdir" commit -q --allow-empty -m 'built on the neighbor'
swhole="$(crew_digest "$s")"
# the pack is told, by mistake, that origin has the neighbor's commit
told_more() { gx -C "$rdir" rev-parse HEAD >>"$1.shas"; }
AFTER_ORIGIN=told_more freeze set --name "$s" --into cold --mode apply
claim "its pack lacks a commit its neighbor has: 💥, and it is whole" "$? · $(grep -c 'its pack does not read back' "$fixture/out") · $([[ "$(crew_digest "$s")" == "$swhole" ]] && echo whole)" "1 · 1 · whole"
freeze set --name "$s" --into cold --mode apply; claim "told right, it goes" "$? · $(sits "$sdir")" "0 · tombstone"

echo "   a commit that only its reflog has"
# the crew tried a commit once, and went back: no branch of it leads there, so its files and its index are equal
l=gadget.feat-l
crew_with_talk "$l"
ldir="$(tree_of "$l")"
at="$(gx -C "$ldir" rev-parse HEAD)"
tried="$(gx -C "$ldir" commit-tree -p origin/main -m 'tried once' 'origin/main^{tree}')"
gx -C "$ldir" update-ref -m 'tried once' HEAD "$tried" && gx -C "$ldir" update-ref -m 'went back' HEAD "$at"
lwhole="$(crew_digest "$l")"
# the pack is told, by mistake, that origin has it
told_tried() { printf '%s\n' "$tried" >>"$1.shas"; }
AFTER_ORIGIN=told_tried freeze set --name "$l" --into cold --mode apply
claim "its pack lacks it: 💥, by what it is, and the crew is whole" "$? · $(grep -c 'its pack does not read back equal: a commit it has' "$fixture/out") · $([[ "$(crew_digest "$l")" == "$lwhole" ]] && echo whole)" "1 · 1 · whole"
freeze set --name "$l" --into cold --mode apply; claim "told right, it goes as well" "$? · $(sits "$ldir")" "0 · tombstone"

# git let the older line go, as it does with age: the next line's old side is all that names the commit
o=gadget.feat-old-side
crew_with_talk "$o"
odir="$(tree_of "$o")"
at="$(gx -C "$odir" rev-parse HEAD)"
tried="$(gx -C "$odir" commit-tree -p origin/main -m 'tried once, and aged out' 'origin/main^{tree}')"
gx -C "$odir" update-ref -m 'tried once' HEAD "$tried" && gx -C "$odir" update-ref -m 'went back' HEAD "$at"
for log in "logs/HEAD" "logs/$(gx -C "$odir" symbolic-ref HEAD)"; do
  sed -i '/\ttried once$/d' "$(gx -C "$odir" rev-parse --path-format=absolute --git-path "$log")"
done
claim "no reflog line has it as its new side" "$(gx -C "$odir" reflog --format=%H HEAD | grep -c "$tried") · $(gx -C "$odir" cat-file -t "$tried")" "0 · commit"
freeze set --name "$o" --into cold --mode apply; claim "a commit that only the old side of a line names rides, so it goes" "$? · $(sits "$odir")" "0 · tombstone"
fi

if part moved; then
######################################################################
echo "   [freeze.i001] it moved as it was packed: put back, and told by name"
######################################################################
moved() { # <name> <the move> <what it must say> <how to undo it>
  local at rc
  for at in AFTER_LAY AFTER_EQUAL; do
    printf -v "$at" '%s' "$2"
    freeze set --name "$r" --into cold --mode apply
    rc="$?"
    claim "$1, $([[ "$at" == AFTER_LAY ]] && echo 'before it was compared' || echo 'after it was found equal')" \
      "$rc · $(grep -c "$3" "$fixture/out") · $(has "$rdir") · $(gx -C "$rdir" status --porcelain >/dev/null && echo read) · $(has "$(frozen_of "$r")") · $(has "$rgd/locked")" "2 · 1 · yes · read · no · no"
    [[ "$at" == AFTER_EQUAL ]] && note "$1"
    AFTER_LAY="" AFTER_EQUAL=""
    "$4"
    claim "   and it has all it had, once that is undone" "$(diff <(printf '%s\n' "$whole") <(crew_digest "$r") | head -n 3 | paste -sd'|')" ""
  done
}
edit()    { printf 'late\n' >>"$rdir/notes.md"; }
unedit()  { printf 'notes\n' >"$rdir/notes.md"; }
moved "an edit" edit "a file moved as it was packed: notes.md" unedit
say()     { printf '{"type":"user","text":"late"}\n' >>"$rdir/$ACTOR_AMBIENT/projects/p/$session.jsonl"; }
unsay()   { printf '{"type":"user","text":"hello"}\n' >"$rdir/$ACTOR_AMBIENT/projects/p/$session.jsonl"; }
moved "a line in its conversation" say "a file moved as it was packed: .*$session.jsonl" unsay
stage()   { gx -C "$rdir" add notes.md; }
unstage() { gx -C "$rdir" reset -q notes.md; }
moved "a git add" stage "git moved as it was packed: its index, at notes.md" unstage
make()    { : >"$rdir/late.txt"; }
unmake()  { rm "$rdir/late.txt"; }
moved "a new empty file" make "a file moved as it was packed: late.txt" unmake
come()    { (cd "$rdir" && exec sleep 300) & printf '%s' "$!" >"$fixture/came"; }
leave()   { kill "$(cat "$fixture/came")"; }
moved "a process that works in it" come "a process came to work in it: pid [0-9]" leave
commit()  { gx -C "$rdir" commit -q --allow-empty -m late; }
uncommit() {
  local log
  gx -C "$rdir" update-ref -m drop "$(gx -C "$rdir" symbolic-ref HEAD)" HEAD~1
  for log in "$rgd/logs/HEAD" "$gadget/.git/logs/refs/heads/feat-r"; do head -n -2 "$log" >"$fixture/log" && cat "$fixture/log" >"$log"; done
}
moved "a commit" commit "git moved as it was packed: the commit it is at" uncommit
snap moved

# a credential that came once the crew was judged, and before it was packed
late_token() { printf 'token=ghp_%s\n' "$(printf 'a%.0s' {1..36})" >"$rdir/late.txt"; }
BEFORE_PACK=late_token freeze set --name "$r" --into cold --mode apply
claim "a file with a token, written once it was judged: ✋, the file still there" "$? · $(has "$rdir/late.txt") · $(has "$(frozen_of "$r")")" "2 · yes · no"; note "a token came in"
rm "$rdir/late.txt"; snap late-token
fi

if part goes; then
######################################################################
echo "   what is no cause: it goes"
######################################################################
crew_make gadget.feat-p
p="$(tree_of gadget.feat-p)"
mkdir -p "$p/empty/dir" "$p/pkg/node_modules/dep" && : >"$p/pkg/node_modules/dep/i.js"
chmod 0600 "$p/package.json"; : >"$p/open.txt" && chmod 0666 "$p/open.txt"
# a package that ships dirs its owner may not write, or open; its files are one with pnpm's shared copy
mkdir -p "$p/node_modules/sealed/in" "$p/node_modules/shut/in" && printf 'x' >"$fixture/shared.js" && chmod 0444 "$fixture/shared.js"
ln "$fixture/shared.js" "$p/node_modules/sealed/in/i.js" && ln "$fixture/shared.js" "$p/node_modules/shut/in/i.js"
chmod 0555 "$p/node_modules/sealed/in" "$p/node_modules/sealed"; chmod 0000 "$p/node_modules/shut/in" "$p/node_modules/shut"
freeze set --name gadget.feat-p --into cold --mode apply
claim "an empty dir, a package dir with its packages out, a sealed package, a tracked file at 0600, a new one at 0666" "$? · $(sits "$p")" "0 · tombstone"
claim "pnpm's shared copy is as it was" "$(stat -c %a "$fixture/shared.js")" 444

# a file a tool left in its git dir, and a list there of what git passes over: both ride, and are in the pack
crew_make gadget.feat-g
ggd="$gadget/.git/worktrees/gadget.feat-g"
printf 'work\n' >"$ggd/worktree.exclude" && printf '[core]\n\texcludesFile = %s/worktree.exclude\n' "$ggd" >"$ggd/config.worktree"
mkdir "$ggd/aside" && printf 'set aside\n' >"$ggd/aside/work.patch"
freeze set --name gadget.feat-g --into cold --mode apply
claim "a file a tool left in its git dir" "$? · $(sits "$(tree_of gadget.feat-g)") · $(tar -xzOf "$(frozen_of gadget.feat-g)/packed/contribution.tar.gz" --wildcards '*aside/work.patch')" "0 · tombstone · set aside"

# origin's main moves on, and then goes silent, once its part was fetched; a neighbor commits, stashes, and prunes
crew_with_talk gadget.feat-n
gx clone -q "$gadget_origin" "$fixture/another" 2>/dev/null
origin_moves() { gx -C "$fixture/another" commit -q --allow-empty -m 'main moves on' && gx -C "$fixture/another" push -q origin main && mv "$gadget_origin" "$gadget_origin.away"; }
neighbor() { printf 'x\n' >>"$gadget/README.md"; gx -C "$gadget" add README.md; gx -C "$gadget" stash -q; gx -C "$gadget" commit -q --allow-empty -m 'the neighbor works on'; }
prune() { gx -C "$gadget" worktree prune; has "$gadget/.git/worktrees/gadget.feat-n" >"$fixture/pruned"; }
AFTER_ORIGIN=origin_moves AFTER_LAY=neighbor AFTER_RENAME=prune freeze set --name gadget.feat-n --into cold --mode apply
claim "origin moves on and goes silent, a neighbor commits and stashes, and a prune while it is renamed" "$? · $(sits "$(tree_of gadget.feat-n)") · its entry then: $(cat "$fixture/pruned")" "0 · tombstone · its entry then: yes"
mv "$gadget_origin.away" "$gadget_origin"
claim "the neighbor's stash is there" "$(gx -C "$gadget" stash list | wc -l)" 1

# a lock a human set is a human's
crew_make gadget.feat-k
gx -C "$gadget" worktree lock --reason 'mine' "$(tree_of gadget.feat-k)"
edit_k() { printf 'late\n' >>"$(tree_of gadget.feat-k)/notes.md"; }
AFTER_EQUAL=edit_k freeze set --name gadget.feat-k --into cold --mode apply
claim "put back with the lock a human set" "$? · $(cat "$gadget/.git/worktrees/gadget.feat-k/locked")" "2 · mine"
fi

if part left; then
######################################################################
echo "   at deep, what is left is named, each part of it"
######################################################################
freeze set --name "$r" --into deep --mode apply; claim "it goes to deep" "$?" 0
unit="user=$ME/org=acme/repo=gadget/tree=$r"
# .what = the lines the last look has, for this crew
left() { crew_left_get "$fixture/left" worktree "$rdir" "$unit" refs/heads/feat-r "$r" mechanic | crew_masked; }
planted() { claim "$1" "$(left)" "$2"; }
at="<fixture>/dead/<seat>"
claim "naught planted, naught said: its tombstone is there on purpose" "$(left) · $(sits "$rdir")" " · tombstone"
tombstone_out "$r"; printf 'a file of another kind\n' >"$rdir"; planted "a file where its dir was that is no tombstone" "its dir: $at/git/acme/_worktrees/$r"; rm "$rdir"
mkdir -p "$rdir"; planted "its dir" "its dir: $at/git/acme/_worktrees/$r"; rmdir "$rdir"
mkdir -p "$(frozen_of "$r")"; planted "its packed copy" "its packed copy: $at/.local/share/grove-freeze/acme/gadget/$r"; rmdir "$(frozen_of "$r")"
mkdir -p "$rgd"; printf '%s/.git\n' "$rdir" >"$rgd/gitdir"
planted "its worktree entry" "its worktree entry: $at/git/acme/gadget/.git/worktrees/$r"
printf '%s-2/.git\n' "$rdir" >"$rgd/gitdir"; planted "an entry of that name, of another dir, is not its own" ""; rm -r "$rgd"
gx -C "$gadget" branch -q feat-r main; planted "its branch" "its branch: refs/heads/feat-r"; gx -C "$gadget" branch -q -D feat-r
mkdir -p "$STATE/marks" && : >"$(grove_backup_mark_file "$unit")"; claim "a mark of its last backup" "$(left | sed 's#[0-9a-f]*\.json$#<mark>.json#')" "a mark of its last backup: <fixture>/state/marks/<mark>.json"
slug="$(crew_slug_of "$rdir")"
polls="$seat/.cache/rhachet/duct.poll/tmux.1"
mkdir -p "$fixture/tmp/claude-$(id -u)/$slug" "$seat/.cache/claude-cli-nodejs/$slug" "$polls/${r//./_}+mechanic" "$seat/.rhachet/storage/repo=.this/role=any/skill=duct.poll/duct____gadget_feat_r_mechanic_.json"
claim "a trace in each place a tool leaves one" "$(left | grep -c '^a trace: ')" 4
mkdir -p "$fixture/tmp/claude-$(id -u)/$slug-2" "$polls/${r//./_}-2+mechanic"
freeze set --name "$r" --into deep --mode apply; claim "the same line again clears its mark and its traces" "$? · $(left)" "0 · "
claim "a crew whose name begins with this one's keeps its own" "$(has "$fixture/tmp/claude-$(id -u)/$slug-2") $(has "$polls/${r//./_}-2+mechanic")" "yes yes"
mkdir -p "$fixture/tmp/claude-$(id -u)/$slug" "${rdir%/*}/${r//./-}"
planted "a trace that a crew here shares, its name written alike, is left to it" ""; rm -r "${rdir%/*}/${r//./-}"

echo "   a look that fails is never naught"
( crew_tmux() { echo 'lost server' >&2; return 1; }; left ) >"$fixture/look"; claim "tmux does not answer" "$(grep -c '^could not read: tmux did not answer: lost server' "$fixture/look")" 1
mv "$gadget/.git/HEAD" "$fixture/HEAD"; claim "git does not read the clone" "$(left | grep -c '^could not read: the branches of ')" 1; mv "$fixture/HEAD" "$gadget/.git/HEAD"
( crew_traces_del() { :; }; freeze_main set --name "$r" --into deep --mode apply ) >"$fixture/out" 2>&1; claim "a part that would not go: 💥, by name" "$?" 1; note "a part is left"
snap left

echo "   the label of its two files"
crew_make gadget.feat-t
STUB_TAG=3; freeze set --name gadget.feat-t --into deep --mode apply; claim "refused: it goes, with a word on it" "$? · $(grep -c '🌙 its files carry no' "$fixture/out")" "0 · 1"; note "the label refused"; STUB_TAG=0
snap label
fi

[[ "$failed" -ne 0 ]] && { echo "💥 MalfunctionError: a claim failed" >&2; exit 1; }
echo "🌲 all claims passed ✔"
exit 0
