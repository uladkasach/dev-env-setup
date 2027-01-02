#!/usr/bin/env bash
######################################################################
# .what = put a crew down, as far as it is told: warm, cool, cold, or deep, and off the grove at deep. one by
#   name, or each one that sat still for a while. and read where each crew is
#
# usage:
#   rhx git.tree.freeze get                                                       # where each crew is, and what an eject frees
#   rhx git.tree.freeze get --name svc-quotes.feat-x                              # one crew
#   rhx git.tree.freeze set --name svc-quotes.feat-x --into deep                  # plan: what would go, and what would refuse
#   rhx git.tree.freeze set --name svc-quotes.feat-x --into deep --mode apply
#   rhx git.tree.freeze set                                                       # each idle crew: cold past 3 days, deep past 14
#   rhx git.tree.freeze set --idle 3d --into deep --skip svc-core.main-line       # each crew idle for 3 days, less one
#   rhx git.tree.freeze set --idle 3d --into deep --until-free 90gb               # longest idle first, until 90 GB is free
#
# .the tiers, each one all of the one above it, and one part more let go
#   warm  its clones and its terminals are ended; what each needs to come back is written down
#   cool  node_modules is out
#   cold  its dir is two packed files on this grove, read back and equal by every file before it goes
#   deep  those two are in the camp backup, and naught of it is on this grove
#   at cold and deep its tombstone, a plain file, sits where its dir was: it says where the crew is, and the line
#   that calls it back, and git makes no tree over it
#
# guarantee:
#   - plan by default; a plan changes naught, and neither does a read
#   - each cause that refuses a crew is read before its first act, so a refused crew is as it was
#   - no copy is deleted before the next one is checked, so a run cut anywhere leaves a whole crew, and the
#     same line again goes on from there
#   - exit 0 = it is there · 1 = a fault, named · 2 = constraint
######################################################################
set -uo pipefail

# .what = what `--help` prints
help() {
  echo "git.tree.freeze — put a crew down whole, to call back later: off the grove, or as far as you say"
  echo ""
  echo "usage:"
  echo "  rhx git.tree.freeze get [--name <tree>] [--all]"
  echo "  rhx git.tree.freeze set [--until-free <size>] [--skip <tree>]… [--all] [--mode plan|apply]     # each idle crew, by its age"
  echo "  rhx git.tree.freeze set --name <tree> --into warm|cool|cold|deep [--mode plan|apply]"
  echo "  rhx git.tree.freeze set --idle <time> --into warm|cool|cold|deep [--until-free <size>] [--skip <tree>]… [--all] [--mode plan|apply]"
  echo ""
  echo "with no --name and no --idle, a crew that sat still for ${FREEZE_AGE_COLD_DAYS}d goes to cold, and one that did for ${FREEZE_AGE_DEEP_DAYS}d goes to deep"
  echo ""
  echo "options:"
  echo "  --name <tree>        the crew, by its tree's name; <org>/<tree> where two orgs have one"
  echo "  --idle <time>        each crew that showed no sign of work for this long: 3d, 12h, 30m"
  echo "  --until-free <size>  longest idle first, and stop once this much disk is free here: 90gb, 500mb"
  echo "  --skip <tree>        leave this one out of a sweep; as many as you like"
  echo "  --into <tier>        how far down; --name and --idle each need it"
  echo "                         warm  its clones and terminals end; ram comes back"
  echo "                         cool  node_modules goes too"
  echo "                         cold  its dir becomes two packed files on this grove"
  echo "                         deep  those go to the camp backup, and naught of it stays here"
  echo "                         at cold and deep, a file where its dir was says so, and how to call it back"
  echo "  --all                name every crew, not the first few of each kind"
  echo "  --mode plan|apply    plan names what would go, and what would refuse; it changes naught (default)"
  echo ""
  echo "run it on the crew's grove, as the seat that owns the work, from a window that is not the crew's:"
  echo "  cd ~/git/more/dev-env-setup && rhx git.tree.freeze set --name svc-quotes.feat-x --into deep"
  echo "to call it back:"
  echo "  cd ~/git/more/dev-env-setup && rhx git.tree.rethaw --name svc-quotes.feat-x --mode apply"
}

