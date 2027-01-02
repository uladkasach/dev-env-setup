#!/usr/bin/env bash
######################################################################
# .what = one full grove, one director, one story: look, sweep, days go by, and a crew is called back whole
#
# .why each verb has a play of its own, and each may be right while the way from one to the next is not. here every
#   line is typed as a human types it, and each next line is the one the last output told them to type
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
  # what the verb said, so a red claim is read with no second run
  [[ ! -f "$fixture/out" ]] || tail -n 30 "$fixture/out" | sed 's/^/        /' >&2
}

echo "🌲 prove.git-tree-freeze-journey"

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

# days go by: the clock of each verb and each pass, moved on
SHIFT=0
grove_backup_now() { echo $(( $(date -u +%s) + SHIFT )); }

# .what = a line as the director types it, and what they read, kept as one story
story=""
types() { # <step> <the line, word by word…>
  local step="$1" rc
  shift
  case "$1" in
    git.tree.freeze) ( set -o pipefail; freeze_main "${@:2}" ) >"$fixture/out" 2>&1 ;;
    git.tree.rethaw) ( set -o pipefail; rethaw_main "${@:2}" ) >"$fixture/out" 2>&1 ;;
  esac
  rc=$?
  story+="## $step · exit $rc"$'\n'"$(crew_masked <"$fixture/out" | sed -E 's#\b[0-9]+m\b#<mins>#g')"$'\n\n'
  return "$rc"
}
said() { grep -cF -- "$1" "$fixture/out"; }

day=86400
session_a=0b7ef5f1-1c1b-4c5e-9f51-0123456789ab session_b=2d9ef5f1-1c1b-4c5e-9f51-0123456789ab
bucket_of() { printf '%s/grove=grove-1/bound=inside/user=%s/org=acme/repo=gadget/tree=%s' "$BUCKET" "$ME" "$1"; }
freezes_of() { find "$(bucket_of "$1")" "$(bucket_of "$1")/actors" -path '*/freeze=*' -type f ! -name '*.sha' ! -name '*.tag' 2>/dev/null | sort -u; }
grove_whole() { find "$seat" "$BUCKET" -type f ! -path '*/.git/index' -exec sha256sum {} + | sort -k2; crew_tmux list-sessions -F '#{session_name}' 2>/dev/null | sort; }
# a clone writes on in its conversation, so a digest is of all but that
digest() { crew_digest_at "${2:-$(tree_of "$1")}" | grep -v '/projects/p/'; }
talk_of() { printf '%s/%s/projects/p/%s.jsonl' "$(tree_of "$1")" "$ACTOR_AMBIENT" "$2"; }
pass() { ( grove_backup_run ) >"$fixture/run.out" 2>&1; }

######################################################################
# the grove: one repo, five crews
######################################################################
for t in widget.feat-x widget.spike; do gx -C "$clone" worktree remove --force "$(tree_of "$t")"; done
rm -rf "$clone" "$solo" "$dropped"

crew_make gadget.quotes; clone_up gadget.quotes mechanic "$session_a"; clone_up gadget.quotes reviewer "$session_b"
crew_tmux kill-session -t '=gadget_quotes/reviewer'; crew_sat gadget.quotes $((20 * day))
# the largest, then tidy, then the rest: on the disk and once packed, so a list by size has one order on each run
seq 1 70000 >"$(tree_of gadget.quotes)/.temp/draft.txt"
crew_make gadget.tidy;  clone_up gadget.tidy mechanic 30000000-1c1b-4c5e-9f51-0123456789ab;          crew_sat gadget.tidy $((16 * day))
seq 1 9000 >"$(tree_of gadget.tidy)/.temp/draft.txt"
crew_make gadget.asks;  clone_up gadget.asks mechanic 40000000-1c1b-4c5e-9f51-0123456789ab waiting; crew_sat gadget.asks 3600
crew_make gadget.hung;  clone_up gadget.hung mechanic 50000000-1c1b-4c5e-9f51-0123456789ab busy;     crew_sat gadget.hung $((3 * day))
crew_make gadget.stray; clone_up gadget.stray mechanic 60000000-1c1b-4c5e-9f51-0123456789ab;         crew_sat gadget.stray $((15 * day))
# a process of another window works in it
crew_tmux new-session -d -s elsewhere/shell -c "$(tree_of gadget.stray)" 'exec sleep 3000'
was="$(digest gadget.quotes)"; was_log="$(gx -C "$(tree_of gadget.quotes)" log --format='%H %s' -5)"
pass; claim "a pass backs them up, as each hour" "$? · $(status .verdict)" "0 · ok"

