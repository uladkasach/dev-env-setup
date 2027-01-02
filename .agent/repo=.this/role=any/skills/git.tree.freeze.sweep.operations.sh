#!/usr/bin/env bash
######################################################################
# .what = `git.tree.freeze set` with no name: each crew of a grove that sat still for a while goes down. with
#   --idle and --into, to one tier; with neither, by how long it sat still, to cold, and later to deep
#
# .why by age is the default: a crew at rest for days may be asked for again, and comes back from this grove fast;
#   one at rest for weeks gives its disk back whole
# .why each crew goes by the same walk as one named by hand (freeze_ready, freeze_go): a sweep asks no less of it
# .why smallest first: each one makes room for the next, on a grove with little to spare
# .why longest idle first where --until-free says when to stop: then it matters who goes, and they are missed least
# .why it names the room there should be, and not how much to add: the same line again, after a cut or a week later,
#   goes on to that much room, or does naught
# .why a refusal ends one crew, and a fault the next would meet too ends the sweep: so one lapsed credential never
#   puts a whole grove down
#
# .why SOURCED, never run: it declares, and acts on naught until the verb asks
#
# .the files of a run, under its scratch dir: crews.jsonl, each crew's facts · classed.jsonl, the same with its
#   class · queue.jsonl, those that go, in order · ended.jsonl, what came of each
######################################################################

# how many crews a plan with --until-free asks before it looks whether that is enough
FREEZE_SWEEP_PART=40

# .what = a wait as a human types it, in secs: 2d · 12h · 30m; rc 1 = it is none
freeze_idle_secs() {
  [[ "$1" =~ ^([1-9][0-9]{0,4})([dhm])$ ]] || return 1
  case "${BASH_REMATCH[2]}" in d) echo $(( BASH_REMATCH[1] * 86400 )) ;; h) echo $(( BASH_REMATCH[1] * 3600 )) ;; m) echo $(( BASH_REMATCH[1] * 60 )) ;; esac
}

# .what = a size as a human types it, in bytes: 90gb · 500mb; rc 1 = it is none
freeze_size_bytes() {
  [[ "${1,,}" =~ ^([1-9][0-9]{0,5})(gb|mb)$ ]] || return 1
  case "${BASH_REMATCH[2]}" in gb) echo $(( BASH_REMATCH[1] * 1073741824 )) ;; mb) echo $(( BASH_REMATCH[1] * 1048576 )) ;; esac
}