FREEZE_VERB_DIR="$(dirname "$(realpath "${BASH_SOURCE[0]}")")"
for FREEZE_VERB_FILE in git.tree.freeze.operations.sh git.tree.freeze.grove.operations.sh git.tree.freeze.sweep.operations.sh git.tree.freeze.get.operations.sh; do
  # shellcheck source=/dev/null
  source "$FREEZE_VERB_DIR/$FREEZE_VERB_FILE" || { echo "💥 MalfunctionError: could not load $FREEZE_VERB_FILE beside this skill" >&2; exit 1; }
done

# .what = the first cause that refuses this crew at this tier. rc 0 = none · 2 = one, named
freeze_refusal_ask() { # <into>
  local cause
  cause="$(jq -c --slurpfile engine "$GROVE_BACKUP_RUN_TMP/refusals.json" '{ facts: ., engine: $engine[0] }' "$GROVE_BACKUP_RUN_TMP/facts.json" \
    | freeze_refusals_of_facts "$1" "$GIT_TREE_AT")" || { freeze_stop 1 "the rules could not be asked of its facts"; return; }
  [[ -z "$cause" ]] && return 0
  mapfile -t FREEZE_FIX < <(jq -r '.fix[]' <<<"$cause")
  FREEZE_WHY="$(jq -r .what <<<"$cause")"
  return 2
}

######################################################################
# the steps: each takes a crew one tier down. rc 0 = there, FREEZE_SAID says what went · 1 or 2 = it stopped,
#   with its cause
######################################################################

# what leads the words of a step that had naught to do
FREEZE_NAUGHT="naught · "

######################################################################
# .what = down to warm: write what a rethaw needs, then end the crew's clones, windows, and processes
# usage: freeze_step_warm <the record to leave>
# .why the record first: a run cut after the first clone ended still knows each one that was open
# .why the facts are read again until they are empty: a clone that ends may leave a server behind, and a window
#   closed may end one that was not seen to be its own
######################################################################
freeze_step_warm() {
  local tmp="$GROVE_BACKUP_RUN_TMP" clones others windows left round session role
  freeze_at "ends its clones"
  clones="$(freeze_fact '.clones | length')" windows="$(freeze_fact '.windows | length')"
  others="$(jq --arg shells "$FREEZE_SHELLS" '[.clones[].pid] as $c | [.processes[] | select(.pid as $p | $c | index($p) | not) | select(.args | split(" ")[0] | sub("^.*/"; "") | test($shells) | not)] | length' "$tmp/facts.json")"
  grove_backup_frozen_record_set "$1" "$(freeze_fact .git_dir)" || { freeze_stop 1 "its record could not be written into $(freeze_fact .git_dir)"; return; }

  left="$(jq -r '([.processes[] | { key: "\(.pid)", value: .start }] | from_entries) as $start | .clones[] | [.pid, ($start["\(.pid)"] // empty)] | @tsv' "$tmp/facts.json" | crew_pids_end)" \
    || { freeze_stop 1 "a clone of it would not end: pid $left"; return; }
  for round in 1 2 3; do
    while IFS=$'\t' read -r session role; do
      crew_window_close "$session" "$(freeze_fact '.tree')" "$role" || { freeze_stop 1 "a window of it would not close: $session"; return; }
    done < <(jq -r '.windows[] | [.name, .role] | @tsv' "$tmp/facts.json")
    freeze_facts_set || return
    left="$(jq -r '.processes[] | [.pid, .start] | @tsv' "$tmp/facts.json" | crew_pids_end)" \
      || { freeze_stop 1 "a process of it would not end: pid $left"; return; }
    freeze_facts_set || return
    [[ "$(freeze_fact '.strays | length')" -gt 0 ]] && { freeze_refusal_ask warm; return; }
    [[ "$(freeze_is_settled)" == true ]] && break
    [[ "$round" -eq 3 ]] && { freeze_stop 1 "it starts again as it is ended: $(freeze_fact '[(.clones + .unread + .processes)[] | "pid \(.pid)"] + [.windows[].name] | join(", ")')"; return; }
  done
  crew_notes_get "$CREW_PATH" | xargs -0 -r rm -rf --
  # an install that was cut may have left another lockfile in the place of the crew's own
  crew_install_begun_settle "$CREW_PATH" "$(freeze_fact .git_dir)" || { freeze_stop 1 "$CREW_INSTALL_WHY"; return; }
  [[ -z "$CREW_INSTALL_ASIDE" ]] || freeze_say "its own pnpm-lock.yaml is back, from a cut install; the one that was there: $CREW_INSTALL_ASIDE"
  FREEZE_SAID="$(grove_backup_plural "$clones" clone) and $(grove_backup_plural "$others" process processes) ended, $(grove_backup_plural "$windows" terminal) closed"
  [[ $((clones + others + windows)) -eq 0 ]] && FREEZE_SAID="${FREEZE_NAUGHT}no clone and no process of it was up"
  return 0
}

