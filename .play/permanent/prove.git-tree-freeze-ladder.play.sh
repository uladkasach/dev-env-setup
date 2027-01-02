#!/usr/bin/env bash
######################################################################
# .what = a crew goes down each tier and back up, and the tier is read from what is there
#
# .why the tier rule first: the freeze, the rethaw, the restore, the pass, and the read all ask it, so one
#   wrong line of it moves a crew that should have been left alone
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

echo "🌲 prove.git-tree-freeze-ladder"

# shellcheck source=/dev/null
source "$HERE/src/grove.provision/5.devtools/5.27.backup/grove.backup.sh"

######################################################################
# the tier rule, whole: <the case> | <tier> | <beside> | <facts>
#   D = a dir · F = its freeze is f1 · each letter pair below is spelled out in json, so no line needs a key
######################################################################
echo "   the tier, from the facts alone"
tier_case() { # <name> <tier> <beside> <dir> <packed> <gone> <bucket>
  local facts
  facts="$(jq -nc --argjson dir "$4" --argjson packed "$5" --argjson gone "$6" --argjson bucket "$7" '{ dir: $dir, packed: $packed, gone: $gone, bucket: $bucket }')"
  claim "$1" "$(printf '%s\n' "$facts" | grove_backup_frozen_tier_of_facts)" "$2"$'\t'"$3"
}
dir() { jq -nc --arg f "${1:-}" --arg u "${2:-}" --argjson run "${3:-false}" --argjson out "${4:-false}" '{ freeze: (if $f == "" then null else $f end), unfinished: (if $u == "" then null else $u end), clone_runs: $run, modules_out: $out }'; }
one() { printf '{"freeze":"%s"}' "$1"; }
deep() { printf '{"freeze":"%s","rethawed":%s}' "$1" "${2:-false}"; }
none=null

tier_case "naught anywhere"                                              none none                "$none" "$none" "$none" "$none"
tier_case "a dir, a clone runs"                                          live none                "$(dir "" "" true)" "$none" "$none" "$none"
tier_case "a dir, a clone runs, its modules out"                         live none                "$(dir "" "" true true)" "$none" "$none" "$none"
tier_case "a dir, no clone"                                              warm none                "$(dir)" "$none" "$none" "$none"
tier_case "a dir, no clone, its modules out"                             cool none                "$(dir "" "" false true)" "$none" "$none" "$none"
tier_case "packed alone"                                                 cold none                "$none" "$(one f1)" "$none" "$none"
tier_case "in the bucket alone"                                          deep none                "$none" "$none" "$none" "$(deep f1)"
tier_case "in the bucket, called back since: naught is frozen"           none none                "$none" "$none" "$none" "$(deep f1 true)"

echo "   the two that are no tier"
tier_case "a dir a rethaw laid in part, from its own packed copy"        "rethaw unfinished" none "$(dir "" rethaw)" "$(one f1)" "$none" "$none"
tier_case "the same, its freeze in the bucket too"                       "rethaw unfinished" none "$(dir "" rethaw)" "$(one f1)" "$none" "$(deep f1)"
tier_case "the same, another freeze in the bucket"                       "rethaw unfinished" deep "$(dir "" rethaw)" "$(one f1)" "$none" "$(deep f2)"
tier_case "a dir a restore laid in part"                                 "restore unfinished" none "$(dir "" restore)" "$none" "$none" "$none"
tier_case "no dir, a gone/ and its packed/"                              "freeze unfinished" none "$none" "$(one f1)" "$(one f1)" "$none"
tier_case "no dir, a gone/ alone"                                        "freeze unfinished" none "$none" "$none" "$(one f1)" "$none"

echo "   one freeze is one crew, wherever its copies sit"
tier_case "a crew cut right after it was packed: the dir is whole, and wins" cool none            "$(dir f1 "" false true)" "$(one f1)" "$none" "$none"
tier_case "a crew just laid, its packed copy not yet out"                cool none                "$(dir f1 "" false true)" "$(one f1)" "$none" "$(deep f1)"
tier_case "a crew just laid from deep, its freeze still open"            live none                "$(dir f1 "" true)" "$none" "$none" "$(deep f1)"
tier_case "a crew just fetched from deep"                                cold none                "$none" "$(one f1)" "$none" "$(deep f1)"
tier_case "a deep cut once its record landed"                            cold none                "$none" "$(one f1)" "$none" "$(deep f1)"
tier_case "frozen again: its older freeze was called back"               cold none                "$none" "$(one f2)" "$none" "$(deep f1 true)"

echo "   [freeze.i004] another crew of that name is beside it"
tier_case "a new tree at the path of a cold crew"                        warm cold                "$(dir)" "$(one f1)" "$none" "$none"
tier_case "a new tree at work, there too"                                live cold                "$(dir "" "" true)" "$(one f1)" "$none" "$none"
tier_case "a new tree, and a gone/ that is not its own"                  warm cold                "$(dir)" "$none" "$(one f1)" "$none"
tier_case "a new tree, put down since, and a cold crew"                  warm cold                "$(dir f2)" "$(one f1)" "$none" "$none"
tier_case "a new tree at rest, and a deep crew of its name"              warm deep                "$(dir)" "$none" "$none" "$(deep f1)"
tier_case "a new tree at work, and a deep crew of its name"              live deep                "$(dir "" "" true)" "$none" "$none" "$(deep f1)"
tier_case "a cold crew, and a deep one of its name"                      cold deep                "$none" "$(one f2)" "$none" "$(deep f1)"
tier_case "a new tree, a cold crew, and a deep one: the grove's is named first" warm cold         "$(dir)" "$(one f2)" "$none" "$(deep f1)"