######################################################################
# .what = the sweep: rc 0 · 1 = a crew met a fault · 2 = a crew was refused, and the room asked for is not there
######################################################################
freeze_set_idle() {
  local tmp skip free
  local -a names=()
  # each tier this sweep takes crews to, deepest first, and what a crew short of it is short of
  FREEZE_SWEEP_INTOS="[\"$ARG_INTO\"]" FREEZE_SWEEP_DUE="$ARG_INTO"
  [[ "$ARG_INTO" != age ]] || { ARG_IDLE="${FREEZE_AGE_COLD_DAYS}d"; FREEZE_SWEEP_INTOS='["deep","cold"]' FREEZE_SWEEP_DUE="the tier it is due"; }
  FREEZE_SWEEP_WAIT="$(freeze_idle_secs "$ARG_IDLE")" || constraint "--idle takes a count of days, hours, or minutes, such as 3d, 12h, or 30m, got '$ARG_IDLE'" "see: rhx git.tree.freeze --help"
  FREEZE_SWEEP_BY="set --idle $ARG_IDLE --into $ARG_INTO"
  [[ "$ARG_INTO" != age ]] || FREEZE_SWEEP_BY="set"
  # what the crews that go must give back, in bytes; 0 = each idle one goes
  FREEZE_SWEEP_NEED=0 FREEZE_SWEEP_SPARED=0
  if [[ -n "$ARG_UNTIL_FREE" ]]; then
    FREEZE_SWEEP_NEED="$(freeze_size_bytes "$ARG_UNTIL_FREE")" || constraint "--until-free takes a size, such as 90gb, or 500mb, got '$ARG_UNTIL_FREE'" "see: rhx git.tree.freeze --help"
    [[ "$ARG_INTO" != warm ]] || constraint "--until-free is about disk, and warm frees ram alone" "name a lower tier: --into cool, cold, or deep"
    FREEZE_SWEEP_BY+=" --until-free $ARG_UNTIL_FREE"
  fi
  FREEZE_SWEEP_LINE="$FREEZE_SWEEP_BY"
  [[ "$ARG_INTO" != age ]] || FREEZE_SWEEP_BY+=", by age"
  for skip in "${ARG_SKIP[@]}"; do FREEZE_SWEEP_LINE+=" --skip $skip"; done
  FREEZE_SWEEP_SKIP="$(printf '%s\n' "${ARG_SKIP[@]}" | freeze_as_list)"
  # someone who typed within the wait is still at it
  FREEZE_TYPED_WAIT_SECS="$FREEZE_SWEEP_WAIT"
  FREEZE_INDEX="" FREEZE_MODULES_OUT=0 GROVE_BACKUP_FROZEN_SHARED=0

  echo "🧊 git.tree.freeze $FREEZE_SWEEP_LINE$([[ "$ARG_MODE" == apply ]] && echo ' --mode apply')" | verb_sink
  VERB_HEADER_OPEN=1
  [[ "$ARG_INTO" != age ]] || echo "   ├─ by age: idle ${FREEZE_AGE_COLD_DAYS}d or more goes to cold, ${FREEZE_AGE_DEEP_DAYS}d or more to deep"
  grove_backup_run_begin || malfunction "no scratch dir could be made under $(grove_backup_state_dir)" "read its disk and its permissions, then run this again"
  trap grove_backup_run_end EXIT
  tmp="$GROVE_BACKUP_RUN_TMP"
  if [[ -n "$ARG_UNTIL_FREE" ]]; then
    free="$(freeze_disk_free)"
    [[ -n "$free" ]] || malfunction "df could not read the disk of $(grove_backup_seat_home)" "naught was frozen. see what it says: df -h ~"
    FREEZE_SWEEP_NEED=$(( FREEZE_SWEEP_NEED - free * 1024 ))
    [[ "$FREEZE_SWEEP_NEED" -gt 0 ]] || { echo "   └─ naught to do: $(grove_backup_bytes_human $(( free * 1024 ))) is free already"; return 0; }
    echo "   ├─ free now: $(grove_backup_bytes_human $(( free * 1024 ))), so $(grove_backup_bytes_human "$FREEZE_SWEEP_NEED") to go"
  fi
  freeze_tick_begin
  # asked before any crew is touched: one that does not answer would stop each of them halfway
  freeze_at "asks the backup what it has"
  if [[ "$FREEZE_SWEEP_INTOS" == *deep* ]]; then
    freeze_bucket_open && freeze_prefix_ask || freeze_cause_refuse
  fi
  [[ "$FREEZE_SWEEP_INTOS" == *deep* ]] || freeze_grove_name_set
  echo "   ├─ $(verb_on_line)"

  freeze_at "reads each crew of this grove"
  grove_crews_facts_set "$FREEZE_INDEX" || freeze_refuse_none $?
  mapfile -t names < <(jq -r .tree "$tmp/crews.jsonl")
  for skip in "${ARG_SKIP[@]}"; do
    jq -se --arg s "$skip" 'any(.[]; .name == $s or .tree == $s or "\(.org)/\(.tree)" == $s)' "$tmp/crews.jsonl" >/dev/null && continue
    constraint "no crew here is named '$skip', so that --skip would keep none, and none was frozen" "$(crew_names_close "$skip" "${names[@]}")"
  done
  freeze_at "weighs each crew"
  grove_crews_iron_set
  freeze_class_of_facts "$ARG_INTO" "$FREEZE_SWEEP_WAIT" "$FREEZE_SWEEP_SKIP" <"$tmp/crews.jsonl" | grove_crews_weighed >"$tmp/classed.jsonl"
  # a repo's own clone goes to warm, which frees no disk: it is no part of a sweep for room
  jq -sc --argjson need "$FREEZE_SWEEP_NEED" '[.[] | select(.class == "go" and ($need <= 0 or .target != "warm"))] | sort_by((if $need > 0 then -(.idle // 0) else .own end), .name)[]' "$tmp/classed.jsonl" >"$tmp/queue.jsonl"
  [[ "${#ARG_SKIP[@]}" -eq 0 ]] || echo "   ├─ skipped: $(jq -r 'select(.class == "skipped") | .name' "$tmp/classed.jsonl" | freeze_joined)"

  "freeze_sweep_$ARG_MODE"
}

