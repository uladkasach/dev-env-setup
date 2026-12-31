#!/usr/bin/env bash
######################################################################
# .what = the frozen crew, read alone: where it sits, what tier it is at, and its one record
#
# .why apart from the acts (grove.backup.frozen.acts.sh): the pass and the restore must know a frozen crew
#   when they meet one, and neither may ever move one
#
# .the words
#   tier    live · warm · cool · cold · deep, from the top down (blueprint, "the tier is read from what is there")
#   freeze  the time a crew's pack began, `YYYY-MM-DDTHHMMSSZ`: the name of that one freeze, wherever its
#           copies sit
#   packed/ a crew's two files and its record, on the grove · gone/ its dir, renamed there, about to be deleted
######################################################################

# the one version of the record this engine writes, and the latest it reads
GROVE_BACKUP_FROZEN_RECORD_VERSION=1
# its name in the git dir of a tree that is still a dir
GROVE_BACKUP_FROZEN_RECORD_NAME=grove-freeze.json
# each permission mode claude boots with, less the one that asks no human at all
GROVE_BACKUP_FROZEN_MODES=(acceptEdits auto default dontAsk plan)

# each entry of a worktree's git dir that a freeze leaves behind at no loss: git makes it again, or it is ours.
#   `refs` and `config.worktree` are asked on their own (grove_backup_frozen_carries_git)
GROVE_BACKUP_FROZEN_GIT_LEFT=(commondir gitdir logs refs FETCH_HEAD COMMIT_EDITMSG AUTO_MERGE config.worktree locked
                              install-begun install-begun.new "$GROVE_BACKUP_FROZEN_RECORD_NAME" "$GROVE_BACKUP_FROZEN_RECORD_NAME.new")

######################################################################
# .what = each entry of a worktree's git dir that rides with a frozen crew, past those a daily pack takes
# usage: grove_backup_frozen_git_rides <git dir, or the packed copy of one>
# .why whole, and by what it is not: a clone and its tools leave files of their own there, such as what a rebase
#   set aside. a list of those would lose the next one
# .why never a link, nor a dir with one in it: git writes through it, to wherever it leads
######################################################################
grove_backup_frozen_git_rides() {
  local entry name known
  for entry in "$1"/* "$1"/.[!.]*; do
    [[ -e "$entry" && ! -L "$entry" ]] || continue
    name="${entry##*/}"
    for known in "${GROVE_BACKUP_UNIT_GIT_STATE[@]}" "${GROVE_BACKUP_FROZEN_GIT_LEFT[@]}"; do [[ "$name" == "$known" ]] && continue 2; done
    # an empty dir has no work in it
    [[ -d "$entry" && -z "$(find "$entry" ! -type d -print -quit 2>/dev/null)" ]] && continue
    [[ "$name" =~ ^[A-Za-z0-9._@:=+,-]+$ && -z "$(find "$entry" ! -type d ! -type f -print -quit 2>/dev/null)" ]] || continue
    printf '%s\n' "$name"
  done
}

# .what = the dir of what is frozen of one crew on this grove
# .why there: it is the seat's alone, and outside both ~/git and the home dirs a pass reads, so no walk
#   takes a packed crew for a tree
grove_backup_frozen_dir() { # <org> <repo> <tree>
  printf '%s/.local/share/grove-freeze/%s/%s/%s' "$(grove_backup_seat_home)" "$1" "$2" "$3"
}

# the first words of the tombstone, the note a frozen crew leaves where its dir was: a plain file, so git makes no
#   tree there, and who reads it is told how to call the crew back (git.tree.freeze.operations.sh writes it)
GROVE_BACKUP_FROZEN_TOMBSTONE_LEAD="🧊 frozen, not lost: "

# .what = is <path> the tombstone of a frozen crew, and no dir of one? rc 0 = yes
grove_backup_frozen_tombstone_is() { [[ -f "$1" && ! -L "$1" && "$(head -c 400 -- "$1" 2>/dev/null | head -n 1)" == "$GROVE_BACKUP_FROZEN_TOMBSTONE_LEAD"* ]]; }

# .what = does aught but a tombstone sit at the path of a crew? rc 0 = yes
grove_backup_frozen_path_is_taken() { [[ -e "$1" || -L "$1" ]] && ! grove_backup_frozen_tombstone_is "$1"; }

