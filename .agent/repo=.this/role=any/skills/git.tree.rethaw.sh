#!/usr/bin/env bash
######################################################################
# .what = call a crew back, from wherever a freeze left it: its files, its packages, and each clone in the duct
#   and the conversation it had
#
# usage:
#   rhx git.tree.rethaw --name svc-quotes.feat-x                  # plan: what would come back, and what would refuse
#   rhx git.tree.rethaw --name svc-quotes.feat-x --mode apply
#   rhx git.tree.rethaw --name svc-quotes.feat-x --into warm --mode apply     # its files alone, no clone up
#
# .one road from every tier: deep is fetched and is cold · cold is laid and is cool · cool is installed and is
#   warm · warm is booted and is live
#
# guarantee:
#   - plan by default; a plan changes naught
#   - each cause that refuses a crew is read before its first act, so a refused crew is as it was
#   - its packed copy goes only once it is a whole dir again, so a run cut anywhere leaves a whole crew, and
#     the same line again goes on from there
#   - exit 0 = it is there · 1 = a fault, named · 2 = constraint
######################################################################
set -uo pipefail

# .what = what `--help` prints
help() {
  echo "git.tree.rethaw — call a frozen crew back whole: its files, and each clone where it was"
  echo ""
  echo "usage:"
  echo "  rhx git.tree.rethaw --name <tree> [--into live|warm] [--mode plan|apply]"
  echo ""
  echo "options:"
  echo "  --name <tree>        the crew, by its tree's name; <org>/<tree> where two orgs have one"
  echo "  --into live|warm     live  each clone is up, in the duct and the conversation it had (default)"
  echo "                       warm  its files and its packages, and no clone up"
  echo "  --mode plan|apply    plan names what would come back, and what would refuse; it changes naught (default)"
  echo ""
  echo "run it on the grove, as the seat that owns the work:"
  echo "  cd ~/git/more/dev-env-setup && rhx git.tree.rethaw --name svc-quotes.feat-x --mode apply"
  echo "to see each frozen crew:"
  echo "  cd ~/git/more/dev-env-setup && rhx git.tree.freeze get"
}

# shellcheck source=git.tree.freeze.operations.sh
source "$(dirname "$(realpath "${BASH_SOURCE[0]}")")/git.tree.freeze.operations.sh" || { echo "💥 MalfunctionError: could not load git.tree.freeze.operations.sh beside this skill" >&2; exit 1; }
# shellcheck source=git.tree.crew.up.operations.sh
source "$FREEZE_DIR/git.tree.crew.up.operations.sh" || { echo "💥 MalfunctionError: could not load git.tree.crew.up.operations.sh beside this skill" >&2; exit 1; }

######################################################################
# the facts, and what refuses
######################################################################

# .what = does this crew come back from a pack, here or in the bucket? rc 0 = yes
rethaw_is_packed() { [[ "$1" == deep || "$1" == cold || "$1" == "rethaw unfinished" ]]; } # <tier>

