#!/usr/bin/env bash
######################################################################
# .what = `git.tree.freeze get`: where each crew of a grove is, one by name, and what an eject would give back
#
# .why it is what a human reads ahead of a sweep, and to find one that is gone from its grove. so a crew it leaves
#   out, or tells at the wrong tier, is one a human believes lost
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
  if [[ "$2" == "$3" ]]; then echo "   • $1 ✔"; return; fi
  echo "   💥 MalfunctionError: $1 · got '$2', want '$3'" >&2; failed=1
}

echo "🌲 prove.git-tree-freeze-get"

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

freeze() { ( set -o pipefail; freeze_main "$@" ) >"$fixture/out" 2>&1; }
masked() { crew_masked <"$fixture/out"; }
snap() { play_snap_verify dir="$HERE/.play/permanent/prove.git-tree-freeze-get.snap" name="$1" actual="${2:-$(masked)}" || failed=1; }
grove_whole() { find "$seat" "$BUCKET" -type f ! -path '*/.git/index' -exec sha256sum {} + | sort -k2; crew_tmux list-sessions -F '#{session_name}' 2>/dev/null | sort; }
told() { grep -cF -- "$1" "$fixture/out"; }

######################################################################
echo "   what a set of crews gives back, by its facts alone"
######################################################################
# two packages: `dep` is in the cache and three trees link it, `own` is a copy each tree has apart
printf '%s\n' "dep@1	/a" "dep@1	/b" "dep@1	/c" "own@1	/a" "own@1	/b" "last@1	/c" >"$fixture/users"
printf '%s\n' "dep@1	1000	10" "own@1	0	300" "last@1	5000	0" >"$fixture/weights"
printf '%s\n' "/a	7" "/b	8" "/c	9" >"$fixture/own"
gives() { claim "$1" "$(printf '%s\n' "${@:3}" | grep . | iron_of_set "$fixture/users" "$fixture/weights" "$fixture/own")" "$2"; }
gives "none" 0 ""
gives "one: its files and its own copies, and no shared part" 317 "/a	yes"
gives "one, its packages alone" 310 "/a	no"
gives "two: a shared part another still uses stays" 635 "/a	yes" "/b	yes"
gives "the last user of a shared part: it goes, once" 6654 "/a	yes" "/b	yes" "/c	yes"
gives "one that is the only user of one" 5019 "/c	yes"
gives "a tree with no packages, and no size" 0 "/z	yes"

######################################################################
echo "   a grove with a crew at each tier"
######################################################################
day=86400
uuid() { printf '%08d-1c1b-4c5e-9f51-0123456789ab' "$1"; }
n=0
up() { n=$((n + 1)); crew_make "gadget.$1" && clone_up "gadget.$1" mechanic "$(uuid "$n")" "${3:-idle}"; crew_sat "gadget.$1" "$2"; } # <tree> <secs> [<status>]
down() { freeze set --name "gadget.$1" --into "$2" --mode apply || { echo "   💥 MalfunctionError: gadget.$1 did not go to $2" >&2; cat "$fixture/out" >&2; exit 1; }; }
# by one clock: a second that passes between two of them would put them in another order
( at_once="$(grove_backup_now)"; grove_backup_now() { printf '%s' "$at_once"; }; for t in widget solo widget.feat-x widget.spike widget.dropped gadget; do crew_sat "$t" $((30 * day)); done )

# hours, and half an hour more: how long the play takes moves none of them
up young $((3 * 3600 + 1800)); up idle $((5 * day)); window_up gadget.idle foreman; up odd $((3 * day)) dreamy; up busy $((5 * 3600 + 1800)) busy
up crashed $((4 * day)); crew_tmux kill-session -t '=gadget_crashed/mechanic'; sleep 0.3
for t in warm cool cold deep back cut lost; do up "$t" $((6 * day)); done
clone_up gadget.deep reviewer "$(uuid 70)"; crew_sat gadget.deep $((6 * day))
down warm warm; down cool cool; down cold cold; down deep deep; down lost deep
# one that was put down two days ago, and that a human opened again by hand since
down back warm; record="$gadget/.git/worktrees/gadget.back/grove-freeze.json"
jq '.put_down.at = (now - 200000 | todate)' "$record" >"$record.new" && mv "$record.new" "$record"
clone_up gadget.back mechanic "$(uuid 71)"; crew_sat gadget.back $((4 * 3600 + 1800))
crew_freeze_cut gadget.cut
# who sat still longest is not who is largest, and the largest of all is not idle yet
fat() { head -c "$2" /dev/zero | tr '\0' 'x' >"$(tree_of "gadget.$1")/.temp/fat.txt"; crew_sat "gadget.$1" "$3"; } # <tree> <bytes> <secs>
fat odd 900000 $((3 * day)); fat crashed 500000 $((4 * day)); fat young 2000000 $((3 * 3600 + 1800))
# a new crew of a name that is at deep
tombstone_out gadget.lost; gx -C "$gadget" worktree add -q -b new "$(tree_of gadget.lost)" origin/main; crew_sat gadget.lost $((26 * 3600 + 1800))

was="$(grove_whole)"
freeze get; claim "the whole grove" "$?" 0; snap get
freeze get --all; claim "each of them by name" "$?" 0; snap get.all
for t in young idle odd busy crashed warm cool cold deep back cut lost; do claim "gadget.$t is told once" "$(grep -cE "[├└]─ gadget\.$t( |\$)" "$fixture/out")" 1; done
claim "each tier names those idle 3 days or more first, the largest of them ahead" "$(grep -oE '[├└]─ gadget\.(idle|odd|young|crashed|warm) ' "$fixture/out" | sed 's/.*gadget\.//' | paste -sd' ' | tr -s ' ')" "odd idle young crashed warm "
claim "and so is each tree the grove had" "$(grep -oE '[├└]─ (widget|solo)[a-z.-]*' "$fixture/out" | sort | uniq -c | awk '{ print $1 }' | sort -u | paste -sd' ')" 1

