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
# each permission mode claude boots with, less the one that asks no human at all
GROVE_BACKUP_FROZEN_MODES=(acceptEdits auto default dontAsk plan)

# .what = the dir of what is frozen of one crew on this grove
# .why there: it is the seat's alone, and outside both ~/git and the home dirs a pass reads, so no walk
#   takes a packed crew for a tree
grove_backup_frozen_dir() { # <org> <repo> <tree>
  printf '%s/.local/share/grove-freeze/%s/%s/%s' "$(grove_backup_seat_home)" "$1" "$2" "$3"
}

# .what = is this text the name of a freeze? rc 0 = yes
grove_backup_freeze_is_valid() { [[ "$1" =~ ^[0-9]{4}-[0-9]{2}-[0-9]{2}T[0-9]{6}Z$ ]]; }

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
  | want(.seats | type == "array" and length <= 64; "seats is no list")
  | want((.files.contribution | file_rule) and (.files.conversation | file_rule); "files has no hash and size")
  | want(all((.bytes // {}, .counts // {}) | to_entries[]; .value | count); "a count is no number")
  | want((.let_go // []) | type == "array"; "let_go is no list")
  | { record: {
        v, grove, org, repo, tree, path, branch, head_sha, upstream, git_entry, freeze,
        put_down: (if .put_down == null then null else { at: .put_down.at, by: (.put_down.by | said | .[0:200]) } end),
        seats: [.seats[] | seat],
        files: { contribution: (.files.contribution // null), conversation: (.files.conversation // null) } | map_values(if . == null then null else { sha256, bytes } end),
        bytes: { laid: (.bytes.laid // 0), modules: (.bytes.modules // 0), ram: (.bytes.ram // 0) },
        let_go: [(.let_go // [])[] | said | .[0:400]],
        counts: { uncommitted: (.counts.uncommitted // 0), unpushed: (.counts.unpushed // 0), conversations: (.counts.conversations // 0), temp: (.counts.temp // 0) } } }
) catch { why: (if type == "string" then . else "it is not one json object" end) }
JQ
}