# .what = the disk that the crews of <ended.jsonl> which went give back at least, in bytes
freeze_sweep_freed() { jq -r 'select(.how == "gone" and .target != "warm") | [.path, (if .target == "deep" then "yes" else "no" end)] | @tsv' "$1" | grove_crews_iron_of; }

# .what = is that the room --until-free asks for? never, where it was not asked
freeze_sweep_enough() { [[ "$FREEZE_SWEEP_NEED" -gt 0 && "$(freeze_sweep_freed "$1")" -ge "$FREEZE_SWEEP_NEED" ]]; }

# .what = cut a plan where an apply would stop: at the first crew that makes it enough. each one more frees no less,
#   so it is found by halves
freeze_sweep_cut() {
  local ended="$GROVE_BACKUP_RUN_TMP/ended.jsonl" part="$GROVE_BACKUP_RUN_TMP/ended.part" low=1 high mid
  freeze_sweep_enough "$ended" || return 0
  high="$(wc -l <"$ended")"
  while [[ "$low" -lt "$high" ]]; do
    mid=$(( (low + high) / 2 ))
    head -n "$mid" "$ended" >"$part"
    if freeze_sweep_enough "$part"; then high="$mid"; continue; fi
    low=$((mid + 1))
  done
  head -n "$high" "$ended" >"$part" && mv -f -- "$part" "$ended"
  FREEZE_SWEEP_SPARED=$(( $(wc -l <"$GROVE_BACKUP_RUN_TMP/queue.jsonl") - high ))
}

######################################################################
# the plan
######################################################################

# .what = what each crew would meet, asked of each as an apply asks it, and naught changed
freeze_sweep_plan() {
  local tmp="$GROVE_BACKUP_RUN_TMP" rc
  if [[ "$ARG_INTO" != warm && "$ARG_INTO" != cool ]]; then
    # one crew per repo asks its origin, and the rest read the answer
    freeze_at "asks each repo's origin"
    jq -sc '[.[] | select(.kind == "worktree" and .tier != "cold")] | unique_by([.org, .repo])[]' "$tmp/queue.jsonl" >"$tmp/origins.jsonl"
    grove_crews_each freeze_sweep_origin "$tmp/origins.jsonl" "$tmp/origins.asked" || freeze_refuse_none $?
  fi
  freeze_at "asks each crew what would refuse it"
  freeze_sweep_asked_set || freeze_refuse_none $?
  freeze_sweep_cut
  freeze_tick_end
  rc="$(freeze_sweep_rc)"
  {
    freeze_sweep_would_say
    freeze_sweep_refused_say "would refuse"
    freeze_sweep_left_alone_say
    freeze_sweep_let_go_say "would let go"
    freeze_sweep_iron_say
    freeze_sweep_room_say
    [[ "$ARG_INTO" != warm && "$ARG_INTO" != cool && "$(jq -s 'any(.[]; .how == "gone")' "$tmp/ended.jsonl")" == true ]] && echo "   ├─ no plan can foresee: too little room for a pack, a put denied, a pack that reads back unlike, a file that moves as it is packed"
    freeze_sweep_next_say "$rc" 0
  } | verb_sink
  return "$rc"
}

# .what = does origin answer for this crew's repo: yes or no
freeze_sweep_origin() { grove_backup_frozen_base_ask "$CREW_PATH" plan && echo yes || echo no; }