######################################################################
echo "   the grove is full: look, plan, sweep"
######################################################################
types t0 git.tree.freeze get; claim "t0 · five crews, and the sweep as the next line" "$? · $(grep -cE '─ gadget\.(quotes|tidy|asks|hung|stray) ' "$fixture/out") · $(tail -n 1 "$fixture/out" | grep -c 'freeze set$')" "0 · 3 · 1"

whole="$(grove_whole)"
types t1 git.tree.freeze set; rc=$?
claim "t1 · the plan: two would go, two refused, one left alone" "$rc · $(said 'would eject: 2 crews') $(said 'would refuse: 2') $(said 'left alone: 1 not idle yet')" "2 · 1 1 1"
claim "t1 · the grove is as it was" "$(diff <(printf '%s\n' "$whole") <(grove_whole) | head -n 3)" ""

others="$(for t in asks hung stray; do crew_digest "gadget.$t"; crew_up_count "gadget.$t"; done)"
before="$(du -sk "$seat" | cut -f1)"
types t2 git.tree.freeze set --mode apply; rc=$?
claim "t2 · two deep, smallest first; two refused" "$rc · $(grep -oE 'gadget\.[a-z]+ · deep' "$fixture/out" | paste -sd' ')" "2 · gadget.tidy · deep gadget.quotes · deep"
claim "t2 · the others are as they were" "$(diff <(printf '%s\n' "$others") <(for t in asks hung stray; do crew_digest "gadget.$t"; crew_up_count "gadget.$t"; done) | head -n 3)" ""
claim "t2 · there is more room" "$([[ "$(du -sk "$seat" | cut -f1)" -lt "$before" ]] && echo yes)" yes

claim "t3 · no trace of either on the grove but its tombstone" "$(find "$seat" "$fixture/tmp" -name '*quotes*' -o -name '*tidy*' | grep -v -e 'src/quote' | sort | sed "s#^$seat/##" | paste -sd' ') · $(sits "$(tree_of gadget.quotes)") $(sits "$(tree_of gadget.tidy)")" \
  "git/acme/_worktrees/gadget.quotes git/acme/_worktrees/gadget.tidy · tombstone tombstone"
claim "t3 · nor in git, nor a process" "$(gx -C "$gadget" branch --list quotes tidy | wc -l) $(gx -C "$gadget" worktree list | grep -cE 'quotes|tidy') $(crew_tmux list-sessions -F '#{session_name}' | grep -cE 'quotes|tidy')" "0 0 0"
claim "t3 · the bucket has two files and a record of each" "$(freezes_of gadget.quotes | wc -l) $(freezes_of gadget.tidy | wc -l)" "3 3"

######################################################################
echo "   three days on"
######################################################################
SHIFT=$((3 * day))
frozen_was="$(freezes_of gadget.quotes | xargs sha256sum)"
pass; claim "t4 · a pass runs: no loss is told, and the frozen copy is as it was" "$? · $(status .verdict) · $([[ "$(freezes_of gadget.quotes | xargs sha256sum)" == "$frozen_was" ]] && echo same)" "0 · ok · same"

# the human who was asked has answered since; the stray is ended, as the ✋ said
crew_sat gadget.asks 3600; crew_tmux kill-session -t '=elsewhere/shell'
types t5 git.tree.freeze set --mode apply; rc=$?
claim "t5 · that one goes, and only the one mid-turn is refused" "$rc · $(grep -oE 'gadget\.[a-z]+ · deep' "$fixture/out") · $(said 'refused, each untouched: 1') · $(grep -c 'gadget.hung  ✋' "$fixture/out")" "2 · gadget.stray · deep · 1 · 1"

