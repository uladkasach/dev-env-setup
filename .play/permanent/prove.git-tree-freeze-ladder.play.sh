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

echo "   another crew of that name is beside it"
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

[[ "$failed" -ne 0 ]] && { echo "💥 MalfunctionError: a claim failed" >&2; exit 1; }
echo "🌲 all claims passed ✔"
exit 0