# .what = ask each crew of the queue, in order → ended.jsonl; with --until-free, a part at a time, and no further than
#   the part that makes it enough
freeze_sweep_asked_set() {
  local tmp="$GROVE_BACKUP_RUN_TMP" total at=0 step
  total="$(wc -l <"$tmp/queue.jsonl")"
  step="$total"
  [[ "$FREEZE_SWEEP_NEED" -gt 0 ]] && step="$FREEZE_SWEEP_PART"
  : >"$tmp/ended.jsonl"
  while [[ "$at" -lt "$total" ]]; do
    tail -n "+$((at + 1))" "$tmp/queue.jsonl" | head -n "$step" >"$tmp/queue.part"
    grove_crews_each freeze_sweep_ask "$tmp/queue.part" "$tmp/asked.part" || return
    cat "$tmp/asked.part" >>"$tmp/ended.jsonl"
    at=$((at + step))
    freeze_sweep_enough "$tmp/ended.jsonl" && return 0
  done
  return 0
}

# .what = one crew of the plan → its line of what would come of it
freeze_sweep_ask() {
  local into
  FREEZE_TOUCHED=0 FREEZE_REST="" FREEZE_LET_GO=() FREEZE_SWEEP_CLASS=""
  cp -- "$GROVE_BACKUP_RUN_TMP/facts.json" "$GROVE_BACKUP_RUN_TMP/line.json"
  : >"$GROVE_BACKUP_RUN_TMP/record.json"
  rm -f -- "$GROVE_BACKUP_RUN_TMP/beside.json"
  into="$(freeze_fact .target)"
  freeze_beside_set && freeze_ready "$into" "$FREEZE_SWEEP_BY"
  freeze_sweep_note $? 0
}

######################################################################
# the apply
######################################################################

# .what = freeze each crew of the queue, one after the other, then say what came of them
freeze_sweep_apply() {
  local tmp="$GROVE_BACKUP_RUN_TMP" n=0 total line rc disk ram passed=0
  local -a queue=()
  FREEZE_SWEEP_NO_ROOM_FOR=""
  mapfile -t queue <"$tmp/queue.jsonl"
  total="${#queue[@]}"
  disk="$(freeze_disk_used)" ram="$(grove_ram_used)"
  : >"$tmp/ended.jsonl"
  freeze_at "looks for the tombstone of each frozen crew"
  freeze_sweep_tombstones_set
  for line in "${queue[@]}"; do
    n=$((n + 1))
    printf '%s\n' "$line" >"$tmp/line.json"
    cp -- "$tmp/line.json" "$tmp/facts.json"
    grove_crew_take
    freeze_sweep_has_no_room && { passed=$((passed + 1)); continue; }
    freeze_sweep_one "$n of $total"
    [[ "$GROVE_BACKUP_FROZEN_SHARED" -eq 0 ]] || break
    freeze_sweep_enough "$tmp/ended.jsonl" && { FREEZE_SWEEP_SPARED=$((total - n)); total="$n"; break; }
  done
  FREEZE_AT_LEAD=""
  freeze_at "lets go of the packages no tree uses any more"
  freeze_cache_prune || echo "   ├─ 🌙 pnpm's shared cache could not be pruned; naught of a crew is in it"
  freeze_tick_end
  rc="$(freeze_sweep_rc)"
  {
    freeze_sweep_gone_say
    freeze_sweep_refused_say "refused, each untouched"
    freeze_sweep_partway_say
    [[ "$n" -lt "$total" ]] && echo "   ├─ not reached: $(grove_backup_plural $((total - n)) crew), as each one was: the next would meet the same"
    [[ "$passed" -gt 0 ]] && echo "   ├─ not begun: $(grove_backup_plural "$passed" crew), as each one was: none is smaller than one there was no room for"
    freeze_sweep_left_alone_say
    freeze_sweep_let_go_say "let go"
    echo "   ├─ disk: $(grove_backup_bytes_human $(( disk * 1024 ))) used → $(grove_backup_bytes_human $(( $(freeze_disk_used) * 1024 )))"
    echo "   ├─ ram: $(grove_backup_bytes_human "${ram%%$'\t'*}") used → $(grove_backup_bytes_human "$(grove_ram_used | cut -f1)")"
    freeze_sweep_room_say
    freeze_sweep_next_say "$rc" $((total - n + passed))
  } | verb_sink
  return "$rc"
}