######################################################################
echo "   the first one is due again"
######################################################################
gx -C "$gadget" worktree add -q -b quotes-2 "$(tree_of gadget.quotes)" origin/main 2>/dev/null
claim "t6 · someone would sprout it again: git refuses, and the file there says the way back" "$? · $(sits "$(tree_of gadget.quotes)") · $(grep -c 'rethaw --name acme/gadget.quotes --mode apply$' "$(tree_of gadget.quotes)")" "128 · tombstone · 1"
# they delete that file, and make their tree all the same
tombstone_out gadget.quotes; gx -C "$gadget" worktree prune; gx -C "$gadget" branch -q -D quotes-2 2>/dev/null
gx -C "$gadget" worktree add -q -b quotes-2 "$(tree_of gadget.quotes)" origin/main
printf 'new work\n' >"$(tree_of gadget.quotes)/new.md"; newer="$(digest gadget.quotes)"
pass; claim "t6 · a new tree took its name, and a pass backs that one up" "$? · $(find "$(bucket_of gadget.quotes)" -maxdepth 1 -name 'date=*.tar.gz' | sort | tail -n 1 | xargs tar -xzOf | grep -ac 'new work')" "0 · 1"
types t6 git.tree.rethaw --name gadget.quotes --mode apply; rc=$?
claim "t6 · called back: ✋, and each of the two is named by its branch" "$rc · $(said 'there now: quotes-2') · $(said 'frozen: quotes')" "2 · 1 · 1"
claim "t6 · both are as they were" "$([[ "$(digest gadget.quotes)" == "$newer" ]] && echo same) $([[ "$(freezes_of gadget.quotes | xargs sha256sum)" == "$frozen_was" ]] && echo same)" "same same"

# the line the ✋ gave, as it gave it
move="$(grep -o 'git -C .* worktree move .*' "$fixture/out")"
eval "$move"; claim "t7 · the new tree moves aside by the line it was given" "$? · $([[ -d "$(tree_of gadget.quotes-2)" && ! -e "$(tree_of gadget.quotes)" ]] && echo moved)" "0 · moved"
printf 'mkdir -p node_modules/half; echo "ERR_PNPM_FETCH_404  the registry has no x"; exit 1\n' >"$fixture/pnpm.act"
types t7 git.tree.rethaw --name gadget.quotes --mode apply; rc=$?
claim "t7 · the install fails: 💥 with its own error, and the files are laid" "$rc · $(said 'the registry has no x') · $([[ -f "$(tree_of gadget.quotes)/notes.md" ]] && echo laid) · $(crew_up_count gadget.quotes)" "1 · 1 · laid · 0 0"

rm "$fixture/pnpm.act"
types t8 git.tree.rethaw --name gadget.quotes --mode apply; rc=$?
claim "t8 · once more: on from the install, and both clones are up" "$rc · $(said 'fetched') · $(crew_up_count gadget.quotes)" "0 · 0 · 2 2"
claim "t8 · each in its own duct and conversation" "$(jq -r '"\(.tmux) \(.sessionId)"' "$(tree_of gadget.quotes)/$ACTOR_AMBIENT"/sessions/*.json | sort -u | paste -sd'|')" "gadget_quotes/mechanic:0.0 $session_a|gadget_quotes/reviewer:0.0 $session_b"
claim "t8 · each is told, once, how long it slept" "$(grep -c 'called back' "$(talk_of gadget.quotes "$session_a")") $(grep -c 'called back' "$(talk_of gadget.quotes "$session_b")")" "1 1"
story+="## t8 · what its mechanic is told"$'\n'"$(jq -r 'select(.type == "user") | .text' "$(talk_of gadget.quotes "$session_a")" | tail -n +2 | sed -E 's/[0-9]{4}-[0-9]{2}-[0-9]{2}( [0-9:]+Z)?/<when>/g' | sed -E "s#$fixture#<fixture>#g; s#/$ME/#/<seat>/#g")"$'\n\n'

claim "t9 · edits, its commit, and .temp: each file as at t0" "$(diff <(printf '%s\n' "$was") <(digest gadget.quotes) | head -n 5)" ""
claim "t9 · and its log" "$([[ "$(gx -C "$(tree_of gadget.quotes)" log --format='%H %s' -5)" == "$was_log" ]] && echo same)" same

pass; claim "t10 · a pass puts it once more, a daily copy as any" "$? · $(status .verdict)" "0 · ok"
types t10 git.tree.freeze set --name gadget.quotes --into deep --mode apply; claim "t10 · frozen again: an address of its own" "$? · $(freezes_of gadget.quotes | grep -c 'crew.json$')" "0 · 2"

types t11 git.tree.freeze get; claim "t11 · each at the tier the story left it" "$? · $(sed -n '/├─ live/,/├─ warm/p' "$fixture/out" | grep -cE 'gadget\.(asks|hung) ') $(sed -n '/├─ deep/,/├─ iron/p' "$fixture/out" | grep -cE 'gadget\.(quotes|tidy|stray) ')" "0 · 2 3"
play_snap_verify dir="$HERE/.play/permanent/prove.git-tree-freeze-journey.snap" name=story actual="$story" || failed=1

[[ "$failed" -ne 0 ]] && { echo "💥 MalfunctionError: a claim failed" >&2; exit 1; }
echo "🌲 all claims passed ✔"