######################################################################
# .what = all a rethaw asks of a crew, into <tmp>/road.json: its facts, and with them
#   `of`     the record it comes back by, from the bucket, from beside its pack, or its own; null where it has none
#   `owed`   its seats that are not up · `seats` each of them
#   `tip` `out_at`   what the clone of its repo says of its branch
# usage: rethaw_road_set     once freeze_facts_set read its facts
######################################################################
rethaw_road_set() {
  local tmp="$GROVE_BACKUP_RUN_TMP" tier branch short clone tip="" out_at="" frozen
  tier="$(freeze_fact .tier)"
  frozen="$(grove_backup_frozen_dir_of "$CREW_UNIT")"
  freeze_fact .record >"$tmp/of.json"
  if [[ "$tier" == deep ]]; then freeze_deep_record_get "$tmp/of.json" || return; fi
  # its own reader already passed it, as one of the facts
  if [[ "$tier" == cold || "$tier" == "rethaw unfinished" ]]; then cp -- "$tmp/facts/packed" "$tmp/of.json" || { freeze_stop 1 "the record beside its pack could not be read"; return; }; fi

  if rethaw_is_packed "$tier"; then
    clone="$(rethaw_clone_path)"
    branch="$(jq -r '.branch // ""' "$tmp/of.json")"
    short="${branch#refs/heads/}"
    if [[ -n "$branch" && -d "$clone/.git" ]]; then
      tip="$(grove_backup_git "$clone" rev-parse -q --verify "$branch")"
      # its own entry, left by a run that was cut, is no other tree
      out_at="$(grove_backup_lay_live_checkout_of "$clone" "$short" | awk -v own="$CREW_PATH" -v frozen="$frozen/" '$0 != own && index($0, frozen) != 1' | head -n 1)"
    fi
  fi
  # a crew that comes from a pack has no clone and no window here: what is up is another's
  jq -c --slurpfile of "$tmp/of.json" --argjson packed "$(rethaw_is_packed "$tier" && echo true || echo false)" --arg tip "$tip" --arg out_at "$out_at" '
    def text: if . == "" then null else . end;
    . + { of: $of[0], tip: ($tip | text), out_at: ($out_at | text) }
    | if $packed then . + { record: $of[0], clones: [], crashed: [], history: null } else . end' "$tmp/facts.json" >"$tmp/road.new" || { freeze_stop 1 "its facts could not be read as a road back"; return; }
  crew_seats_of <"$tmp/road.new" >"$tmp/seats.json"
  jq -c --slurpfile seats "$tmp/seats.json" --argjson owed "$(rethaw_owed_of "$(<"$tmp/seats.json")" <"$tmp/road.new")" '. + { seats: $seats[0], owed: $owed }' "$tmp/road.new" >"$tmp/road.json" \
    || { freeze_stop 1 "its seats could not be read"; return; }
}

# .what = one fact of the way back, by a jq path
rethaw_fact() { jq -r "$1" "$GROVE_BACKUP_RUN_TMP/road.json"; }
rethaw_clone_path() { printf '%s/git/%s/%s' "$(grove_backup_seat_home)" "$(freeze_fact .org)" "$(freeze_fact .repo)"; }

######################################################################
# .what = the first cause that refuses this rethaw. rc 0 = none · 1 or 2 = one, named
# .why the bucket and the disk are asked last: the rules cost no read
######################################################################
rethaw_refusal_ask() {
  local tmp="$GROVE_BACKUP_RUN_TMP" cause tier
  cause="$(rethaw_refusals_of_facts "$GIT_TREE_AT" "$(rethaw_clone_path)" <"$tmp/road.json")" || { freeze_stop 1 "the rules could not be asked of its facts"; return; }
  if [[ -n "$cause" ]]; then
    mapfile -t FREEZE_FIX < <(jq -r '.fix[]' <<<"$cause")
    FREEZE_WHY="$(jq -r .what <<<"$cause")"
    return 2
  fi
  tier="$(freeze_fact .tier)"
  rethaw_is_packed "$tier" || return 0
  if [[ "$tier" == deep ]]; then
    grove_backup_frozen_readable_ask "$CREW_UNIT" "$(freeze_fact .bucket.grove)" "$(freeze_fact .bucket.freeze)" "$tmp/of.json" "$FREEZE_INDEX" \
      || { freeze_stop $? "$GROVE_BACKUP_FROZEN_WHY" "${GROVE_BACKUP_FROZEN_FIX[@]}"; return; }
  fi
  grove_backup_frozen_back_room_ask "$tmp/of.json" "$([[ "$tier" == deep ]] && echo true || echo false)" \
    || { freeze_stop $? "$GROVE_BACKUP_FROZEN_WHY" "make room, then run this again. a crew to put down: $GIT_TREE_AT rhx git.tree.freeze get"; return; }
}

######################################################################
# the steps: each takes a crew one tier up. rc 0 = there · 1 or 2 = it stopped, with its cause
######################################################################