# the rule goes over a grove's crews in one read, in the order they came
bulk="$({ jq -nc --argjson d "$(dir)" '{ dir: $d, packed: null, gone: null, bucket: null }'; jq -nc '{ dir: null, packed: { freeze: "f1" }, gone: null, bucket: null }'; } | grove_backup_frozen_tier_of_facts | cut -f1 | paste -sd' ')"
claim "many crews, one read, in order" "$bulk" "warm cold"

######################################################################
# the ladder itself, on a fixture grove
######################################################################
BUNDLE="$HERE/src/grove.provision/5.devtools/5.27.backup"
export GROVE_ENV_SERVER=cloud@aws.ec2
fixture="$(mktemp -d)"
ME="$(id -un)"
trap 'crews_down; rm -rf "$fixture"' EXIT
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
snapdir="$HERE/.play/permanent/prove.git-tree-freeze-ladder.snap"
snap() { play_snap_verify dir="$snapdir" name="$1" actual="$(crew_masked <"$fixture/out")" || failed=1; }
freeze() { ( freeze_main "$@" ) >"$fixture/out" 2>&1; }
has() { [[ -e "$1" || -L "$1" ]] && echo yes || echo no; }
tombstone_snap() { play_snap_verify dir="$snapdir" name="$1" actual="$(crew_masked <"$qdir" | sed -E 's/[0-9]{4}-[0-9]{2}-[0-9]{2} [0-9]{2}:[0-9]{2} UTC/<when>/; s/freeze=[^/]+Z/freeze=<when>/')" || failed=1; }
# .what = who would make the tree again is stopped by git, and naught of the frozen one moves
sprout_refused() { # <when>
  local was
  was="$(sha256sum "$qdir")"
  claim "$1, git makes no tree in its place, not by force" "$(gx -C "$gadget" worktree add -q -b sprout "$qdir" origin/main 2>/dev/null && echo made) $(gx -C "$gadget" worktree add -q --force -b sprout "$qdir" origin/main 2>/dev/null && echo made) $([[ "$(sha256sum "$qdir")" == "$was" ]] && echo same)" "  same"
  gx -C "$gadget" branch -q -D sprout 2>/dev/null
  grove_backup_s3_list "" "$fixture/listed"
  claim "$1, a restore of a daily copy is refused, as ever" "$(grove_backup_lay_admits "user=$ME/org=acme/repo=gadget/tree=$q" "$fixture/listed"; echo $?)" 1
}

echo "   the steps from one tier to another"
steps_case() { claim "$1 → $2$([[ "$3" == false ]] && echo ', a process left')" "$(freeze_steps_of "$1" "$2" "$3" | paste -sd' ')" "$4"; }
steps_case live deep false "warm cool cold deep"
steps_case live warm false "warm"
steps_case warm warm true  ""
steps_case warm warm false "warm"
steps_case cool deep true  "warm cool cold deep"
steps_case cool cool true  ""
steps_case cold deep true  "deep"
steps_case cold cold true  ""
steps_case deep deep true  ""
steps_case deep cool true  ""

echo "   down, a tier at a time"
session_a=0b7ef5f1-1c1b-4c5e-9f51-0123456789ab session_b=1c8ef5f1-1c1b-4c5e-9f51-0123456789ab
q=gadget.feat-q
qdir="$(tree_of "$q")"
frozen="$seat/.local/share/grove-freeze/acme/gadget/$q"
crew_make "$q"
clone_up "$q" mechanic "$session_a"
clone_up "$q" reviewer "$session_b" waiting
window_up "$q" foreman
before="$(crew_digest "$q")"

freeze set --name "$q" --into deep; claim "no --mode: a plan" "$?" 0; snap plan.live-to-deep
claim "a plan changes naught" "$([[ "$(crew_digest "$q")" == "$before" ]] && echo same) · $(crew_up_count "$q")" "same · 2 3"

freeze set --name "$q" --into warm --mode apply; claim "live → warm" "$?" 0; snap apply.warm
claim "its clones and its windows are gone, its files as they were" "$([[ "$(crew_digest "$q")" == "$before" ]] && echo same) · $(crew_up_count "$q")" "same · 0 0"
record="$gadget/.git/worktrees/$q/grove-freeze.json"
claim "each clone that was open is on record, with its duct" "$(jq -c '[.seats[] | [.role, .ran, .session, .tmux.session]] | sort' "$record")" \
  "[[\"foreman\",false,null,\"gadget.feat-q/foreman\"],[\"mechanic\",true,\"$session_a\",\"gadget.feat-q/mechanic\"],[\"reviewer\",true,\"$session_b\",\"gadget.feat-q/reviewer\"]]"