# .what = is this text the name of a freeze? rc 0 = yes
grove_backup_freeze_is_valid() { [[ "$1" =~ ^[0-9]{4}-[0-9]{2}-[0-9]{2}T[0-9]{6}Z$ ]]; }

# .what = each crew that has a dir under grove-freeze/ → "<path of the crew><TAB><unit>" lines
# .why the dir says whose it is: at cold a crew has no tree a walk could find
grove_backup_frozen_walk() {
  local home dir rest org repo tree
  home="$(grove_backup_seat_home)"
  for dir in "$home"/.local/share/grove-freeze/*/*/*/; do
    [[ -d "$dir" ]] || continue
    rest="${dir%/}"; rest="${rest#"$home"/.local/share/grove-freeze/}"
    org="${rest%%/*}"; tree="${rest##*/}"; repo="${rest#*/}"; repo="${repo%%/*}"
    grove_backup_unit_field_is_valid "$org" && grove_backup_unit_field_is_valid "$repo" && grove_backup_unit_field_is_valid "$tree" || continue
    printf '%s/git/%s/_worktrees/%s\tuser=%s/org=%s/repo=%s/tree=%s\n' "$home" "$org" "$tree" "${home##*/}" "$org" "$repo" "$tree"
  done
}

# .what = each crew at cold, for the walk of a pass: kind `packed`, its path the dir of its two files
# usage: grove_backup_frozen_cold_walk     prints lines as grove_backup_units_walk does
# .why a crew whose own dir is still there rides as that dir: a freeze cut before it took the dir away
# .why another tree at its path is a gap: both would ride at one address, and the tree is the one that moves
grove_backup_frozen_cold_walk() {
  local path unit dir gd user
  user="$(grove_backup_seat_home)"; user="${user##*/}"
  while IFS=$'\t' read -r path unit; do
    dir="$(grove_backup_frozen_dir "$(grove_backup_unit_field "$unit" org)" "$(grove_backup_unit_field "$unit" repo)" "$(grove_backup_unit_field "$unit" tree)")"
    [[ -f "$dir/packed/contribution.tar.gz" ]] || continue
    if grove_backup_frozen_path_is_taken "$path" && ! grove_backup_restore_is_unfinished "$path"; then
      gd="$(grove_backup_git "$path" rev-parse --absolute-git-dir 2>/dev/null)"
      [[ -n "$gd" && "$(jq -r '.freeze // "none"' "$gd/$GROVE_BACKUP_FROZEN_RECORD_NAME" 2>/dev/null)" == "$(jq -r '.freeze // ""' "$dir/packed/crew.json" 2>/dev/null)" ]] && continue
      printf 'gap\t%s\t%s\t%s\ta frozen crew of this name is not backed up, since another tree sits at its path; it is whole on this grove: %s\n' "$user" "$path" "$unit" "$dir/packed"
      continue
    fi
    printf 'packed\t%s\t%s\t%s\n' "$user" "$dir/packed" "$unit"
  done < <(grove_backup_frozen_walk)
}

# .what = is this crew's freeze in the bucket already, its record too, while its files are still here? rc 0 = yes
# .why asked by a pass: a daily copy put after the record would read as another crew's, a later one of its name
grove_backup_frozen_is_put() { # <dir of what is frozen of it> <unit> <scratch>
  [[ -e "$1/put-begun" ]] || return 1
  grove_backup_s3_head "$(grove_backup_frozen_key "$GROVE_BACKUP_GROVE" "$2" "$(jq -r '.freeze // ""' "$1/packed/crew.json" 2>/dev/null)" crew.json)" "$3/head"
}

