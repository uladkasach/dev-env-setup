#!/usr/bin/env bash
######################################################################
# .what = what the freeze and the rethaw of one crew share: a step's cause, the crew's facts, the bucket, its
#   lock, and the words for what it takes along
#
# .why SOURCED, never run: it declares, and acts on naught until a verb asks
######################################################################

FREEZE_DIR="$(dirname "$(realpath "${BASH_SOURCE[0]}")")"
for FREEZE_FILE in git.tree.operations.sh git.tree.crew.operations.sh git.tree.freeze.rules.sh; do
  # shellcheck source=/dev/null
  source "$FREEZE_DIR/$FREEZE_FILE" || { echo "💥 MalfunctionError: could not load $FREEZE_FILE beside this skill" >&2; exit 1; }
done

# .what = a step's cause and its way out, for the caller that prints them: one crew by name ends the verb,
#   and a sweep names it and goes on
FREEZE_WHY="" FREEZE_FIX=()
freeze_stop() { # <rc> <what> [<fix>…]
  local rc="$1"
  FREEZE_WHY="$2"
  shift 2
  FREEZE_FIX=("$@")
  return "$rc"
}

# .what = end the verb with the cause a step gave
freeze_refuse() { # <rc> [<line ahead of its fix>…]
  local rc="$1"
  shift
  [[ "$rc" -eq 1 ]] && malfunction "$FREEZE_WHY" "$@" "${FREEZE_FIX[@]}"
  constraint "$FREEZE_WHY" "$@" "${FREEZE_FIX[@]}"
}

# .what = the same, for a cause met ahead of the first act on the crew: it says the crew is as it was
# .why both are named where another tree sits at a frozen crew's path: the tier alone would be that tree's
freeze_refuse_whole() { # <rc>
  local said
  said="$(freeze_fact 'if .beside != "none" and .put_down == null then "each is as it was: the one here, \(.tier), and the frozen one, \(.beside)" else "it is as it was, \(.tier)" end' 2>/dev/null)"
  freeze_refuse "$1" "${said:-it is as it was}"
}

# .what = a line of a step as it goes; a sweep puts the crew's name ahead of it
FREEZE_SAY_LEAD=""
freeze_say() { echo "   ├─ $FREEZE_SAY_LEAD$1"; }

######################################################################
# the engine, and the one crew
######################################################################

# .what = load the backup engine, and each file of it that moves a crew, which a pass never loads
# .why by a function of each: a caller that sourced one already, as a play does, keeps what it has
freeze_engine_load() { # <function>=<the engine file that declares it>…
  local want
  engine_load
  for want in "$@"; do
    declare -F "${want%%=*}" >/dev/null && continue
    # shellcheck source=/dev/null
    source "$(engine_dir)/${want#*=}" || malfunction "could not load the acts of a freeze: $(engine_dir)/${want#*=}"
  done
}

# .what = the facts of the crew that was found, afresh, into <tmp>/facts.json. rc 1 = a read failed
freeze_facts_set() {
  # what this box cannot say of one crew, it cannot say of the next one either
  grove_facts_get "$GROVE_BACKUP_RUN_TMP/facts" "$CREW_PATH" || { GROVE_BACKUP_FROZEN_SHARED=1; freeze_stop 1 "$CREW_FACTS_WHY" "once it answers, run this again"; return; }
  crew_facts_get "$GROVE_BACKUP_RUN_TMP/facts" "$CREW_KIND" "$CREW_PATH" "$CREW_UNIT" "$FREEZE_INDEX" >"$GROVE_BACKUP_RUN_TMP/facts.json" \
    || { freeze_stop 1 "$(<"$GROVE_BACKUP_RUN_TMP/facts/why")"; return; }
  freeze_beside_set
}
# .what = one fact of the crew at hand, by a jq path
freeze_fact() { jq -r "$1" "$GROVE_BACKUP_RUN_TMP/facts.json"; }

# .what = the branch of another crew of this name that is at deep: it is in its record alone, and a human tells the
#   two apart by it
freeze_beside_set() {
  [[ "$(freeze_fact .beside)" == deep ]] || return 0
  [[ -f "$GROVE_BACKUP_RUN_TMP/beside.json" ]] || freeze_deep_record_get "$GROVE_BACKUP_RUN_TMP/beside.json" || return
  jq -c --slurpfile beside "$GROVE_BACKUP_RUN_TMP/beside.json" '.beside_branch = $beside[0].branch' "$GROVE_BACKUP_RUN_TMP/facts.json" >"$GROVE_BACKUP_RUN_TMP/facts.new" \
    && mv -f -- "$GROVE_BACKUP_RUN_TMP/facts.new" "$GROVE_BACKUP_RUN_TMP/facts.json"
}