# .what = deep → cold: its files, down from the bucket, each hash compared
rethaw_step_fetch() {
  local record="$GROVE_BACKUP_RUN_TMP/of.json" n
  grove_backup_frozen_fetch "$CREW_UNIT" "$(freeze_fact .bucket.grove)" "$(freeze_fact .bucket.freeze)" "$record.raw" || { freeze_stop $? "$GROVE_BACKUP_FROZEN_WHY" "${GROVE_BACKUP_FROZEN_FIX[@]}"; return; }
  RETHAW_FETCHED=fetched
  n="$(jq '[.files[] | select(. != null)] | length' "$record")"
  echo "   ├─ from: deep, $(rethaw_since_said) · $(grove_backup_bytes_human "$(rethaw_fact '[.of.files[] | .bytes // 0] | add')") fetched, $([[ "$n" -eq 1 ]] && echo 'its hash fits' || echo 'both hashes fit')"
}

# .what = cold → a dir again, and what the lay had to say of it
rethaw_step_lay() {
  grove_backup_frozen_laid "$CREW_UNIT" "$RETHAW_FETCHED" || { freeze_stop $? "$GROVE_BACKUP_FROZEN_WHY" "${GROVE_BACKUP_FROZEN_FIX[@]}"; return; }
  echo "   ├─ laid: $(freeze_carried_said "$GROVE_BACKUP_RUN_TMP/of.json")"
  rethaw_lay_lines_say
}

# .what = the lines of a lay a human acts on: what it left disarmed, or could not put back
rethaw_lay_lines_say() {
  local line said=0
  for line in "${LAY_LINES[@]}"; do
    [[ "$line" == "   "* ]] && { [[ "$said" -eq 1 ]] && echo "   │  ${line#   }"; continue; }
    said=0
    [[ "$line" == 🌙* || "$line" == ⚠️* || "$line" == ↻* ]] && { said=1; echo "   ├─ $line"; }
  done
  return 0
}

# .what = the word to the bucket that it is back, and its packed copy gone
rethaw_step_finish() {
  grove_backup_frozen_called_back "$CREW_UNIT" || { freeze_stop $? "$GROVE_BACKUP_FROZEN_WHY" "${GROVE_BACKUP_FROZEN_FIX[@]}"; return; }
}

# .what = cool → warm: its packages
rethaw_step_install() {
  local rc
  freeze_facts_set || return
  [[ "$(freeze_fact '.lockfile and (.install_begun or (.modules | not))')" == true ]] || return 0
  crew_modules_set "$CREW_PATH" "$(freeze_fact .git_dir)" "$GROVE_BACKUP_RUN_TMP"
  rc=$?
  # a login that lapsed since is the caller's to renew, and no second try mends it
  [[ "$rc" -eq 0 || ! "$CREW_INSTALL_WHY" =~ (ERR_PNPM_FETCH_40[13]|UNAUTHORIZED|ENEEDAUTH) ]] \
    || { freeze_stop 2 "the install was refused by the registry: $CREW_INSTALL_WHY" "log in there, then run this again: rhx keyrack unlock --owner ehmpath --env test" "its files are whole, and its pnpm-lock.yaml is its own"; return; }
  [[ "$rc" -eq 0 ]] \
    || { freeze_stop 1 "its install failed: $CREW_INSTALL_WHY" "its files are whole, and its pnpm-lock.yaml is its own. mend the cause, or open it by hand: rhx duct.open --on duct:///$(freeze_fact .tree)/mechanic"; return; }
  [[ -z "$CREW_INSTALL_ASIDE" ]] || echo "   ├─ its own pnpm-lock.yaml is back, from a cut install; the one that was there: $CREW_INSTALL_ASIDE"
  [[ -z "$CREW_INSTALL_WHY" ]] && echo "   ├─ installed: its packages"
  [[ -n "$CREW_INSTALL_WHY" ]] && echo "   ├─ 🌙 the install failed, and went on with no scripts: $CREW_INSTALL_WHY$([[ "$ARG_INTO" == live ]] && echo '. each clone is told')"
  [[ "${#CREW_INSTALL_CHANGED[@]}" -eq 0 ]] || echo "   ├─ the install changed: $(rethaw_changed_said)"
  return 0
}

# .what = the files the install changed, on one line
rethaw_changed_said() { printf '%s\0' "${CREW_INSTALL_CHANGED[@]}" | LC_ALL=C tr -c '\0\040-\176' '?' | tr '\0' '\n' | freeze_joined; }