freeze set --name "$q" --into warm --mode apply; claim "warm again: naught to do" "$?" 0; snap apply.warm.again

freeze set --name "$q" --into cool --mode apply; claim "warm → cool" "$?" 0; snap apply.cool
claim "its packages are out, and naught else" "$(has "$qdir/node_modules") · $([[ "$(crew_digest "$q")" == "$before" ]] && echo same)" "no · same"
claim "the seats are still on record" "$(jq '[.seats[] | select(.ran)] | length' "$record")" 2

freeze set --name "$q" --into cold --mode apply; claim "cool → cold" "$?" 0; snap apply.cold
claim "a tombstone sits where its dir was; its entry is gone, its branch is here" "$(sits "$qdir") $(has "$gadget/.git/worktrees/$q") $(gx -C "$gadget" rev-parse -q --verify refs/heads/feat-q >/dev/null && echo yes)" "tombstone no yes"
tombstone_snap tombstone.cold
sprout_refused "at cold"
claim "two files and a record, and no other" "$(find "$frozen" -type f -printf '%P\n' | sort | paste -sd' ')" "packed/contribution.tar.gz packed/conversation.tar.gz packed/crew.json"
claim "the seat's alone" "$(stat -c %a "$frozen/packed" "$seat/.local/share/grove-freeze" | paste -sd' ')" "700 700"
freeze set --name "$q" --into cold --mode apply; claim "cold again: naught to do" "$?" 0; snap apply.cold.again

freeze set --name "$q" --into deep; claim "a plan of the last step" "$?" 0; snap plan.cold-to-deep
freeze set --name "$q" --into deep --mode apply; claim "cold → deep" "$?" 0; snap apply.deep
at_deep="$(find "$BUCKET/grove=grove-1/bound=inside/user=$ME/org=acme/repo=gadget/tree=$q" -type f ! -name '*.sha' -printf '%f\n' | sort | paste -sd' ')"
claim "in the bucket: two files, their label, a record" "$at_deep" "contribution.tar.gz contribution.tar.gz.tag conversation.tar.gz conversation.tar.gz.tag crew.json"
claim "naught of it is on the grove" "$(has "$frozen") $(gx -C "$gadget" rev-parse -q --verify refs/heads/feat-q >/dev/null && echo yes || echo no) $(has "$seat/.local/share/grove-freeze/acme") $(gx -C "$gadget" config --get-regexp '^branch\.feat-q\.' >/dev/null && echo yes || echo no)" "no no no no"
claim "but its tombstone, which says it is in the backup now" "$(sits "$qdir")" tombstone; tombstone_snap tombstone.deep
sprout_refused "at deep"
# who types `git tree` reads the way back, and naught is made or deleted
aliased() { (cd "$gadget" && bash -c 'source "$1" >/dev/null 2>&1; shift; git_alias_tree "$@"' _ "$HERE/src/grove.provision/2.shell/2.7.aliases/bash_aliases.sh" "$@") 2>&1; }
for words in "get feat-q" "set feat-q --from main" "del feat-q" "del --repo gadget --name feat-q"; do
  # shellcheck disable=SC2086
  told="$(aliased $words)"; claim "git tree $words: it says the way back, and leaves it" "$? · $(grep -c "rethaw --name acme/$q --mode apply\$" <<<"$told") · $(sits "$qdir")" "1 · 1 · tombstone"
done
freeze set --name "$q" --into deep --mode apply; claim "deep again: naught to do" "$?" 0; snap apply.deep.again
command rm -f "$qdir"; freeze set --name "$q" --into deep --mode apply; claim "a hand deleted its tombstone: the same line puts it back" "$? · $(sits "$qdir")" "0 · tombstone"
freeze set --name "$q" --into warm --mode apply; claim "a freeze never calls a crew back up" "$?" 2; snap refuse.upward

echo "   down in one go"
w=gadget.feat-w
crew_make "$w"
clone_up "$w" mechanic "$session_a"
mkdir -p "$fixture/tmp/claude-$(id -u)/$(crew_slug_of "$(tree_of "$w")")"
# its work has landed, and origin let its branch go: the branch tracks one that is not there
gx -C "$gadget" config branch.feat-w.remote origin; gx -C "$gadget" config branch.feat-w.merge refs/heads/feat-w
claim "its branch tracks one origin no longer has" "$(gx -C "$gadget" for-each-ref --format='%(upstream:track)' refs/heads/feat-w)" "[gone]"
freeze set --name "$w" --into deep --mode apply; claim "live → deep" "$?" 0; snap apply.live-to-deep
claim "the clone's trace in /tmp went too" "$(find "$fixture/tmp" -mindepth 2 | wc -l)" 0
claim "pnpm's cache was pruned once a node_modules went" "$(sort -u "$fixture/pnpm.calls")" "store prune"

[[ "$failed" -ne 0 ]] && { echo "💥 MalfunctionError: a claim failed" >&2; exit 1; }
echo "🌲 all claims passed ✔"
exit 0