# .what = down to cool: take its packages out
freeze_step_cool() {
  local tmp="$GROVE_BACKUP_RUN_TMP" bytes
  freeze_at "takes its packages out"
  # with its packages out, no install is unfinished
  rm -f -- "$(freeze_fact .git_dir)/install-begun"
  [[ "$(freeze_fact .modules)" == true || "$(crew_modules_get "$CREW_PATH" | wc -c)" -gt 0 ]] || { FREEZE_SAID="${FREEZE_NAUGHT}it has no node_modules"; return 0; }
  bytes="$(jq -r '.bytes.modules' "$tmp/record.json")"
  crew_modules_del "$CREW_PATH" "$tmp/unmade" || { freeze_stop 1 "$CREW_MODULES_WHY"; return; }
  mapfile -t -O "${#FREEZE_LET_GO[@]}" FREEZE_LET_GO <"$tmp/unmade"
  FREEZE_MODULES_OUT=1
  FREEZE_SAID="node_modules out, $(grove_backup_bytes_human "$bytes")"
  freeze_let_go_note "$1" && grove_backup_frozen_record_set "$1" "$(freeze_fact .git_dir)" || { freeze_stop 1 "its record could not be written into $(freeze_fact .git_dir)"; return; }
  freeze_facts_set
}

# .what = write what this run let go into the record: a rethaw tells the crew what it does not have
# .why an older line stays only where it names a node_modules: the rest was read afresh, and one that went at an
#   earlier run is not there to be read again
freeze_let_go_note() { # <record file>
  printf '%s\n' "${FREEZE_LET_GO[@]}" | jq -cRn --slurpfile record "$1" '
    $record[0] | .let_go = (reduce ([(.let_go // [])[] | select(endswith("node_modules"))] + [inputs | select(. != "")])[] as $l ([]; if index($l) then . else . + [$l] end))' >"$1.new" \
    && mv -f -- "$1.new" "$1"
}

# .what = down to cold: its dir becomes two packed files on this grove, proven before the dir goes
freeze_step_cold() {
  freeze_at "packs it, lays the pack aside, and compares the two"
  freeze_let_go_note "$1" || { freeze_stop 1 "its record could not be written"; return; }
  grove_backup_frozen_cold "$CREW_PATH" "$CREW_UNIT" "$1" || { freeze_stop $? "$GROVE_BACKUP_FROZEN_WHY" "${GROVE_BACKUP_FROZEN_FIX[@]}"; return; }
  freeze_tombstone_set cold "$(jq -r .freeze "$(grove_backup_frozen_dir_of "$CREW_UNIT")/packed/crew.json")" || freeze_tombstone_short_say
  FREEZE_SAID="packed, laid aside, and equal by every file"
}

# .what = down to deep: its files are in the camp backup, and the last of it goes from this grove
# .why its dir under grove-freeze/ goes last: until then a rerun still reads it as cold, and finishes it
freeze_step_deep() {
  local crew="$GROVE_BACKUP_RUN_TMP/crew.json"
  freeze_at "puts it in the camp backup"
  cp -- "$(grove_backup_frozen_dir_of "$CREW_UNIT")/packed/crew.json" "$crew" || { freeze_stop 1 "the record beside its pack could not be read"; return; }
  grove_backup_frozen_deep "$CREW_UNIT" || { freeze_stop $? "$GROVE_BACKUP_FROZEN_WHY" "${GROVE_BACKUP_FROZEN_FIX[@]}"; return; }
  freeze_tombstone_set deep "$(jq -r .freeze "$crew")" "$GROVE_BACKUP_GROVE" || freeze_tombstone_short_say
  [[ -z "$FREEZE_SAY_LEAD" || -z "$GROVE_BACKUP_FROZEN_NOTE" ]] || freeze_say "🌙 $GROVE_BACKUP_FROZEN_NOTE"
  FREEZE_SAID="$(jq -r '[.files[] | select(. != null)] | length' "$crew") files in the camp backup, each checked by s3${GROVE_BACKUP_FROZEN_NOTE:+ · 🌙 $GROVE_BACKUP_FROZEN_NOTE}"
  freeze_leftovers_del
}

# .what = the traces and the marks of a crew that is in the backup, and its dir under grove-freeze/
freeze_leftovers_del() {
  local -a roles=()
  mapfile -t roles < <(jq -r '.seats[].role' "$GROVE_BACKUP_RUN_TMP/crew.json")
  grove_backup_frozen_marks_del "$CREW_UNIT"
  crew_traces_del "$CREW_PATH" "${roles[@]}"
  grove_backup_frozen_dir_out "$CREW_UNIT" || { freeze_stop $? "$GROVE_BACKUP_FROZEN_WHY"; return; }
}

# .what = is aught of a crew at deep still on this grove? rc 0 = naught · 1 = FREEZE_FIX has a line each
freeze_left_ask() {
  local crew="$GROVE_BACKUP_RUN_TMP/crew.json"
  local -a roles=()
  mapfile -t roles < <(jq -r '.seats[].role' "$crew")
  mapfile -t FREEZE_FIX < <(crew_left_get "$GROVE_BACKUP_RUN_TMP/left" "$CREW_KIND" "$CREW_PATH" "$CREW_UNIT" "$(jq -r '.branch // ""' "$crew")" "$(jq -r '.git_entry // ""' "$crew")" "${roles[@]}")
  [[ "${#FREEZE_FIX[@]}" -eq 0 ]]
}

# .what = the same, as a step's cause: each part that is left by name, and the line that clears it
freeze_left_stop() {
  freeze_at "looks for what is left of it"
  freeze_left_ask && return 0
  freeze_stop 1 "a part of it is left on this grove" "${FREEZE_FIX[@]}" "it is whole in the backup. to clear these, run this again: $GIT_TREE_AT rhx git.tree.freeze set --name $CREW_NAME --into deep --mode apply"
}

# .what = a crew that is at deep already: its record comes from the backup, and what an earlier run could not
#   delete goes now
freeze_deep_again() {
  freeze_deep_record_get "$GROVE_BACKUP_RUN_TMP/crew.json" || return
  freeze_tombstone_of_facts || freeze_tombstone_short_say
  freeze_leftovers_del
}

# .what = a tombstone that could not be written: the crew is whole all the same, so it stops no freeze
freeze_tombstone_short_say() { freeze_say "🌙 no tombstone could be written at $CREW_PATH. where it is: $GIT_TREE_AT rhx git.tree.freeze get --name $CREW_NAME"; }

# .what = let go of each package in pnpm's shared cache that no tree uses, once a node_modules went
# .why never beside an install: it reads that cache as it links from it. asked now, for the facts are as old as the walk
freeze_cache_prune() {
  [[ "$FREEZE_MODULES_OUT" -eq 1 ]] && command -v pnpm >/dev/null || return 0
  ps -ww -eo args= 2>/dev/null | grep -E 'pnpm(\.cjs)? (.* )?(install|add|i)( |$)' >/dev/null && return 0
  timeout -k 30 900 pnpm store prune >/dev/null 2>&1
}

######################################################################
# one crew: may it go, and then the walk. a freeze by name and a sweep both take these two
######################################################################

######################################################################
# .what = read all that could refuse this crew, before the first act: rc 0, with <tmp>/facts.json,
#   <tmp>/refusals.json, and <tmp>/record.json, the record a freeze would leave
# usage: freeze_judge <into> <the command that puts it down>     once freeze_facts_set read its facts
# .why what no pack carries is asked only where the walk goes through cold: it reads each file of the tree
######################################################################
freeze_judge() {
  local into="$1" by="$2" tmp="$GROVE_BACKUP_RUN_TMP"
  printf '[]' >"$tmp/refusals.json"
  : >"$tmp/record.json"
  freeze_refusal_ask "$into" || return
  # a crew with no dir has a record already, beside its pack
  [[ -d "$CREW_PATH" ]] || { cp -- "$(grove_backup_frozen_dir_of "$CREW_UNIT")/packed/crew.json" "$tmp/record.json" 2>/dev/null; return 0; }
  crew_record_build "$tmp/facts.json" "$by" "$tmp/record.json" \
    || { freeze_stop 2 "its record would be refused: $GROVE_BACKUP_FROZEN_WHY" "a rethaw could not put it back as it was, so it is left as it is"; return; }
  [[ "$into" == cold || "$into" == deep ]] || return 0
  grove_backup_frozen_carries "$CREW_PATH" "$CREW_UNIT" "$tmp/refusals.json" "$tmp/let.go" || { freeze_stop 1 "$GROVE_BACKUP_FROZEN_WHY"; return; }
  mapfile -t FREEZE_LET_GO <"$tmp/let.go"
  freeze_refusal_ask "$into"
}

######################################################################
# .what = may this crew go? what a cut run left of it is put right first, by an apply alone
# usage: freeze_ready <into> <the command that puts it down>     once freeze_facts_set read its facts
#   rc 0, FREEZE_STEPS = the steps to take, naught where it is there · 1 or 2 = it may not, with its cause
#   FREEZE_CUT = 1 where a plan met a cut freeze: an apply puts its dir back first, so no more can be told yet
######################################################################
freeze_ready() {
  local into="$1" by="$2" tier
  FREEZE_LET_GO=() FREEZE_STEPS="" FREEZE_CUT=0
  freeze_at "asks what would refuse it"
  tier="$(freeze_fact .tier)"
  if [[ "$tier" == "freeze unfinished" ]]; then
    [[ "$ARG_MODE" == plan ]] && { FREEZE_CUT=1; return 0; }
    grove_backup_frozen_gone_back "$CREW_PATH" "$CREW_UNIT" || { freeze_stop $? "a freeze of it was cut, and its dir could not be put back: $GROVE_BACKUP_FROZEN_WHY" "${GROVE_BACKUP_FROZEN_FIX[@]}"; return; }
    freeze_say "a freeze of it was cut: its dir is back, and this one starts over"
  fi
  if [[ "$tier" == cold && "$ARG_MODE" == apply ]]; then
    grove_backup_frozen_cold_finish "$CREW_UNIT" || { freeze_stop 1 "what a cut freeze left could not be cleared: $GROVE_BACKUP_FROZEN_WHY"; return; }
    freeze_tombstone_of_facts || freeze_tombstone_short_say
  fi
  if [[ "$ARG_MODE" == apply && ( "$tier" == "freeze unfinished" || "$tier" == cold ) ]]; then freeze_facts_set || return; fi

  # a rethaw of it was cut ahead of its word to the bucket: the older freeze is called back there before a new one
  if [[ "$into" == cold && "$ARG_MODE" == apply && -d "$CREW_PATH" && -e "$(grove_backup_frozen_dir_of "$CREW_UNIT")/put-begun" ]]; then
    freeze_bucket_open && freeze_prefix_ask || { freeze_cause_stop; return; }
  fi

  freeze_judge "$into" "$by" || return
  FREEZE_STEPS="$(freeze_steps_of "$(freeze_fact .tier)" "$into" "$(freeze_is_settled)")"
  [[ "$FREEZE_STEPS" == *cold* ]] || return 0
  # what a freeze packs against, asked before the first act: an origin that is silent would stop it at cool
  freeze_at "asks origin what it has"
  grove_backup_frozen_base_ask "$CREW_PATH" "$ARG_MODE" || { freeze_stop 2 "its origin does not answer, so no pack of it could be made: $GROVE_BACKUP_FROZEN_WHY" "once it answers, run this again"; return; }
}

######################################################################
# .what = the walk down: each step of FREEZE_STEPS, in order
# usage: freeze_go <into> <the command that puts it down>     once freeze_ready said it may
#   rc 0 = it is there · 1 or 2 = it stopped. FREEZE_TOUCHED = 1 once an act on it began, and then FREEZE_REST says
#   where it stopped, and the line that calls it back
######################################################################
freeze_go() {
  local into="$1" by="$2" tmp="$GROVE_BACKUP_RUN_TMP" step rc tier why
  local -a fix=()
  FREEZE_TOUCHED=0 FREEZE_REST="" GROVE_BACKUP_FROZEN_TORN=0
  tier="$(freeze_fact .tier)"
  if [[ -z "$FREEZE_STEPS" ]]; then
    [[ "$into" != deep ]] || freeze_deep_again
    return
  fi
  # a fetch may take a while, and a human may have come back to it since
  if [[ "$FREEZE_STEPS" == *warm* ]]; then
    freeze_facts_set && freeze_refusal_ask "$into" || return
    crew_record_build "$tmp/facts.json" "$by" "$tmp/record.json" || { freeze_stop 2 "its record would be refused: $GROVE_BACKUP_FROZEN_WHY" "a rethaw could not put it back as it was, so it is left as it is"; return; }
  fi
  FREEZE_TOUCHED=1
  while IFS= read -r step; do
    "freeze_step_$step" "$tmp/record.json"
    rc=$?
    if [[ "$rc" -ne 0 ]]; then
      why="$FREEZE_WHY" fix=("${FREEZE_FIX[@]}")
      freeze_facts_set && tier="$(freeze_fact .tier)" || tier="a tier that could not be read"
      FREEZE_REST="it is at $tier"
      # a call back reads the same torn pack, so its fix alone leads back
      [[ "${GROVE_BACKUP_FROZEN_TORN:-0}" -eq 1 ]] || FREEZE_REST+=". to call it back: $GIT_TREE_AT rhx git.tree.rethaw --name $CREW_NAME --mode apply"
      freeze_stop "$rc" "$why" "${fix[@]}"
      return
    fi
    # a sweep has one line per crew, and a step that found its part gone at an earlier run has none of its own
    [[ -z "$FREEZE_SAY_LEAD" ]] || continue
    [[ "$FREEZE_SAID" == "$FREEZE_NAUGHT"* && "$(freeze_tier_rank "$tier")" -ge "$(freeze_tier_rank "$step")" ]] || echo "   ├─ $step: ${FREEZE_SAID#"$FREEZE_NAUGHT"}"
  done <<<"$FREEZE_STEPS"
}

######################################################################
# set --name: one crew
######################################################################

# .what = the plan of one crew, a line per part, and naught changed
freeze_render_plan() { # <into>
  local into="$1" steps="$FREEZE_STEPS" again
  again="$GIT_TREE_AT rhx git.tree.freeze set --name $ARG_NAME --into $into --mode apply"
  [[ "$FREEZE_CUT" -eq 1 ]] && { echo "   ├─ a freeze of it was cut: an apply puts its dir back first, then goes on"; echo "   └─ next: $again"; return 0; }
  [[ -z "$steps" ]] && { echo "   └─ it is at $into already: naught to do"; return 0; }
  echo "   ├─ would go: $(freeze_fact .tier) → $into"
  [[ $'\n'"$steps" == *$'\n'warm* ]] && jq -r 'select((.clones + .windows | length) > 0) | "   ├─ would end: \(.clones | length) of its clones, \(.windows | length) of its terminals"' "$GROVE_BACKUP_RUN_TMP/facts.json"
  [[ "$steps" == *cool* && "$(freeze_fact .modules)" == true ]] && echo "   ├─ would take out: node_modules, $(grove_backup_bytes_human "$(jq -r .bytes.modules "$GROVE_BACKUP_RUN_TMP/record.json")")"
  [[ -s "$GROVE_BACKUP_RUN_TMP/record.json" ]] && echo "   ├─ rides along: $(freeze_carried_said "$GROVE_BACKUP_RUN_TMP/record.json")"
  [[ "${#FREEZE_LET_GO[@]}" -gt 0 ]] && echo "   ├─ would let go: $(freeze_let_go_said)"
  [[ "$steps" == *cold* ]] && echo "   ├─ no plan can foresee: too little room for its pack, a put denied, a pack that reads back unlike, a file that moves as it is packed"
  echo "   └─ next: $again"
}

# .what = each file let go, named, on one line
freeze_let_go_said() { printf '%s\n' "${FREEZE_LET_GO[@]}" | freeze_joined; }

# .what = `set --name`: one crew, down to one tier
freeze_set_name() {
  local into="$ARG_INTO" rc by disk ram
  by="set --name $ARG_NAME --into $into"
  FREEZE_INDEX="" FREEZE_LET_GO=() FREEZE_MODULES_OUT=0

  echo "🧊 git.tree.freeze $by$([[ "$ARG_MODE" == apply ]] && echo ' --mode apply')"
  VERB_HEADER_OPEN=1
  grove_backup_run_begin || malfunction "no scratch dir could be made under $(grove_backup_state_dir)" "read its disk and its permissions, then run this again"
  trap grove_backup_run_end EXIT
  freeze_tick_begin
  # the bucket is asked for where the crew is bound for it, or where none of that name sits on this grove
  if [[ "$into" == deep ]]; then
    freeze_bucket_open && freeze_prefix_ask || freeze_cause_refuse
  fi
  [[ "$into" == deep ]] || freeze_grove_name_set
  echo "   ├─ $(verb_on_line)"
  if ! crew_look "$ARG_NAME" "$FREEZE_INDEX"; then
    [[ -n "$FREEZE_INDEX" || "${#CREW_HITS[@]}" -gt 0 ]] || freeze_bucket_open || freeze_cause_refuse
    crew_find "$ARG_NAME" "$FREEZE_INDEX"
  fi
  freeze_crew_take git.tree.freeze

  freeze_facts_set && freeze_ready "$into" "$by" || freeze_refuse_whole $?
  [[ "$ARG_MODE" == plan ]] && { freeze_render_plan "$into"; return 0; }

  disk="$(freeze_disk_used)" ram="$(grove_ram_used)"
  freeze_go "$into" "$by"
  rc=$?
  [[ "$rc" -eq 0 || -z "$FREEZE_REST" ]] || freeze_refuse "$rc" "$FREEZE_REST"
  [[ "$rc" -eq 0 ]] || freeze_refuse_whole "$rc"
  if [[ -n "$FREEZE_STEPS" ]]; then
    freeze_cache_prune || echo "   ├─ 🌙 pnpm's shared cache could not be pruned; naught of the crew is in it"
    [[ -z "$(freeze_let_go_said)" ]] || echo "   ├─ let go: $(freeze_let_go_said)"
  fi
  [[ "$into" != deep ]] || freeze_left_stop || freeze_refuse $?
  freeze_tick_end
  [[ -n "$FREEZE_STEPS" ]] || { echo "   └─ it is at $into already: naught to do"; return 0; }
  [[ "$into" != deep ]] || echo "   ├─ left on this grove: $(freeze_left_said)"
  echo "   ├─ disk: $(grove_backup_bytes_human $(( disk * 1024 ))) used → $(grove_backup_bytes_human $(( $(freeze_disk_used) * 1024 )))"
  echo "   ├─ ram: $(grove_backup_bytes_human "${ram%%$'\t'*}") used → $(grove_backup_bytes_human "$(grove_ram_used | cut -f1)")"
  echo "   └─ way back: $GIT_TREE_AT rhx git.tree.rethaw --name $ARG_NAME --mode apply"
}

######################################################################
# the words it takes
######################################################################

# .what = the words of the call, judged, then the read, the freeze of one, or the sweep they name
freeze_main() {
  local see="see: rhx git.tree.freeze --help"
  if [[ " $* " == *" help "* || " $* " == *" --help "* || " $* " == *" -h "* ]]; then help; return 0; fi
  verb_args_set git.tree.freeze "name into mode idle until-free skip all" "$@"
  [[ "${ARG_WORDS[*]}" == set || "${ARG_WORDS[*]}" == get ]] || constraint "say what to do: set, or get" "$see"
  FREEZE_SAY_LEAD="" FREEZE_AT_LEAD=""
  if [[ "${ARG_WORDS[*]}" == get ]]; then
    [[ -z "$ARG_INTO$ARG_IDLE$ARG_UNTIL_FREE" && "${#ARG_SKIP[@]}" -eq 0 && " $* " != *" --mode "* ]] || constraint "get only reads: it takes --name and --all" "to put a crew down: rhx git.tree.freeze set --help"
    [[ -z "$ARG_NAME" || "$ARG_ALL" -eq 0 ]] || constraint "--all names every crew, and --name is one of them" "$see"
    freeze_engine_load grove_backup_frozen_cold=grove.backup.frozen.acts.sh
    [[ -n "$ARG_NAME" ]] && { freeze_get_name; return; }
    freeze_get_all
    return
  fi
  # with no crew, no wait, and no tier named: each one that is idle, to the tier of its age
  if [[ -z "$ARG_NAME$ARG_IDLE$ARG_INTO" ]]; then
    ARG_INTO=age
    freeze_engine_load grove_backup_frozen_cold=grove.backup.frozen.acts.sh
    freeze_set_idle
    return
  fi
  [[ -n "$ARG_NAME" || -n "$ARG_IDLE" ]] || constraint "say which: --name <tree>, or --idle <time> for each that sat still that long" "$see"
  [[ -z "$ARG_NAME" || -z "$ARG_IDLE" ]] || constraint "--name is one crew, and --idle is each that sat still: name one of the two" "$see"
  [[ -z "$ARG_NAME" || ( "${#ARG_SKIP[@]}" -eq 0 && "$ARG_ALL" -eq 0 && -z "$ARG_UNTIL_FREE" ) ]] || constraint "--until-free, --skip, and --all are for many crews, and --name is one" "$see"
  freeze_tier_rank "$ARG_INTO" >/dev/null && [[ "$ARG_INTO" != live ]] || constraint "--into takes warm, cool, cold, or deep$([[ -n "$ARG_INTO" ]] && printf ", got '%s'" "$ARG_INTO" || printf ', and is absent')" "$see"
  freeze_engine_load grove_backup_frozen_cold=grove.backup.frozen.acts.sh
  [[ -n "$ARG_NAME" ]] && { freeze_set_name; return; }
  freeze_set_idle
}

# run only when executed — a play sources this file and calls freeze_main itself
if [[ "${BASH_SOURCE[0]}" == "$0" ]]; then
  freeze_main "$@"
  exit $?
fi