said=""
for t in young idle odd busy crashed warm cool cold deep back cut lost; do
  freeze get --name "gadget.$t"; claim "gadget.$t, by name" "$?" 0; said+="$(masked)"$'\n\n'
done
for t in gadget widget.dropped widget.feat-x; do freeze get --name "$t"; claim "$t, by name" "$?" 0; said+="$(masked)"$'\n\n'; done
snap names "$said"
claim "a read changes naught" "$(diff <(printf '%s\n' "$was") <(grove_whole) | head -n 3)" ""
# the record of the cut one, as each command that puts a crew down would leave it
record="$seat/.local/share/grove-freeze/acme/gadget/gadget.cut/packed/crew.json"; cp "$record" "$fixture/cut.json"
bound=""
for by in "set --name gadget.cut --into cold" "set --idle 2d --into deep" "set, by age"; do
  jq --arg by "$by" '.put_down.by = $by' "$fixture/cut.json" >"$record"; freeze get --name gadget.cut
  bound+="$(grep -oE 'to finish it: .* --into [a-z]+' "$fixture/out" | grep -oE '[a-z]+$') "
done
cp "$fixture/cut.json" "$record"
claim "a cut freeze is finished at the tier it was bound for, and one that a sweep by age began at cold" "$bound" "cold deep cold "

######################################################################
echo "   what it cannot see, it says"
######################################################################
said=""
STUB_LIST=5 GROVE_BACKUP_AWS_ERR="the endpoint reset the connection"
freeze get; claim "the backup is out of reach: all that is here is told, and it ends 1" "$? · $(told 'deep   not read') · $(told 'gadget.cold') · $(told 'gadget.idle')" "1 · 1 · 1 · 1"; snap unreached
freeze get --name gadget.cold; claim "one that is here is told" "$? · $(told 'tier: cold')" "1 · 1"; said+="$(masked)"$'\n\n'
freeze get --name gadget.deep; claim "one that is not here: it does not say there is none" "$? · $(told 'no crew')" "1 · 0"; said+="$(masked)"$'\n\n'
STUB_LIST=3; freeze get; claim "the backup refused: it ends 2" "$?" 2; STUB_LIST=0
crew_tmux() { echo 'lost server' >&2; return 1; }
freeze get; claim "[freeze.i003] tmux does not answer: no crew reads as idle, and it ends 1" "$? · $(told 'idle ')" "1 · 0"; said+="$(masked)"$'\n\n'
crew_seams_set
freeze get --name gadget.zz; claim "a name that no tier has" "$?" 2; said+="$(masked)"$'\n\n'
crew_tmux new-session -d -s gadget_deep/foreman -c "$fixture" 'exec bash --norc --noprofile'; tombstone_out gadget.deep; mkdir -p "$(tree_of gadget.deep)"
freeze get --name gadget.deep; claim "files where a crew at deep had its dir: it is at deep still, and they are named" "$? · $(told 'tier: deep') · $(told 'its dir: ')" "0 · 1 · 1"; said+="$(masked)"$'\n\n'
tombstone_out gadget.cold; mkdir -p "$(tree_of gadget.cold)/.log"
freeze get --all; claim "and so over the whole grove, at cold too" "$(sed -n '/├─ cold/,/├─ cut midway/p' "$fixture/out" | grep -cE '─ gadget\.(cold|deep) ')" 2
for t in cold deep; do
  freeze set --name "gadget.$t" --into deep --mode apply; claim "a freeze of the one at $t stops, and says what to move" "$? · $(told 'files that are no crew') · $([[ -d "$(tree_of "gadget.$t")" ]] && echo kept)" "2 · 1 · kept"; said+="$(masked)"$'\n\n'
done
crew_tmux kill-session -t '=gadget_deep/foreman'; rmdir "$(tree_of gadget.deep)"; rm -r "$(tree_of gadget.cold)"
file="$(find "$BUCKET" -path '*gadget.deep/freeze=*' -name crew.json)"; mv "$file" "$file.away"; printf 'not json\n' >"$file"
freeze get --all; claim "a record in the backup that cannot be read: the others are told" "$? · $(told 'gadget.deep') · $(told 'gadget.cold')" "0 · 1 · 1"; mv "$file.away" "$file"
snap unseen "$said"

# a pass has the lock of a crew for as long as it packs it: a read does not wait on it
( crew_look gadget.idle && grove_backup_crew_lock_set "$CREW_UNIT" grove-backup 0 && : >"$fixture/locked" && sleep 20 ) &
for _ in {1..100}; do [[ -e "$fixture/locked" ]] && break; sleep 0.05; done
GROVE_BACKUP_CREW_LOCK_WAIT_SECS=1; freeze get --name gadget.idle; claim "a lock that is taken stops no read" "$? · $([[ -e "$fixture/locked" ]] && echo taken)" "0 · taken"
kill "$!" 2>/dev/null; wait

######################################################################
echo "   the words it is called with"
######################################################################
said=""
word() { local name="$1"; shift; freeze "$@"; claim "$name" "$?" 2; said+="## $name"$'\n'"$(masked)"$'\n\n'; }
word "get, to apply" get --mode apply
word "get, idle for" get --idle 2d
word "get, into a tier" get --into deep
word "get, by name and each" get --name gadget.idle --all
word "a word it does not know" get --nmae gadget.idle
word "no word at all"
snap words "$said"

[[ "$failed" -ne 0 ]] && { echo "💥 MalfunctionError: a claim failed" >&2; exit 1; }
echo "🌲 all claims passed ✔"