# .what = the record of the crew of this name that is in the bucket, judged, into <out>; as it came, into <out>.raw
freeze_deep_record_get() { # <out>
  local freeze
  freeze="$(freeze_fact .bucket.freeze)"
  grove_backup_s3_get "$(grove_backup_frozen_key "$(freeze_fact .bucket.grove)" "$CREW_UNIT" "$freeze" crew.json)" "$1.raw" \
    || { grove_backup_frozen_s3_stop $?; freeze_stop $? "$GROVE_BACKUP_FROZEN_WHY" "${GROVE_BACKUP_FROZEN_FIX[@]}"; return; }
  grove_backup_frozen_record_get "$1.raw" "$(freeze_fact .org)" "$(freeze_fact .repo)" "$(freeze_fact .tree)" "" "$freeze" >"$1" && return 0
  rm -f -- "$1"
  freeze_stop 2 "the record of the crew at deep is refused: $GROVE_BACKUP_FROZEN_WHY" "naught was changed. a freeze writes a whole one, so read who wrote this: $GIT_TREE_AT rhx git.tree.backup.get --from $(freeze_fact .bucket.grove) --list"
}

# .what = is the crew at rest: put down on record, and no process or window of it left? prints true|false
freeze_is_settled() { freeze_fact '.put_down != null and (.clones + .unread + .processes + .windows | length) == 0'; }

######################################################################
# .what = the tombstone of a frozen crew: a plain file where its dir was, which says it is whole, where it went, and
#   the one line that calls it back
# usage: freeze_tombstone_set <cold|deep> <its freeze> [<the grove whose backup has it>]
#   rc 0 = it is there, or a tree sits there, which is another crew's · 1 = it could not be written
# .why at the very path: git makes no tree there, so who would sprout the crew again is stopped, and who looks for
#   its dir finds the way back. a rethaw takes it out as it lays the crew
# .why its org goes ahead of its name: that line fits one crew alone, whatever else is on the grove
######################################################################
freeze_tombstone_set() {
  local new="$GROVE_BACKUP_RUN_TMP/tombstone"
  grove_backup_frozen_path_is_taken "$CREW_PATH" && return 0
  freeze_tombstone_text "$@" >"$new" || return 1
  [[ -e "$CREW_PATH" ]] && cmp -s -- "$new" "$CREW_PATH" && return 0
  chmod 444 -- "$new" && mkdir -p -- "${CREW_PATH%/*}" && mv -fT -- "$new" "$CREW_PATH" 2>/dev/null
}

# .what = what a tombstone says: that it is frozen and not lost, since when, where it is, and the line that calls it back
freeze_tombstone_text() { # <cold|deep> <its freeze> [<the grove whose backup has it>]
  local tree="${CREW_PATH##*/}" where
  where="packed on this grove, at $(grove_backup_frozen_dir_of "$CREW_UNIT")/packed"
  [[ "$1" == deep ]] && where="in the camp backup, at $(grove_backup_frozen_key "$3" "$CREW_UNIT" "$2" "")"
  printf '%s%s\n' "$GROVE_BACKUP_FROZEN_TOMBSTONE_LEAD" "$tree"
  printf '   ├─ %s\n' "do not make this tree again. its files, its commits, and its conversations are whole" \
    "frozen since: ${2:0:10} ${2:11:2}:${2:13:2} UTC" "it is $where"
  printf '   └─ to call it back, each clone in its own window: %s\n' "$GIT_TREE_AT rhx git.tree.rethaw --name $(grove_backup_unit_field "$CREW_UNIT" org)/$tree --mode apply"
}

# .what = the same, from the crew's facts as they were last read; naught for one that is at no such tier
freeze_tombstone_of_facts() {
  local tier freeze grove
  IFS=$'\t' read -r tier freeze grove < <(jq -r '(if .tier == "cold" then .packed elif .tier == "deep" then .bucket else null end) as $f | select($f != null) | [.tier, $f.freeze, ($f.grove // "-")] | @tsv' "$GROVE_BACKUP_RUN_TMP/facts.json")
  [[ -z "$tier" ]] || freeze_tombstone_set "$tier" "$freeze" "$grove"
}