# .what = is there no room for the crew at hand? an earlier one met too little for its pack, and this one is no smaller
# .why asked ahead of its clones: one that cannot be packed would be put down in vain
freeze_sweep_has_no_room() {
  [[ -n "$FREEZE_SWEEP_NO_ROOM_FOR" && "$(freeze_fact ".tier != \"cold\" and .target != \"warm\" and .own >= $FREEZE_SWEEP_NO_ROOM_FOR")" == true ]]
}

# .what = after a crew that met too little room: its size, for those that follow, and a fix that fits a sweep
freeze_sweep_no_room_set() {
  FREEZE_SWEEP_NO_ROOM_FOR="$(jq -r .own "$GROVE_BACKUP_RUN_TMP/line.json")"
  jq -se 'any(.[]; .how == "gone" and .target != "warm")' "$GROVE_BACKUP_RUN_TMP/ended.jsonl" >/dev/null || return 0
  FREEZE_FIX=("run this again: those that went made room" "if it says so again: ${FREEZE_FIX[0]}" "${FREEZE_FIX[@]:1}")
}

# .what = a tombstone for each crew that is frozen here already and has none, and how many that was
# .why each sweep looks: a hand may delete one, and a rethaw cut in the midst leaves none
freeze_sweep_tombstones_set() {
  local tmp="$GROVE_BACKUP_RUN_TMP" line n=0
  while IFS= read -r line; do
    printf '%s\n' "$line" >"$tmp/facts.json"
    grove_crew_take
    [[ -e "$CREW_PATH" || -L "$CREW_PATH" ]] && continue
    # one under another act is about to move, and that act sees to it
    grove_backup_crew_lock_set "$CREW_UNIT" git.tree.freeze 0 || continue
    freeze_tombstone_of_facts && n=$((n + 1))
    grove_backup_crew_lock_del "$GROVE_BACKUP_CREW_LOCK_FD"
  done < <(jq -c 'select(.tier == "cold" or .tier == "deep")' "$tmp/crews.jsonl")
  [[ "$n" -eq 0 ]] || echo "   ├─ tombstones: $n put, each where a crew frozen before had its dir"
}

# .what = one crew of the sweep, under its lock, and its line as it ends
freeze_sweep_one() { # <n of total>
  local at="$1" tmp="$GROVE_BACKUP_RUN_TMP" fd began rc
  began="$(grove_backup_now)"
  GROVE_BACKUP_FROZEN_NO_ROOM=0 FREEZE_TOUCHED=0 FREEZE_REST="" FREEZE_LET_GO=() FREEZE_SWEEP_CLASS=""
  FREEZE_SAY_LEAD="$CREW_NAME · " FREEZE_AT_LEAD="$at · $CREW_NAME · "
  : >"$tmp/record.json"
  rm -f -- "$tmp/beside.json"
  freeze_at "asks for its lock"
  crew_lock_await "$CREW_UNIT" git.tree.freeze "   ├─ $FREEZE_SAY_LEAD"
  case $? in
    0) fd="$GROVE_BACKUP_CREW_LOCK_FD"
       freeze_sweep_walk
       rc=$?
       grove_backup_crew_lock_del "$fd" ;;
    1) freeze_stop 2 "another act is on this crew: $GROVE_BACKUP_CREW_LOCK_WHO" "once it ends, run this again"; rc=2 ;;
    *) freeze_stop 1 "$GROVE_BACKUP_CREW_LOCK_WHY"; rc=1 ;;
  esac
  [[ "$GROVE_BACKUP_FROZEN_NO_ROOM" -eq 0 ]] || freeze_sweep_no_room_set
  freeze_sweep_note "$rc" "$(( $(grove_backup_now) - began ))" >"$tmp/note.json"
  cat "$tmp/note.json" >>"$tmp/ended.jsonl"
  jq -r --arg at "$at" "$FREEZE_WORDS_DEF"'
    def glyph: if .rc == 1 then "💥" else "✋" end;
    "   ├─ \($at) · \(.name) · "
    + (if .how == "gone" then "\(.target)\(if .target == "cold" or .target == "deep" then " · \(.laid | bytes_said)" else "" end) in \(.secs)s"
       elif .rc == 0 then "\(.how | class_said) by now: left alone"
       elif .how == "partway" then "stopped partway: \(glyph) \(.why)"
       else "\(glyph) \(.why)" end)' "$tmp/note.json" | verb_sink
}