######################################################################
# .what = warm → live: each seat that is not up
# .why a clone that will not come up ends no other: each is tried, then the verb says which did not
######################################################################
rethaw_step_boot() {
  local tmp="$GROVE_BACKUP_RUN_TMP" down seat role ran rc told=0
  local -a why=()
  freeze_facts_set && rethaw_road_set || return
  [[ "$(rethaw_fact '.owed | length')" -gt 0 ]] || return 0
  down="$(rethaw_fact '.of.put_down.at // ""')"
  [[ -z "$down" ]] || crew_clock_shift "$CREW_PATH" "$(date -u -d "$down" +%s)"
  [[ "$(rethaw_fact '.of.bytes.ram // 0')" -le "$(crew_ram_free)" ]] || echo "   ├─ 🌙 this grove has less ram free than it had in use: $(grove_backup_bytes_human "$(rethaw_fact .of.bytes.ram)")"
  mkdir -p "$tmp/up"
  crew_seats_up "$CREW_PATH" "$(rethaw_fact .owed)" "$tmp/up"
  rethaw_tell_write "$down" >"$tmp/tell"
  while IFS= read -r seat; do
    role="$(jq -r .role <<<"$seat")" ran="$(jq -r .ran <<<"$seat")"
    [[ -e "$tmp/up/$role.up" ]] || { why+=("$role: $(<"$tmp/up/$role.why")"); continue; }
    [[ "$ran" == true ]] || { echo "   ├─ $role: up, a fresh shell"; continue; }
    [[ "$(jq -r '.mode // "acceptEdits"' <<<"$seat")" == "$(crew_mode_plain "$(jq -r '.mode // ""' <<<"$seat")")" ]] || echo "   ├─ 🌙 $role comes back in acceptEdits: it was in $(jq -r .mode <<<"$seat"), which asks no human"
    echo "   ├─ $role: up, $(jq -r 'if .session == null then "as it was, with no conversation yet" else "in the conversation it left" end' <<<"$seat") · duct:///$(freeze_fact .tree)/$role"
    crew_clone_tell "$CREW_PATH" "$role" "$(<"$tmp/up/$role.clone")" "$tmp/tell" "$RETHAW_TELL_MARK" || echo "   ├─ 🌙 $role could not be told it was frozen: tell it, at duct:///$(freeze_fact .tree)/$role"
  done < <(jq -c '.owed[]' "$tmp/road.json")
  [[ "${#why[@]}" -eq 0 ]] && return 0
  freeze_stop 1 "$([[ "${#why[@]}" -eq 1 ]] && echo 'a seat of it did' || echo 'seats of it did') not come up: ${why[0]}" "${why[@]:1}"
}

######################################################################
# .what = what each clone is told, once: what it cannot know of itself
# usage: rethaw_tell_write <when it was put down, or empty>
# .why the time to the second: a clone's own conversation is searched for it, and says it once
######################################################################
rethaw_tell_write() {
  local down="$1" let_go
  let_go="$(rethaw_fact '(.of.let_go // [])[]' | freeze_joined)"
  [[ -n "$down" ]] && printf 'you were frozen %s, and called back %s. your files, commits, and .temp are as you left them.\n' "${down%%T*}" "$RETHAW_TELL_MARK"
  [[ -n "$down" ]] || printf 'your process had ended, and you were called back %s. your files, commits, and .temp are as you left them.\n' "$RETHAW_TELL_MARK"
  printf '%s\n' '- your process ended, so any watch, loop, timer, or open ask you had is gone. origin may have moved'
  [[ -z "$let_go" ]] || printf -- '- not kept: %s\n' "$let_go"
  rethaw_login_is_let_go && printf '%s\n' '- a login is among those. fetch it again: rhx keyrack unlock --owner ehmpath --env test'
  [[ -z "${CREW_INSTALL_WHY:-}" ]] || printf -- '- the install failed, and went on with no scripts: %s\n' "$CREW_INSTALL_WHY"
  [[ "${#CREW_INSTALL_CHANGED[@]}" -eq 0 ]] || printf -- '- the install changed: %s\n' "$(rethaw_changed_said)"
  # a clone that reads "you are called back" takes it for an order, and goes on with work no one asked for since
  printf '%s\n' '- this asks naught of you: say ok, start no work, and rest until you are asked'
}

# .what = did the freeze let go of a login the crew works with? rc 0 = yes
# .why claude's own is passed over: the grove signs it in, and no keyrack has it
rethaw_login_is_let_go() {
  local line
  while IFS= read -r line; do
    [[ "${line##*/}" != .credentials.json ]] && grove_backup_frozen_is_fetched_again "$line" && return 0
  done < <(rethaw_fact '(.of.let_go // [])[]')
  return 1
}

######################################################################
# the words
######################################################################

# .what = since when it is frozen, where its record says so
rethaw_since_said() {
  local at
  at="$(rethaw_fact '.of.put_down.at // ""')"
  [[ -n "$at" ]] && printf 'frozen %s' "$(freeze_ago_said "$at")" || printf 'and no record says since when'
}

# .what = each other conversation a human typed in, by the line that opens it, where no record says who was open
rethaw_others_say() {
  local seat
  local -a lines=()
  [[ "$(rethaw_fact '.of == null and any(.owed[]; .ran) and .history != null')" == true ]] || return 0
  while IFS= read -r seat; do lines+=("$(crew_seat_line "$CREW_PATH" "$seat")"); done < <(jq -c '.history.others[] | . + { role: "mechanic" }' "$GROVE_BACKUP_RUN_TMP/road.json")
  echo "   ├─ 🌙 no record says who was open here, so its newest conversation comes back$([[ "${#lines[@]}" -gt 0 ]] && echo '. each other one opens by its own line')"
  for seat in "${lines[@]}"; do echo "   │  ├─ $seat"; done | sed '$ s/├─/└─/'
}

# .what = what each seat comes back as, on one line
rethaw_owed_said() { jq -r '.owed[] | "\(.role), \(if .ran | not then "a fresh shell" elif .session == null then "with no conversation yet" else "in the conversation it left" end)"' "$GROVE_BACKUP_RUN_TMP/road.json" | freeze_joined; }

# .what = what the freeze let go and no rethaw makes again
rethaw_let_go_say() {
  local said
  said="$(rethaw_fact '(.of.let_go // [])[]' | freeze_joined)"
  [[ -z "$said" ]] || echo "   ├─ let go, and not made again: $said"
}

# .what = the plan of one crew, a line per part, and naught changed
rethaw_render_plan() { # <into> <steps>
  local into="$1" steps="$2" tier
  tier="$(freeze_fact .tier)"
  echo "   ├─ would come back: $tier → $into$([[ "$(rethaw_fact .of)" != null ]] && printf ', %s' "$(rethaw_since_said)")"
  [[ "$steps" == *fetch* ]] && echo "   ├─ would fetch: $(grove_backup_bytes_human "$(rethaw_fact '[.of.files[] | .bytes // 0] | add')")"
  [[ "$steps" == *lay* ]] && echo "   ├─ would lay: $(freeze_carried_said "$GROVE_BACKUP_RUN_TMP/of.json")"
  [[ "$steps" == *install* && ( "$tier" != deep && "$tier" != cold || "$(rethaw_fact '.of.bytes.modules')" -gt 0 ) ]] && echo "   ├─ would install: its packages$(rethaw_fact '.of.bytes.modules // 0' | awk '$1 > 0 { print $1 }' | while read -r n; do printf ', %s' "$(grove_backup_bytes_human "$n")"; done)"
  [[ "$steps" == *boot* ]] && { echo "   ├─ would boot: $(rethaw_owed_said)"; rethaw_others_say; }
  rethaw_let_go_say
  echo "   └─ next: $GIT_TREE_AT rhx git.tree.rethaw --name $ARG_NAME$([[ "$into" == warm ]] && echo ' --into warm') --mode apply"
}

######################################################################
# the one crew
######################################################################
rethaw_name() {
  local into="$ARG_INTO" tmp tier steps step rc again reached=1 frozen
  again="$GIT_TREE_AT rhx git.tree.rethaw --name $ARG_NAME$([[ "$into" == warm ]] && echo ' --into warm') --mode apply"
  FREEZE_INDEX="" RETHAW_FETCHED="" CREW_INSTALL_WHY="" CREW_INSTALL_CHANGED=()
  RETHAW_TELL_MARK="$(date -u -d "@$(grove_backup_now)" '+%Y-%m-%d %H:%M:%SZ')"

  echo "🌅 git.tree.rethaw --name $ARG_NAME$([[ "$into" == warm ]] && echo ' --into warm')$([[ "$ARG_MODE" == apply ]] && echo ' --mode apply')"
  VERB_HEADER_OPEN=1
  grove_backup_run_begin || malfunction "no scratch dir could be made under $(grove_backup_state_dir)" "read its disk and its permissions, then run this again"
  trap grove_backup_run_end EXIT
  tmp="$GROVE_BACKUP_RUN_TMP"
  # the bucket is always asked: a crew of this name may sit there beside the one that is here
  freeze_bucket_open || reached=0
  if [[ "$reached" -eq 0 ]]; then
    # no bucket by name: each act that would put a word there then stops, and says so
    GROVE_BACKUP_BUCKET=""
    local cause="$GROVE_BACKUP_CAUSE" fix="$GROVE_BACKUP_FIX"
    freeze_grove_name_set
    GROVE_BACKUP_CAUSE="$cause" GROVE_BACKUP_FIX="$fix"
  fi
  echo "   ├─ $(verb_on_line)"
  if ! crew_look "$ARG_NAME" "$FREEZE_INDEX"; then
    [[ "$reached" -eq 1 || "${#CREW_HITS[@]}" -gt 0 ]] || freeze_cause_refuse
    crew_find "$ARG_NAME" "$FREEZE_INDEX"
  fi
  [[ "$reached" -eq 1 ]] || echo "   ├─ 🌙 the backup is out of reach, so no crew of this name was looked for at deep: $GROVE_BACKUP_CAUSE"
  freeze_crew_take git.tree.rethaw
  freeze_facts_set || freeze_refuse $?
  tier="$(freeze_fact .tier)"
  frozen="$(grove_backup_frozen_dir_of "$CREW_UNIT")"
  if [[ "$reached" -eq 1 && ( "$tier" == deep || -e "$frozen/put-begun" ) ]]; then freeze_prefix_ask || freeze_cause_refuse; fi

  if [[ "$tier" == "freeze unfinished" ]]; then
    [[ "$ARG_MODE" == plan ]] && { echo "   ├─ a freeze of it was cut: an apply puts its dir back first, then goes on"; echo "   └─ next: $again"; return 0; }
    grove_backup_frozen_gone_back "$CREW_PATH" "$CREW_UNIT" || { freeze_stop $? "a freeze of it was cut, and its dir could not be put back: $GROVE_BACKUP_FROZEN_WHY" "${GROVE_BACKUP_FROZEN_FIX[@]}"; freeze_refuse $?; }
    echo "   ├─ a freeze of it was cut: its dir is back"
    freeze_facts_set || freeze_refuse $?
    tier="$(freeze_fact .tier)"
  fi

  rethaw_road_set && rethaw_refusal_ask
  rc=$?
  [[ "$rc" -eq 0 ]] || freeze_refuse_whole "$rc"
  steps="$(rethaw_steps_of "$into" <"$tmp/road.json")"
  [[ "$(freeze_fact .beside)" == none ]] || echo "   ├─ 🌙 another crew of this name is at $(freeze_fact .beside), on $(freeze_fact '.beside_branch // "no branch" | ltrimstr("refs/heads/")'). this is the one nearest to live"

  if [[ -z "$steps" ]]; then
    # each of its seats is up, so what a freeze wrote of it is done with
    [[ "$into" == live && "$ARG_MODE" == apply && "$(rethaw_fact '.seats | length')" -gt 0 ]] && rethaw_record_del
    [[ "$into" == live && "$(rethaw_fact '.seats | length')" -eq 0 ]] && { echo "   └─ it is at warm, and there is no crew to boot: no record of one, and no conversation a human typed in"; return 0; }
    echo "   └─ it is at $tier already: naught to do"
    return 0
  fi
  [[ "$ARG_MODE" == plan ]] && { rethaw_render_plan "$into" "$steps"; return 0; }

  # what a cut freeze left of its old dir goes ahead of the new one
  [[ "$tier" != cold ]] || grove_backup_frozen_cold_finish "$CREW_UNIT" || malfunction "what a cut freeze left could not be cleared: $GROVE_BACKUP_FROZEN_WHY"
  [[ "$tier" == deep ]] || echo "   ├─ from: $tier$([[ "$(rethaw_fact .of)" != null ]] && printf ', %s' "$(rethaw_since_said)")"
  while IFS= read -r step; do
    [[ "$step" == boot ]] && { rethaw_let_go_say; rethaw_others_say; }
    "rethaw_step_$step"
    rc=$?
    [[ "$rc" -eq 0 ]] && continue
    rethaw_stopped "$rc" "$again"
  done <<<"$steps"
  [[ "$steps" == *boot* ]] || rethaw_let_go_say
  rethaw_end_say "$into" "$steps"
}

# .what = end the verb where a step stopped: at what tier the crew is, and that the same line goes on from there
rethaw_stopped() { # <rc> <the same line>
  local why="$FREEZE_WHY" tier
  local -a fix=("${FREEZE_FIX[@]}")
  freeze_facts_set && tier="$(freeze_fact .tier)" && freeze_tombstone_of_facts || tier="${tier:-a tier that could not be read}"
  # a torn pack is as torn at the next try, so its fix alone leads back
  [[ "${GROVE_BACKUP_FROZEN_TORN:-0}" -eq 1 ]] && fix=("it is at $tier" "${fix[@]}") || fix+=("it is at $tier. the same line goes on from there: $2")
  freeze_stop "$1" "$why" "${fix[@]}"
  freeze_refuse "$1"
}

# .what = the last line: where it is, and the way on
rethaw_end_say() { # <into> <steps>
  [[ "$1" == warm ]] && { echo "   └─ warm. to call its crew back: $GIT_TREE_AT rhx git.tree.rethaw --name $ARG_NAME --mode apply"; return 0; }
  rethaw_record_del
  [[ "$(rethaw_fact 'any(.seats[]; .ran)')" == true ]] && { echo "   └─ live"; return 0; }
  echo "   └─ warm: there is no clone of it to boot"
}

# .what = the record of its freeze, once it is back: the next freeze writes its own
rethaw_record_del() {
  local gd
  gd="$(grove_backup_git "$CREW_PATH" rev-parse --absolute-git-dir 2>/dev/null)" && rm -f -- "$gd/$GROVE_BACKUP_FROZEN_RECORD_NAME"
}

# .what = the words of the call, judged, then the walk back up
rethaw_main() {
  if [[ " $* " == *" help "* || " $* " == *" --help "* || " $* " == *" -h "* ]]; then help; return 0; fi
  verb_args_set git.tree.rethaw "name into mode" "$@"
  [[ "${#ARG_WORDS[@]}" -eq 0 ]] || constraint "unknown word '${ARG_WORDS[0]}'" "see: rhx git.tree.rethaw --help"
  [[ -n "$ARG_NAME" ]] || constraint "--name <tree> is required" "to see each frozen crew: $GIT_TREE_AT rhx git.tree.freeze get" "see: rhx git.tree.rethaw --help"
  ARG_INTO="${ARG_INTO:-live}"
  [[ "$ARG_INTO" == live || "$ARG_INTO" == warm ]] || constraint "--into takes live or warm, got '$ARG_INTO'" "to put a crew down: rhx git.tree.freeze --help"
  freeze_engine_load grove_backup_frozen_cold=grove.backup.frozen.acts.sh grove_backup_frozen_laid=grove.backup.frozen.back.sh
  rethaw_name
}

# run only when executed — a play sources this file and calls rethaw_main itself
if [[ "${BASH_SOURCE[0]}" == "$0" ]]; then
  rethaw_main "$@"
  exit $?
fi