# .what = what a crew at deep has here on purpose, once naught else is left: its tombstone
freeze_left_said() { grove_backup_frozen_tombstone_is "$CREW_PATH" && printf 'its tombstone alone, %s' "$CREW_PATH" || printf 'naught'; }

# .what = this grove's own name, where the bucket is not asked for it
freeze_grove_name_set() {
  GROVE_BACKUP_GROVE="$(grove_backup_decl_read "$(grove_backup_name_file)" "$GROVE_BACKUP_SLUG_PATTERN")" \
    || constraint "this grove has no name of its own yet" "owed by ahbode/infrastructure: the grove name, declared at $(grove_backup_name_file)"
}

# .what = reach the bucket and list it, this grove's and the one it replaced, into <tmp>/index
# .why asked before the first act: a crew put down for a bucket that does not answer would stop halfway
freeze_bucket_open() {
  local tmp="$GROVE_BACKUP_RUN_TMP" grove
  grove_backup_reach_check yes || return 2
  grove_backup_index_set "$tmp/index.own" || return 2
  cp -- "$tmp/index.own" "$tmp/index"
  while IFS= read -r grove; do
    [[ "$grove" == "$GROVE_BACKUP_GROVE" ]] && continue
    grove_backup_s3_list "grove=$grove/$GROVE_BACKUP_BOUND_INSIDE/" "$tmp/index.old" || { GROVE_BACKUP_CAUSE="the bucket could not be listed" GROVE_BACKUP_FIX="$GROVE_BACKUP_AWS_ERR"; return 2; }
    cat "$tmp/index.old" >>"$tmp/index"
  done < <(grove_backup_groves_in_reach)
  FREEZE_INDEX="$tmp/index"
}

# .what = is this grove's address in the bucket its own to write? rc 0 = yes · else the cause says which line adopts it
freeze_prefix_ask() { grove_backup_prefix_ask "$(grove_backup_state_dir)" "$GROVE_BACKUP_RUN_TMP/index.own"; }

# .what = the cause the bucket gave, as a step's own · and the same, where it ends the verb
freeze_cause_stop() {
  grove_backup_cause_is_transient && { freeze_stop 1 "$GROVE_BACKUP_CAUSE" "$GROVE_BACKUP_FIX" "once it answers, run this again"; return; }
  freeze_stop 2 "$GROVE_BACKUP_CAUSE" "$GROVE_BACKUP_FIX"
}
# .what = end the verb for a cause met ahead of every act: no crew was touched, and it says so
freeze_refuse_none() { freeze_refuse "$1" "naught was changed: each crew is where it was, whole"; } # <rc>
freeze_cause_refuse() { freeze_cause_stop; freeze_refuse_none $?; }

# .what = the crew that was found, made the verb's own: its name, its path, and, where it acts, its lock
freeze_crew_take() { # <verb>
  CREW_NAME="$ARG_NAME"
  # each rule reads a crew by its path, so a path that leads elsewhere is another crew's
  [[ ! -e "$CREW_PATH" || "$(realpath -- "$CREW_PATH")" == "$CREW_PATH" ]] || constraint "$CREW_PATH leads elsewhere: $(realpath -- "$CREW_PATH")" "name it as it is named there"
  [[ "$ARG_MODE" == apply ]] || return 0
  crew_lock_or_refuse "$CREW_UNIT" "$1"
  # the act it waited for may have moved this very crew, so where it is, and what the bucket has, is read again
  [[ "$CREW_LOCK_WAITED" -eq 1 ]] || return 0
  [[ -z "$FREEZE_INDEX" ]] && crew_look "$ARG_NAME" "" && return 0
  freeze_bucket_open || freeze_cause_refuse
  crew_find "$ARG_NAME" "$FREEZE_INDEX"
}

######################################################################
# the words
######################################################################