# .what = the walk of one crew: its facts afresh, for it may have woken since the sweep read it
freeze_sweep_walk() {
  local class into
  freeze_at "reads it"
  freeze_facts_set || return
  class="$(freeze_class_of_facts "$ARG_INTO" "$FREEZE_SWEEP_WAIT" "$FREEZE_SWEEP_SKIP" <"$GROVE_BACKUP_RUN_TMP/facts.json" | jq -r '[.class, .target] | @tsv')"
  into="${class##*$'\t'}" class="${class%%$'\t'*}"
  [[ "$class" == go ]] || { FREEZE_SWEEP_CLASS="$class"; return 0; }
  freeze_ready "$into" "$FREEZE_SWEEP_BY" && freeze_go "$into" "$FREEZE_SWEEP_BY" || return
  [[ "$into" == deep ]] || return 0
  # the list of the bucket is from ahead of the put, so the facts alone would name the tier before
  jq -c '.tier = "deep"' "$GROVE_BACKUP_RUN_TMP/facts.json" >"$GROVE_BACKUP_RUN_TMP/facts.new" && mv -f -- "$GROVE_BACKUP_RUN_TMP/facts.new" "$GROVE_BACKUP_RUN_TMP/facts.json"
  freeze_left_stop
}

######################################################################
# what came of each
######################################################################