######################################################################
# .what = where one crew sits now, for a pass that walked a while ago → "<kind><TAB><path>", asked under its lock
# usage: grove_backup_frozen_now <kind> <path of the crew> <unit> <scratch>
#   prints `worktree` and its dir · `packed` and its two files' dir · `deep`, where it needs no daily copy ·
#   or naught, where it is in no place a freeze puts one
# .why asked again: a pass runs for an hour or more, and a freeze or a rethaw may move a crew within it
######################################################################
grove_backup_frozen_now() {
  local path="$2" unit="$3" tmp="$4" dir
  dir="$(grove_backup_frozen_dir "$(grove_backup_unit_field "$unit" org)" "$(grove_backup_unit_field "$unit" repo)" "$(grove_backup_unit_field "$unit" tree)")"
  [[ "$1" == packed ]] && path="$(grove_backup_seat_home)/git/$(grove_backup_unit_field "$unit" org)/_worktrees/$(grove_backup_unit_field "$unit" tree)"
  grove_backup_frozen_path_is_taken "$path" && ! grove_backup_restore_is_unfinished "$path" && { printf 'worktree\t%s\n' "$path"; return 0; }
  if [[ -f "$dir/packed/contribution.tar.gz" ]]; then
    grove_backup_frozen_is_put "$dir" "$unit" "$tmp" && { printf 'deep\t\n'; return 0; }
    printf 'packed\t%s\n' "$dir/packed"
    return 0
  fi
  # naught of it here: it went deep, or a hand deleted it. the bucket says which
  grove_backup_s3_list "grove=$GROVE_BACKUP_GROVE/$GROVE_BACKUP_BOUND_INSIDE/$unit/freeze=" "$tmp/freezes" || return 0
  [[ "$(grove_backup_frozen_bucket_get "$tmp/freezes" "$unit" | jq -r '. != null and (.rethawed | not)')" == true ]] && printf 'deep\t\n'
  return 0
}

######################################################################
# a freeze in the bucket: its two files, its record beside them, and `rethaw.json` once it was called back
######################################################################

# .what = the address of one file of a freeze
grove_backup_frozen_key() { # <grove> <unit> <freeze> <file>
  printf 'grove=%s/%s/%s/freeze=%s/%s' "$1" "$GROVE_BACKUP_BOUND_INSIDE" "$2" "$3" "$4"
}