# .what = the words more than one line is made of, in jq: a count and its noun, a time, a size, and lists as a tree
FREEZE_WORDS_DEF='
  def of($one; $many): "\(.) \(if . == 1 then $one else $many end)";
  def idle_said: if . == null then "unknown" elif . < 7200 then "\(. / 60 | floor)m" elif . < 172800 then "\(. / 3600 | floor)h" else "\(. / 86400 | floor)d" end;
  def ago_said: if . >= 172800 then "\(. / 86400 | floor) days ago" elif . >= 7200 then "\(. / 3600 | floor) hours ago" elif . >= 120 then "\(. / 60 | floor) minutes ago" else "just now" end;
  def bytes_said:
    def tenth: (. * 10 | round) as $n | "\($n / 10 | floor).\($n % 10)";
    if . < 1024 then "\(.) B" elif . < 1048576 then "\(. / 1024 | floor) KB" elif . < 1073741824 then "\(. / 1048576 | tenth) MB" else "\(. / 1073741824 | tenth) GB" end;
  def class_said: { work: "at work", young: "not idle yet", down: "there already", unread: "unread", own: "your own", orphan: "with no git of its own", skipped: "skipped" }[.] // .;
  def put_down_said($now): if . == null then "" else "put down \($now - (.at | fromdateiso8601) | ago_said) by `\(.by)`" end;
  # why a crew is unread, where one of its clones is why
  def unread_said:
    if .why != null then .why
    elif (.unread | length) > 0 then "a clone with no session record, pid \(.unread[0].pid)"
    else (first(.clones[] | select(.entrypoint == "cli" and (.status | IN("idle", "waiting", "busy", "shell") | not))) | "a clone that says \"\(.status // "naught")\", pid \(.pid)") // null end;
  def columns:
    . as $l | ([$l[] | length] | max // 0) as $n
    | [range(0; $n) as $i | [$l[] | .[$i] // "" | length] | max] as $w
    | [$l[] | . as $one | [range(0; $n) as $i | select($w[$i] > 0) | ($one[$i] // "") | . + (" " * ($w[$i] - length))] | join("   ") | sub(" +$"; "")];
  # a line that starts with a tab is one of the line above it
  def branches($lead):
    . as $l | range(0; $l | length) as $i | ($l[$i] | startswith("\t")) as $in | [$l[$i + 1:][] | startswith("\t")] as $next
    | (if $in then ($next[0] // false | not) else ($next | all) end) as $last
    | "\($lead)\(if $in then (if ($next | all) then "   " else "│  " end) else "" end)\(if $last then "└─ " else "├─ " end)\($l[$i] | ltrimstr("\t"))";
  def twigs($lead):
    . as $l | range(0; $l | length) as $i | ($i == ($l | length) - 1) as $last
    | "\($lead)\(if $last then "└─ " else "├─ " end)\($l[$i].head)", ($l[$i].under | branches("\($lead)\(if $last then "   " else "│  " end)"));'

# .what = the lines on stdin, less each empty one, as a json list
freeze_as_list() { jq -cnR '[inputs | select(. != "")]'; }

# .what = the disk the home sits on, in use, in kb
freeze_disk_used() { df -Pk -- "$(grove_backup_seat_home)" 2>/dev/null | awk 'NR == 2 { print $3 }'; }
# .what = the same disk, free, in kb
freeze_disk_free() { df -Pk -- "$(grove_backup_seat_home)" 2>/dev/null | awk 'NR == 2 { print $4 }'; }

# .what = what a crew takes with it, in the words a human counts it by
freeze_carried_said() { # <record file>
  jq -r '
    def of($n; $one; $many): "\($n) \(if $n == 1 then $one else $many end)";
    [ (if .branch == null then "no branch, at \(.head_sha[0:12])" else "branch \(.branch | ltrimstr("refs/heads/"))" end)
      + (if .counts.unpushed > 0 then " with its \(of(.counts.unpushed; "unpushed commit"; "unpushed commits"))" else "" end),
      (if .counts.uncommitted > 0 then of(.counts.uncommitted; "uncommitted file"; "uncommitted files") else empty end),
      (if .counts.conversations > 0 then of(.counts.conversations; "conversation"; "conversations") else empty end),
      (if .counts.temp > 0 then ".temp" else empty end) ] | join(", ")' "$1"
}

# .what = how long ago a time was, in the words a human says it: 41 days ago
freeze_ago_said() { # <an iso time>
  local secs
  secs=$(( $(grove_backup_now) - $(date -u -d "$1" +%s 2>/dev/null || grove_backup_now) ))
  jq -rn --argjson secs "$secs" "$FREEZE_WORDS_DEF"' $secs | ago_said'
}

# .what = lines on stdin, on one line
freeze_joined() { sed '/^$/d' | paste -sd'|' | sed 's/|/ · /g'; }