# .what = what came of one crew, or would, as a json line
# .why its facts may be empty, where a read of them failed: then what the sweep read first says who it is, so no crew
#   drops out of the report
freeze_sweep_note() { # <rc> <secs it took>
  local tmp="$GROVE_BACKUP_RUN_TMP" how=gone
  [[ "$1" -ne 0 ]] && how=refused
  [[ "$1" -ne 0 && "$FREEZE_TOUCHED" -eq 1 ]] && how=partway
  jq -cn --arg how "${FREEZE_SWEEP_CLASS:-$how}" --argjson rc "$1" --argjson secs "$2" --arg why "$FREEZE_WHY" --slurpfile line "$tmp/line.json" --slurpfile facts "$tmp/facts.json" --slurpfile record "$tmp/record.json" \
    --argjson let_go "$(printf '%s\n' "${FREEZE_LET_GO[@]}" | freeze_as_list)" --argjson fix "$(printf '%s\n' "${FREEZE_FIX[@]}" "${FREEZE_REST:-}" | freeze_as_list)" '
    ($facts[0] // ($line[0] | .tier = "a tier that could not be read")) | { name: $line[0].name, path, kind, tier, target: $line[0].target, idle: $line[0].idle, own: $line[0].own, ram: ([$line[0].processes[].rss] | add // 0),
      how: $how, rc: $rc, secs: $secs, why: (if $rc == 0 then null else $why end), fix: (if $rc == 0 then [] else $fix end),
      let_go: $let_go, counts: ($record[0].counts // null), laid: ($record[0].bytes.laid // $line[0].own) }'
}

# .what = the exit of a sweep: 1 where any crew met a fault, else 2 where any was refused
# .why a refusal is no short measure where the room asked for is there: the next crew went in its place
freeze_sweep_rc() {
  local ended="$GROVE_BACKUP_RUN_TMP/ended.jsonl" rc
  rc="$(jq -s 'if any(.[]; .rc == 1) then 1 elif any(.[]; .rc != 0) then 2 else 0 end' "$ended")"
  [[ "$rc" -eq 2 ]] && freeze_sweep_enough "$ended" && rc=0
  echo "$rc"
}

######################################################################
# the words
######################################################################

# .what = the crews a plan would freeze, by tier, with what each has
freeze_sweep_would_say() {
  jq -rs --argjson intos "$FREEZE_SWEEP_INTOS" --argjson all "$ARG_ALL" --argjson need "$FREEZE_SWEEP_NEED" "$FREEZE_WORDS_DEF"'
    def counts: if . == null then "" else "\(.uncommitted) uncommitted, \(.unpushed) unpushed" end;
    $intos[] as $into
    | [.[] | select(.how == "gone" and .target == $into)] as $go
    | select(($go | length) > 0)
    | (if $all == 1 then $go else $go[0:3] end) as $said
    | "   ├─ would \(if $into == "deep" then "eject" else "go to \($into)" end): \($go | length | of("crew"; "crews")), \(if $need > 0 then "longest idle" else "smallest" end) first",
      ([$said[] | [.name, "\(.tier) → \(.target)", "idle \(.idle | idle_said)", (.counts | counts), "files \(.own | bytes_said)"]] | columns
        + (if ($go | length) > ($said | length) then ["… \(($go | length) - ($said | length)) more, --all prints each"] else [] end) | branches("   │  "))' "$GROVE_BACKUP_RUN_TMP/ended.jsonl"
  freeze_sweep_clones_say "would go to warm"
}

# .what = the crews an apply froze, counted by tier
freeze_sweep_gone_say() {
  jq -rs --argjson intos "$FREEZE_SWEEP_INTOS" "$FREEZE_WORDS_DEF"'
    $intos[] as $into
    | [.[] | select(.how == "gone" and .target == $into)] | select(length > 0)
    | "   ├─ \(if $into == "deep" then "ejected" else "at \($into)" end): \(length | of("crew"; "crews"))\(if $into == "deep" or $into == "cold" then ", \([.[].laid] | add | bytes_said) of files" else "" end)"' "$GROVE_BACKUP_RUN_TMP/ended.jsonl"
  freeze_sweep_clones_say "at warm"
}

# .what = the repos' own clones, which go no lower than warm
freeze_sweep_clones_say() { # <what came of them>
  jq -rs --argjson intos "$FREEZE_SWEEP_INTOS" --arg said "$1" "$FREEZE_WORDS_DEF"'
    [.[] | select(.how == "gone" and (.target | IN($intos[]) | not))] | select(length > 0) | "   ├─ \(length | of("clone"; "clones")) \($said): a repo'"'"'s clone stays on its grove"' "$GROVE_BACKUP_RUN_TMP/ended.jsonl"
}

# .what = each crew refused, or stopped short, in full: its cause, then each line of its way out
freeze_sweep_refused_say() { # <what came of them>
  jq -rs --arg said "$1" "$FREEZE_WORDS_DEF"'
    [.[] | select(.how == "refused")] | select(length > 0)
    | "   ├─ \($said): \(length)", ([.[] | { head: "\(.name)  \(if .rc == 1 then "💥" else "✋" end) \(.why)", under: (.fix + ["or leave it out: --skip \(.name)"]) }] | twigs("   │  "))' "$GROVE_BACKUP_RUN_TMP/ended.jsonl"
}

# .what = each crew that stopped partway: where it sits now, its cause, and its way on
freeze_sweep_partway_say() {
  jq -rs "$FREEZE_WORDS_DEF"'
    [.[] | select(.how == "partway")] | select(length > 0)
    | "   ├─ stopped partway: \(length)", ([.[] | { head: "\(.name)  at \(.tier)  \(if .rc == 1 then "💥" else "✋" end) \(.why)", under: .fix }] | twigs("   │  "))' "$GROVE_BACKUP_RUN_TMP/ended.jsonl"
}

# .what = the crews a sweep does not try, counted; one that cannot be read, and the caller's own, by name too
freeze_sweep_left_alone_say() {
  jq -rn --slurpfile classed "$GROVE_BACKUP_RUN_TMP/classed.jsonl" --slurpfile ended "$GROVE_BACKUP_RUN_TMP/ended.jsonl" "$FREEZE_WORDS_DEF"'
    ([$classed[] | select(.class != "go")] + [$ended[] | select(.rc == 0 and .how != "gone") | { name, class: .how }]) as $left
    | [("work", "young", "down", "unread", "own") as $c | [$left[] | select(.class == $c)] | select(length > 0)
       | "\(length) \($c | class_said)" + (if $c == "unread" or $c == "own" then ", \([.[].name] | join(", "))" else "" end)] as $said
    | (if ($said | length) > 0 then "   ├─ left alone: \($said | join(" · "))" else empty end),
      ([$left[] | select(.class == "orphan")] | select(length > 0) | "   ├─ passed by: \(length | of("dir"; "dirs")) with no git of its own. each pass backs them up")'
}

# .what = what goes with the crews and is fetched or made again, summed by name
freeze_sweep_let_go_say() { # <what came of them>
  jq -rs --arg said "$1" "$FREEZE_WORDS_DEF"'
    [.[] | select(.how != "refused" and (.let_go | length) > 0)] | select(length > 0) | length as $crews
    | [.[].let_go[] | (capture("^(?<name>.+), (?<n>[0-9]+) files?, [^,]+$") | .n |= tonumber) // { name: (if startswith("git config ") then "git config key" else split("/") | last end), n: 1 }]
    | group_by(.name) | [.[] | { name: .[0].name, n: ([.[].n] | add) }] | sort_by(-.n, .name)
    | "   ├─ \($said): \([.[0:12][] | "\(.n) \(.name)"] | join(", "))\(if length > 12 then ", and \(length - 12) kinds more" else "" end), over \($crews | of("crew"; "crews"))"' "$GROVE_BACKUP_RUN_TMP/ended.jsonl"
}

# .what = the disk and the ram the sweep gives back
freeze_sweep_iron_say() {
  local disk ram
  [[ "$(jq -s '[.[] | select(.how == "gone")] | length' "$GROVE_BACKUP_RUN_TMP/ended.jsonl")" -gt 0 ]] || return 0
  disk="$(freeze_sweep_freed "$GROVE_BACKUP_RUN_TMP/ended.jsonl")"
  ram="$(jq -s '[.[] | select(.how == "gone") | .ram] | add // 0 | . * 1024' "$GROVE_BACKUP_RUN_TMP/ended.jsonl")"
  echo "   ├─ iron back: at least $(grove_backup_bytes_human "$disk") of disk, $(grove_backup_bytes_human "$ram") of ram"
}

# .what = where --until-free was asked: is the room there, and who stays for it
freeze_sweep_room_say() {
  [[ "$FREEZE_SWEEP_NEED" -gt 0 ]] || return 0
  freeze_sweep_enough "$GROVE_BACKUP_RUN_TMP/ended.jsonl" \
    && { echo "   ├─ that is room enough: $(grove_backup_plural "$FREEZE_SWEEP_SPARED" "other idle crew") $([[ "$ARG_MODE" == plan ]] && echo 'would stay' || echo 'stayed') as they are"; return 0; }
  echo "   ├─ 🌙 short of $ARG_UNTIL_FREE free: these give back $(grove_backup_bytes_human "$(freeze_sweep_freed "$GROVE_BACKUP_RUN_TMP/ended.jsonl")") of the $(grove_backup_bytes_human "$FREEZE_SWEEP_NEED") it asks for"
}

# .what = the last line: the act that is due next, whatever came of the sweep
freeze_sweep_next_say() { # <rc> <how many were not reached>
  local line="$GIT_TREE_AT rhx git.tree.freeze $FREEZE_SWEEP_LINE --mode apply" glyph="✋" went short
  went="$(jq -s '[.[] | select(.how == "gone")] | length' "$GROVE_BACKUP_RUN_TMP/ended.jsonl")"
  short="$(( $(jq -s '[.[] | select(.rc != 0)] | length' "$GROVE_BACKUP_RUN_TMP/ended.jsonl") + $2 ))"
  [[ "$1" -eq 1 ]] && glyph="💥"
  [[ "$1" -eq 0 && "$went" -eq 0 ]] && { echo "   └─ naught to do: no crew here has sat still for $ARG_IDLE, and is above $FREEZE_SWEEP_DUE"; return 0; }
  [[ "$1" -eq 0 && "$ARG_MODE" == plan ]] && { echo "   └─ next: $line"; return 0; }
  [[ "$1" -eq 0 ]] && { echo "   └─ way back, each by its name: $GIT_TREE_AT rhx git.tree.rethaw --name <tree> --mode apply"; return 0; }
  [[ "$ARG_MODE" == plan && "$went" -eq 0 ]] && { echo "   └─ $glyph $short would be refused, and no other is due. do what each line says, then this same line again"; return 0; }
  [[ "$ARG_MODE" == plan ]] && { echo "   └─ $glyph $short would be refused, the rest go: $line"; return 0; }
  echo "   └─ $glyph $short not done. do what each line says, then this same line again: $line"
}
