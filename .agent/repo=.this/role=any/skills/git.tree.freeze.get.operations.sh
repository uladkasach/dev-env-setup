#!/usr/bin/env bash
######################################################################
# .what = `git.tree.freeze get`: where each crew of a grove is, or one by name, and what an eject would give back
#
# .why it changes naught, and takes no lock: a read that waits on a pass answers no one
# .why a bucket that does not answer hides the crews at deep and no other: the rest is told, and the exit says so
#
# .why SOURCED, never run: it declares, and acts on naught until the verb asks
######################################################################

# how long a crew has sat still for `get` to count it as idle, and to offer the sweep that takes it
FREEZE_GET_IDLE="${FREEZE_AGE_COLD_DAYS}d"
# how many crews of a tier are named, unless --all asks for each
FREEZE_GET_LINES=3

# .what = open the run of a read, and ask the bucket. FREEZE_DEEP_WHY = why it does not answer, or empty
# rc 0 · 1 = it is out of reach · 2 = it refused
freeze_get_begin() {
  local cause fix rc=0
  grove_backup_run_begin || malfunction "no scratch dir could be made under $(grove_backup_state_dir)" "read its disk and its permissions, then run this again"
  trap grove_backup_run_end EXIT
  freeze_tick_begin
  FREEZE_INDEX="" FREEZE_DEEP_WHY=""
  freeze_at "asks the backup what it has"
  if ! freeze_bucket_open; then
    rc=2
    grove_backup_cause_is_transient && rc=1
    cause="$GROVE_BACKUP_CAUSE" fix="$GROVE_BACKUP_FIX"
    freeze_grove_name_set
    GROVE_BACKUP_CAUSE="$cause" GROVE_BACKUP_FIX="$fix" FREEZE_DEEP_WHY="$cause"
  fi
  echo "   ├─ $(verb_on_line)"
  return "$rc"
}

######################################################################
# the whole grove
######################################################################