######################################################################
# .what = the newest whole freeze of each crew a list of the bucket has
# usage: grove_backup_frozen_bucket_walk <list>
#   out: "<unit><TAB><freeze><TAB><grove><TAB><when its record was put><TAB><rethawed: true|false>" lines
# .why its record is what counts: it goes up last, so a freeze with none was cut, and is no copy of a crew
# .why the call back counts from either grove: one that replaced another reads the old one's files, and may
#   write its own address alone
######################################################################
grove_backup_frozen_bucket_walk() {
  grep -F '/freeze=' "$1" | grove_backup_key_parse | awk -F'\t' -v OFS='\t' '
    $1 != "freeze" || $2 != "in" || $5 !~ /^[0-9-]+T[0-9]+Z$/ { next }
    { file = $6; sub(/^.*\//, "", file) }
    file == "rethaw.json" { back[$4, $5] = 1 }
    file == "crew.json" && $5 >= freeze[$4] { freeze[$4] = $5; grove[$4] = $3; at[$4] = $7 }
    END { for (unit in freeze) if (freeze[unit] != "") print unit, freeze[unit], grove[unit], at[unit], (((unit, freeze[unit]) in back) ? "true" : "false") }' \
    | LC_ALL=C sort
}

# .what = the same, of one crew → json { freeze, grove, at, rethawed }, or null
grove_backup_frozen_bucket_get() { # <list> <unit>
  grove_backup_frozen_bucket_walk "$1" | jq -nRc --arg unit "$2" '
    first(inputs | split("\t") | select(.[0] == $unit) | { freeze: .[1], grove: .[2], at: .[3], rethawed: (.[4] == "true") }) // null'
}

######################################################################
# .what = may a daily copy of a crew be laid in the place it had? a frozen one is called back, never laid over
# usage: grove_backup_lay_admits <unit> <list of the bucket> [<the day a human named>]
#   rc 0 = yes · 1 = the crew is frozen, here or in the bucket · 2 = the same, and a newer tree wore its name:
#     GROVE_BACKUP_LAY_NEWER_DAY names that tree's last day
# .why a copy put after the freeze is another tree's: a pass puts none of a crew once its freeze is whole
# .why a day a human named, at or past that tree's first, is an answer: they picked it over the frozen one
######################################################################
grove_backup_lay_admits() {
  local unit="${1%/actors}" list="$2" day="${3:-}" path dir freeze days
  GROVE_BACKUP_LAY_NEWER_DAY=""
  [[ "$(grove_backup_unit_kind "$unit")" == worktree ]] || return 0
  path="$(grove_backup_seat_home)/git/$(grove_backup_unit_field "$unit" org)/_worktrees/$(grove_backup_unit_field "$unit" tree)"
  # a whole tree is there: the lay keeps it
  grove_backup_frozen_path_is_taken "$path" && ! grove_backup_restore_is_unfinished "$path" && return 0
  dir="$(grove_backup_frozen_dir "$(grove_backup_unit_field "$unit" org)" "$(grove_backup_unit_field "$unit" repo)" "$(grove_backup_unit_field "$unit" tree)")"
  [[ -d "$dir/packed" || -d "$dir/gone" ]] && return 1
  freeze="$(grove_backup_frozen_bucket_get "$list" "$unit")"
  [[ "$(jq -r '. == null or .rethawed' <<<"$freeze")" == true ]] && return 0
  days="$(grove_backup_key_parse <"$list" | awk -F'\t' -v u="$unit" -v at="$(jq -r .at <<<"$freeze")" '
    $1 == "daily" && $2 != "else" && ($4 == u || $4 == u "/actors") && $7 > at { print $5 }' | sort)"
  [[ -n "$days" ]] || return 1
  GROVE_BACKUP_LAY_NEWER_DAY="${days##*$'\n'}"
  [[ -n "$day" && ! "$day" < "${days%%$'\n'*}" ]] && return 0
  return 2
}

######################################################################
# .what = the tier of a name on this grove, and what sits beside it, from the facts alone
#   in:  one json line per crew, on stdin:
#          { "dir":    null | { "unfinished": null|"rethaw"|"restore", "freeze": null|"…", "clone_runs": bool, "modules_out": bool },
#            "packed": null | { "freeze": "…" },  "gone": null | { "freeze": "…" },
#            "bucket": null | { "freeze": "…", "rethawed": bool } }
#   out: "<tier><TAB><beside>" per line, in the same order
#          tier   live · warm · cool · cold · deep · none · `rethaw unfinished` · `restore unfinished` · `freeze unfinished`
#          beside none · cold · deep: another crew of that name, never a copy of this one
#
# .why pure, and in bulk: one rule for the freeze, the rethaw, the restore, the pass, and the read of 400
#   crews at once, each case of it a line of a test
# 🛑 .why each copy is compared by its freeze: the same freeze is the same crew, wherever its copies sit. so a
#   crew just fetched from deep has no one beside it, and one that wears an old name does
######################################################################
grove_backup_frozen_tier_of_facts() {
  jq -r '
    def other($own): . != null and .freeze != $own;
    . as $f
    | (if $f.bucket != null and ($f.bucket.rethawed | not) then $f.bucket else null end) as $deep
    | (if   $f.dir != null and $f.dir.unfinished != null then "\($f.dir.unfinished) unfinished"
       elif $f.dir != null and $f.dir.clone_runs then "live"
       elif $f.dir != null and $f.dir.modules_out then "cool"
       elif $f.dir != null then "warm"
       elif $f.gone != null then "freeze unfinished"
       elif $f.packed != null then "cold"
       elif $deep != null then "deep"
       else "none" end) as $tier
    # the freeze this tier is itself of: a rethaw under way is laid from the packed copy, so that is its own
    | (if   $tier == "rethaw unfinished" then ($f.packed.freeze // $f.dir.freeze)
       elif $f.dir != null then $f.dir.freeze
       elif $f.gone != null then $f.gone.freeze
       elif $f.packed != null then $f.packed.freeze
       else $deep.freeze end) as $own
    | (if   $f.dir != null and (($f.packed | other($own)) or ($f.gone | other($own))) then "cold"
       elif $f.dir == null and $f.gone != null and ($f.packed | other($own)) then "cold"
       elif ($deep | other($own)) and ($f.packed == null or $f.packed.freeze != $deep.freeze) then "deep"
       else "none" end) as $beside
    | "\($tier)\t\($beside)"'
}

######################################################################
# .what = read one crew's record, and refuse any that is not one this engine could have written
# usage: grove_backup_frozen_record_get <file> <org> <repo> <tree> [<grove> <freeze>]
#   prints the record afresh, each known field and no other
#   rc 0 · 1 = refused, GROVE_BACKUP_FROZEN_WHY names the field
# .why the grove and the freeze only where they are given: a record read from the bucket must name its own
#   address there, so another crew's, or an older freeze's, is refused. one on the grove may name the grove
#   this one replaced
#
# 🛑 .why every field is judged: the record comes back from a bucket a second box may have written, and a
#   rethaw builds a path, a tmux session, and a clone's boot line from it. a name goes into no command that
#   this did not first call plain
######################################################################
grove_backup_frozen_record_get() {
  local file="$1" org="$2" repo="$3" tree="$4" grove="${5:-}" freeze="${6:-}" out record kind value
  GROVE_BACKUP_FROZEN_WHY=""
  [[ -f "$file" && -r "$file" ]] || { GROVE_BACKUP_FROZEN_WHY="it is absent, or cannot be read"; return 1; }
  # no record of ours comes near this; one that does is no record
  [[ "$(stat -c %s "$file")" -le 1048576 ]] || { GROVE_BACKUP_FROZEN_WHY="it is larger than any record this engine writes"; return 1; }
  out="$(jq -c --argjson v "$GROVE_BACKUP_FROZEN_RECORD_VERSION" \
    --arg org "$org" --arg repo "$repo" --arg tree "$tree" --arg grove "$grove" --arg freeze "$freeze" \
    --args "$(grove_backup_frozen_record_rules)" -- "${GROVE_BACKUP_FROZEN_MODES[@]}" <"$file" 2>/dev/null)"
  [[ -n "$out" && "$(jq -s 'length' <<<"$out" 2>/dev/null)" == 1 ]] || { GROVE_BACKUP_FROZEN_WHY="it is not one json object"; return 1; }
  value="$(jq -r '.why // empty' <<<"$out")"
  [[ -z "$value" ]] || { GROVE_BACKUP_FROZEN_WHY="$value"; return 1; }
  record="$(jq -c '.record' <<<"$out")"

  # each name by the same rule a unit's fields pass, and each ref by the one a pack's refs pass
  while IFS=$'\t' read -r kind value; do
    [[ -n "$value" ]] || continue
    [[ "$kind" == branch ]] && { grove_backup_unit_ref_is_valid "$value" && continue; GROVE_BACKUP_FROZEN_WHY="branch is no ref git would make"; return 1; }
    grove_backup_unit_field_is_valid "$value" || { GROVE_BACKUP_FROZEN_WHY="$kind is not a plain name"; return 1; }
  done < <(jq -r '["org", .org], ["repo", .repo], ["tree", .tree], ["git_entry", .git_entry // ""], ["branch", .branch // ""],
                  (.seats[] | ["a seat'"'"'s role", .role]) | @tsv' <<<"$record")
  printf '%s\n' "$record"
}

# .what = the jq that judges a record's shape and builds it afresh → { "record": … } or { "why": "<field>" }
# .why one program of data, apart from its caller: each field has one line, and that line is its whole rule
grove_backup_frozen_record_rules() {
  cat <<'JQ'
def want($ok; $why): if $ok then . else error($why) end;
def text: type == "string" and (test("[\\x00-\\x1f\\x7f\\x{80}-\\x{9f}]") | not);
def shaped($re): type == "string" and test("\\A(?:" + $re + ")\\z");
def count: type == "number" and . >= 0 and . == floor;
def said: if type == "string" then gsub("[\\x00-\\x1f\\x7f\\x{80}-\\x{9f}]"; "?") else "" end;
def opt($re): . == null or shaped($re);
def file_rule: . == null or (type == "object" and (.sha256 | shaped("[0-9a-f]{64}")) and (.bytes | count));

def seat:
  want(type == "object"; "a seat is no object")
  | want(.role | text; "a seat's role is no text")
  | want(.session | opt("[0-9a-fA-F]{8}(?:-[0-9a-fA-F]{4}){3}-[0-9a-fA-F]{12}"); "a seat's session is no session id")
  | want(.config_dir | opt("\\.agent/\\.actors/[A-Za-z0-9._@+=-]+(?:/[A-Za-z0-9._@+=-]+)*") and (((. // "") | split("/") | index("..")) == null); "a seat's config_dir is outside the crew's own")
  | want(.mode == null or .mode == "bypassPermissions" or (.mode as $m | $ARGS.positional | index($m)) != null; "a seat's mode is not one claude has")
  | want((.enroll // []) as $e | ($e | type == "array") and (all($e[]; type == "string"))
         and (($e | length) == 0
              or (($e | length) == 2 and $e[0] == "--roles" and ($e[1] | shaped("[A-Za-z0-9+-][A-Za-z0-9,._+/-]*")))
              or (($e | length) == 1 and ($e[0] | shaped("@[A-Za-z0-9][A-Za-z0-9._-]*")))); "a seat's enroll is not one rhachet takes")
  | want(.tmux == null or ((.tmux | type == "object") and (.tmux.socket | shaped("/[A-Za-z0-9._/-]+")) and (.tmux.session | shaped("[A-Za-z0-9._@+-]+/[A-Za-z0-9._@+-]+"))); "a seat's tmux is not a session of ours")
  | { role, ran: (.ran == true), session, config_dir,
      mode: (if .mode == "bypassPermissions" then "acceptEdits" else .mode end), mode_was: (if .mode == "bypassPermissions" then .mode else null end),
      enroll: (.enroll // []), tmux: (if .tmux == null then null else { socket: .tmux.socket, session: .tmux.session } end) };

try (
  want(type == "object"; "it is not one json object")
  | want(.v | type == "number"; "v is no number")
  | want(.v <= $v; "it is of version \(.v), and this engine reads up to \($v): upgrade the engine of this box")
  | want(.v >= 1 and .v == (.v | floor); "v is no version")
  | want(.grove | shaped("[a-z0-9][a-z0-9-]{0,62}"); "grove is no grove's name")
  | want(($grove == "") or .grove == $grove; "grove is not the one it sits under")
  | want(.org == $org; "org is not the one it sits under")
  | want(.repo == $repo; "repo is not the one it sits under")
  | want(.tree == $tree; "tree is not the one it sits under")
  | want((.path | text) and ((.path | endswith("/git/\($org)/_worktrees/\($tree)")) or ($repo == $tree and (.path | endswith("/git/\($org)/\($repo)")))); "path is not where a crew of that name sits")
  | want(.branch | opt("refs/heads/.+") and ((. // "") | text); "branch is no branch")
  | want(.head_sha | opt("[0-9a-f]{40}(?:[0-9a-f]{24})?"); "head_sha is no commit")
  | want(.upstream | opt("[A-Za-z0-9._/@+#-]+"); "upstream is no branch")
  | want(.git_entry == null or (.git_entry | text); "git_entry is no text")
  | want(.freeze | opt("[0-9]{4}-[0-9]{2}-[0-9]{2}T[0-9]{6}Z"); "freeze is no time of a freeze")
  | want(($freeze == "") or .freeze == $freeze; "freeze is not the one it sits under")
  | want(.put_down == null or ((.put_down | type == "object") and (.put_down.at | shaped("[0-9]{4}-[0-9]{2}-[0-9]{2}T[0-9]{2}:[0-9]{2}:[0-9]{2}Z"))); "put_down has no time")
  | want(.put_down == null or (.put_down.idle_since | opt("[0-9]{4}-[0-9]{2}-[0-9]{2}T[0-9]{2}:[0-9]{2}:[0-9]{2}Z")); "put_down says no time it was idle since")
  | want(.seats | type == "array" and length <= 64; "seats is no list")
  | want((.files.contribution | file_rule) and (.files.conversation | file_rule); "files has no hash and size")
  | want(all((.bytes // {}, .counts // {}) | to_entries[]; .value | count); "a count is no number")
  | want((.let_go // []) | type == "array"; "let_go is no list")
  | { record: {
        v, grove, org, repo, tree, path, branch, head_sha, upstream, git_entry, freeze,
        put_down: (if .put_down == null then null else { at: .put_down.at, by: (.put_down.by | said | .[0:200]), idle_since: .put_down.idle_since } end),
        seats: [.seats[] | seat],
        files: { contribution: (.files.contribution // null), conversation: (.files.conversation // null) } | map_values(if . == null then null else { sha256, bytes } end),
        bytes: { laid: (.bytes.laid // 0), modules: (.bytes.modules // 0), ram: (.bytes.ram // 0) },
        let_go: [(.let_go // [])[] | said | .[0:400]],
        counts: { uncommitted: (.counts.uncommitted // 0), unpushed: (.counts.unpushed // 0), conversations: (.counts.conversations // 0), temp: (.counts.temp // 0) } } }
) catch { why: (if type == "string" then . else "it is not one json object" end) }
JQ
}