# .what = `get` with no name: each crew by its tier, and what a freeze would free
freeze_get_all() {
  local tmp rc wait
  echo "🧊 git.tree.freeze get$([[ "$ARG_ALL" -eq 1 ]] && echo ' --all')"
  VERB_HEADER_OPEN=1
  freeze_get_begin
  rc=$?
  tmp="$GROVE_BACKUP_RUN_TMP" wait="$(freeze_idle_secs "$FREEZE_GET_IDLE")"
  freeze_at "reads each crew of this grove"
  grove_crews_facts_set "$FREEZE_INDEX" || freeze_refuse_none $?
  freeze_at "weighs each crew"
  grove_crews_iron_set
  freeze_class_of_facts age "$wait" '[]' <"$tmp/crews.jsonl" | grove_crews_weighed | freeze_get_grouped >"$tmp/classed.jsonl"
  # what git, or a record in the bucket, says of a crew is asked of those that are named alone
  freeze_at "reads what each has"
  # who reads this looks for room: those at rest first, and of them the one that gives the most back
  jq -sc --argjson all "$ARG_ALL" --argjson lines "$FREEZE_GET_LINES" --argjson wait "$wait" "$FREEZE_SIGN_DEF"'
    group_by(.group)[] | sort_by(((.still // 0) < $wait or any(.clones[]?; at_work)),-(.deep // .own // 0), .name) | (if $all == 1 then . else .[0:$lines] end)[]' "$tmp/classed.jsonl" >"$tmp/named.jsonl"
  grove_crews_each freeze_get_dress "$tmp/named.jsonl" "$tmp/dressed.jsonl" || freeze_refuse_none $?
  freeze_tick_end
  echo "   ├─ at each tier: those idle $FREEZE_GET_IDLE or more first, the largest ahead"
  { freeze_get_groups_say; freeze_get_iron_say; } | verb_sink
  return "$rc"
}

# .what = the group each crew is told in, how long it has sat still, and, where it is deep, its size in the bucket
freeze_get_grouped() {
  local sizes="$GROVE_BACKUP_RUN_TMP/deep.sizes"
  : >"$sizes"
  [[ -z "$GROVE_CREWS_INDEX" ]] || awk -F'\t' '{ k = $1; sub(/\/[^\/]*$/, "", k); s[k] += $4 } END { for (k in s) printf "%s\t%.0f\n", k, s[k] }' "$GROVE_CREWS_INDEX" >"$sizes"
  jq -cn --rawfile sizes "$sizes" --arg bound "$GROVE_BACKUP_BOUND_INSIDE" '
    ([$sizes | split("\n")[] | select(. != "") | split("\t") | { key: .[0], value: (.[1] | tonumber) }] | from_entries) as $s
    | inputs | select(.tier != "none")
    | .group = (if .kind == "orphan" then "orphan" elif (.tier | endswith(" unfinished")) then "unfinished" else .tier end)
    | .still = (.idle // (if .bucket == null then null else .now - (.bucket.at | sub("(\\.[0-9]+)?\\+00:00$"; "Z") | try fromdateiso8601 catch 0) end))
    | .deep = (if .tier == "deep" then $s["grove=\(.bucket.grove)/\($bound)/\(.unit)/freeze=\(.bucket.freeze)"] else null end)'
}

# .what = what a crew's own record says: from the bucket, its dir, or its packed copy, by where it is
freeze_get_told() { # <out>     rc 1 = the bucket's record could not be read, FREEZE_WHY says why
  [[ "$(freeze_fact .tier)" == deep ]] && { freeze_deep_record_get "$1"; return; }
  if [[ -d "$CREW_PATH" && "$(freeze_fact .git_dir)" != null ]]; then
    crew_counts_get "$CREW_PATH" | jq -c --slurpfile facts "$GROVE_BACKUP_RUN_TMP/facts.json" '{ counts: ., put_down: $facts[0].put_down }' >"$1"
    return 0
  fi
  freeze_fact '.packed // null' | jq -c . >"$1"
  return 0
}

# .what = one crew that is named: what it has that no one else has seen, and who put it down
freeze_get_dress() {
  local tmp="$GROVE_BACKUP_RUN_TMP" why=""
  freeze_get_told "$tmp/told" || { why="$FREEZE_WHY"; printf 'null' >"$tmp/told"; }
  jq -c --slurpfile told "$tmp/told" --arg why "$why" '.told = $told[0] | .told_why = (if $why == "" then null else $why end)' "$tmp/facts.json"
}

# .what = the crews of a grove, a branch of lines per tier
freeze_get_groups_say() {
  local tmp="$GROVE_BACKUP_RUN_TMP"
  jq -rn --slurpfile classed "$tmp/classed.jsonl" --slurpfile named "$tmp/dressed.jsonl" --arg idle "$FREEZE_GET_IDLE" --arg deep_why "$FREEZE_DEEP_WHY" --arg at "$GIT_TREE_AT" "$FREEZE_WORDS_DEF$FREEZE_SIGN_DEF"'
    def rest_said: if any(.clones[]; at_work) then "at work" else "idle" end;
    def counts: if . == null then "" else "\(.uncommitted) uncommitted, \(.unpushed) unpushed" end;
    def beside: if .beside == "none" then "" else "another crew of this name is at \(.beside)" end;
    def words:
      if .told_why != null then [.name, "🌙 \(.told_why)"]
      elif .group == "orphan" then [.name, "files \(.own | bytes_said)"]
      elif .group == "unfinished" then [.name, .tier, "files \(.own | bytes_said)"]
      elif .group == "unread" then [.name, .why]
      else [.name, (if .group == "deep" then "" else "\(rest_said) \(.idle | idle_said)" end), (.now as $now | .told.put_down | put_down_said($now)), (.told.counts | counts),
            ([.processes[].rss] | add // 0 | if . > 0 then "ram \(. * 1024 | bytes_said)" else "" end), "files \((.deep // .own) | bytes_said)", beside] end;
    ["live", "warm", "cool", "cold", "deep", "unfinished", "orphan", "unread"][] as $g
    | [$classed[] | select(.group == $g)] as $all | [$named[] | select(.group == $g)] as $said
    | if $g == "deep" and $deep_why != "" then "   ├─ deep   not read: \($deep_why)"
      elif ($all | length) == 0 and (["unfinished", "orphan", "unread"] | index($g)) != null then empty
      else
        ([$all[] | select(.class == "go" and (any(.clones[]; at_work) | not))] | length) as $still
        | ([$all[] | select(.put_down != null)] | length) as $down
        | "   ├─ " + ({ unfinished: "cut midway", orphan: "no git of its own", unread: "not read" }[$g] // "\($g)  ") + " \($all | length)"
          + (if $g == "live" and $still > 0 then " · \($still) idle \($idle) or more" else "" end)
          + (if ($g == "warm" or $g == "cool") and $down > 0 then " · \($down) put down" else "" end)
          + (if $g == "cold" and ($all | length) > 0 then " · \([$all[].own] | add | bytes_said) packed, on this grove" else "" end)
          + (if $g == "deep" and ($all | length) > 0 then " · \([$all[].deep // 0] | add | bytes_said) in the camp backup, none of it on this grove" else "" end)
          + (if $g == "orphan" then ". each pass backs them up" else "" end),
          ([$all[] | select($g != "unread" and .class == "unread") | "unread: \(.name), \(unread_said // "naught says when it last worked"). a sweep leaves it alone"] as $unread
           | ([$said[] | words] | columns) + (if ($all | length) > ($said | length) then ["… \(($all | length) - ($said | length)) more, --all prints each"] else [] end) + $unread
             + (if ($all | length) > 0 and ($g == "deep" or $g == "cold") then ["to call one back: \($at) rhx git.tree.rethaw --name <tree> --mode apply"] else [] end)
             + (if $g == "unfinished" and ($all | length) > 0 then ["what each one needs: \($at) rhx git.tree.freeze get --name <tree>"] else [] end)
           | branches("   │  ")) end'
}

# .what = the grove's disk and ram, used of all, and what an eject of its idle crews would free
freeze_get_iron_say() {
  local tmp="$GROVE_BACKUP_RUN_TMP" ram kb_used kb_all disk
  ram="$(grove_ram_used)"
  read -r kb_all kb_used < <(df -Pk -- "$(grove_backup_seat_home)" 2>/dev/null | awk 'NR == 2 { print $2, $3 }')
  echo "   ├─ iron: disk $(grove_backup_bytes_human $(( ${kb_used:-0} * 1024 ))) of $(grove_backup_bytes_human $(( ${kb_all:-0} * 1024 ))) used · ram $(grove_backup_bytes_human "${ram%%$'\t'*}") of $(grove_backup_bytes_human "${ram##*$'\t'}") used"
  # one in a turn of days is asked about by a sweep, and refuses it: naught of it comes back
  jq -c "$FREEZE_SIGN_DEF"'select(.class == "go" and .target != "warm" and (any(.clones[]; at_work) | not))' "$tmp/classed.jsonl" >"$tmp/still.jsonl"
  [[ -s "$tmp/still.jsonl" ]] || { echo "   └─ no crew here has sat still for $FREEZE_GET_IDLE, and is above the tier it is due"; return 0; }
  disk="$(jq -r '"\(.path)\t\(if .target == "deep" then "yes" else "no" end)"' "$tmp/still.jsonl" | grove_crews_iron_of)"
  echo "   ├─ due by now: $(jq -s '[.[] | select(.target == "cold")] | length' "$tmp/still.jsonl") to cold, idle ${FREEZE_AGE_COLD_DAYS}d or more · $(jq -s '[.[] | select(.target == "deep")] | length' "$tmp/still.jsonl") to deep, idle ${FREEZE_AGE_DEEP_DAYS}d or more. that frees at least $(grove_backup_bytes_human "$disk") of disk, $(grove_backup_bytes_human "$(jq -s '[.[].processes[].rss] | add // 0 | . * 1024' "$tmp/still.jsonl")") of ram"
  echo "   └─ next: $GIT_TREE_AT rhx git.tree.freeze set"
}

######################################################################
# one crew, by name
######################################################################

# .what = `get --name`: one crew, its tier, what it has, and the way back
freeze_get_name() {
  local tmp rc tier
  CREW_NAME="$ARG_NAME"
  echo "🧊 git.tree.freeze get --name $ARG_NAME" | verb_sink
  VERB_HEADER_OPEN=1
  freeze_get_begin
  rc=$?
  tmp="$GROVE_BACKUP_RUN_TMP"
  if ! crew_look "$ARG_NAME" "$FREEZE_INDEX"; then
    [[ -z "$FREEZE_DEEP_WHY" || "${#CREW_HITS[@]}" -gt 0 ]] || freeze_cause_refuse
    crew_find "$ARG_NAME" "$FREEZE_INDEX"
  fi
  [[ -z "$FREEZE_DEEP_WHY" ]] || echo "   ├─ 🌙 no crew of this name was looked for at deep: $FREEZE_DEEP_WHY"
  freeze_at "reads it"
  freeze_facts_set || freeze_refuse $?
  tier="$(freeze_fact .tier)"
  # what it is now, or as it was put down: one record of the same shape either way
  printf 'null' >"$tmp/told"
  case "$tier" in
    deep) freeze_deep_record_get "$tmp/crew.json" || freeze_refuse $?; cp -- "$tmp/crew.json" "$tmp/told" ;;
    cold|"rethaw unfinished"|"freeze unfinished") freeze_fact '.packed // null' >"$tmp/told" ;;
    *) [[ "$(freeze_fact .git_dir)" == null ]] || freeze_get_told_here >"$tmp/told" ;;
  esac
  freeze_tick_end
  freeze_get_name_say "$tier" | verb_sink
  return "$rc"
}

# .what = a crew whose dir is here, told as a record would tell it
freeze_get_told_here() {
  jq -c --argjson counts "$(crew_counts_get "$CREW_PATH")" --argjson seats "$(crew_seats_of <"$GROVE_BACKUP_RUN_TMP/facts.json")" \
    '{ put_down, branch, head_sha, counts: $counts, seats: $seats, let_go: (.record.let_go // []) }' "$GROVE_BACKUP_RUN_TMP/facts.json"
}

# .what = the lines of one crew
freeze_get_name_say() { # <tier>
  local tier="$1" tmp="$GROVE_BACKUP_RUN_TMP" way seat
  local -a lines=()
  jq -r --slurpfile told "$tmp/told" --arg at "$GIT_TREE_AT" "$FREEZE_WORDS_DEF$FREEZE_SIGN_DEF"'
    . as $f | $told[0] as $t | ([$t.files[]?.bytes // 0] | add // 0) as $packed
    | "   ├─ tier: \(.tier)" + (if .tier == "deep" then ", in the camp backup · \($packed | bytes_said)" elif .tier == "cold" then ", packed on this grove · \($packed | bytes_said)" else "" end),
      (if .kind == "orphan" then "   ├─ it has no git of its own. each pass backs its files up, as they are"
       elif $t.put_down != null then "   ├─ \($t.put_down | put_down_said($f.now))"
       elif .tier == "warm" or .tier == "cool" then "   ├─ no freeze put it down, and no clone of it runs" else empty end),
      # one that a sweep by age cut names no tier: to cold, and the next sweep takes it on
      (if .tier == "freeze unfinished" then "   ├─ a freeze of it was cut. to finish it: \($at) rhx git.tree.freeze set --name \(.name) --into \(($t.put_down.by // "" | capture("--into (?<to>cold|deep)") | .to) // "cold") --mode apply" else empty end),
      (sign | if . == null or ($t.put_down != null) then empty else "   ├─ \(if any($f.clones[]; at_work) then "at work" else "idle" end): \([$f.now - ., 0] | max | floor | idle_said)" end),
      (if .class_unread != null then "   ├─ unread: \(.class_unread)" else empty end),
      (if ($t.seats // [] | length) > 0 then "   ├─ aboard: \([$t.seats[] | "\(.role)\(if .ran then "" else ", a shell" end)"] | join(" · "))" else empty end)' <(jq -c "$FREEZE_WORDS_DEF"'.class_unread = unread_said' "$tmp/facts.json")
  [[ "$(<"$tmp/told")" == null ]] || echo "   ├─ it has: $(freeze_carried_said "$tmp/told")"
  way="$(jq -r '(.let_go // [])[]' "$tmp/told" 2>/dev/null | freeze_joined)"
  [[ -z "$way" ]] || echo "   ├─ let go: $way"
  if [[ "$(freeze_fact '.history != null')" == true ]]; then
    while IFS= read -r seat; do lines+=("$(crew_seat_line "$CREW_PATH" "$seat")"); done < <(freeze_fact '.history.others[] | . + { role: "mechanic" } | tojson')
    [[ "${#lines[@]}" -eq 0 ]] || { echo "   ├─ no record says who was open here. past its newest conversation, each one opens by its own line"; printf '%s\n' "${lines[@]}" | jq -rR "$FREEZE_WORDS_DEF"'[., inputs] | branches("   │  ")'; }
  fi
  [[ "$(freeze_fact .beside)" == none ]] || echo "   ├─ 🌙 another crew of this name is at $(freeze_fact .beside), on $(freeze_fact '.beside_branch // "no branch" | ltrimstr("refs/heads/")')"
  if [[ "$tier" == deep ]]; then
    freeze_left_ask && echo "   ├─ left on this grove: $(freeze_left_said)"
    [[ "${#FREEZE_FIX[@]}" -eq 0 ]] || { echo "   ├─ 💥 left on this grove"; printf '%s\n' "${FREEZE_FIX[@]}" | jq -rR "$FREEZE_WORDS_DEF"'[., inputs] | branches("   │  ")'; }
  fi
  way="$GIT_TREE_AT rhx git.tree.rethaw --name $CREW_NAME --mode apply"
  [[ "$(freeze_fact .in_way)" == true ]] && way="look at what sits at its path, then: mv $CREW_PATH $CREW_PATH.aside && $way"
  # a freeze refuses a clone that is at work, or that cannot be read, so that comes first
  [[ "$tier" == live ]] && way="$(jq -r "$FREEZE_WORDS_DEF$FREEZE_SIGN_DEF"'if unread_said != null then "look at that clone, and close it by hand. then: " elif any(.clones[]; at_work) then "once its turn ends: " else "" end' "$tmp/facts.json")$GIT_TREE_AT rhx git.tree.freeze set --name $CREW_NAME --into deep"
  [[ "$tier" == "restore unfinished" ]] && way="$GIT_TREE_AT rhx git.tree.backup.restore --from <its grove> --of $(freeze_fact .org)/$(freeze_fact .repo) --tree $(freeze_fact .tree)"
  [[ "$(freeze_fact .kind)" == orphan ]] && way="open it by hand: rhx duct.open --on duct:///$(freeze_fact .tree)/mechanic"
  echo "   └─ next: $way"
}
