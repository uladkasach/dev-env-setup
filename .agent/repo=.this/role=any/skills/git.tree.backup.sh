#!/usr/bin/env bash
######################################################################
# .what = back up one crew now: its contribution and its conversation, ahead of the timer's next pass
#
# usage:
#   rhx git.tree.backup --name svc-quotes.feat-x                  # plan: the days of its last copies
#   rhx git.tree.backup --name svc-quotes.feat-x --mode apply     # put it
#
# .why the step is the pass's own (grove_backup_unit_step): a copy made by hand and one the timer makes
#   are the same file at the same key, so neither is second-best at a restore
#
# guarantee:
#   - reads the crew's dir; changes no file in it, and ends no clone
#   - takes the crew's lock: a pass at work on it is awaited, never doubled
#   - exit 0 = put, or unchanged since its last copy · 1 = a fault, named · 2 = constraint
######################################################################
set -uo pipefail

# .what = what `--help` prints
help() {
  echo "git.tree.backup — back up one crew now, ahead of the timer's next pass"
  echo ""
  echo "usage:"
  echo "  rhx git.tree.backup --name <tree> [--mode plan|apply]"
  echo ""
  echo "options:"
  echo "  --name <tree>        the crew, by its tree's name; <org>/<tree> where two orgs have one"
  echo "  --mode plan|apply    plan names the days of its last copies, and puts naught (default)"
  echo ""
  echo "run it on the crew's grove, as the seat that owns the work:"
  echo "  cd ~/git/more/dev-env-setup && rhx git.tree.backup --name svc-quotes.feat-x --mode apply"
}

# shellcheck source=git.tree.operations.sh
source "$(dirname "$(realpath "${BASH_SOURCE[0]}")")/git.tree.operations.sh" || {
  echo "💥 MalfunctionError: could not load git.tree.operations.sh beside this skill" >&2; exit 1; }

# .what = the day of the newest copy of one half, or that there is none
backup_day_said() { # <latest file> <unit>
  local day
  day="$(grove_backup_key_day "$(grove_backup_units_latest_field "$1" "$2" key)")"
  printf '%s' "${day:-none yet}"
}

# .what = the days of a crew's last copies, a half that it has not left out
backup_days_said() { # <latest file> <kind> <path> <unit>
  [[ "$2" == orphan ]] && { backup_day_said "$1" "$4"; return 0; }
  printf 'contribution %s' "$(backup_day_said "$1" "$4")"
  [[ "$2" == packed && -f "$3/conversation.tar.gz" ]] || grove_backup_tree_has_conversation "$3" || return 0
  printf ' · conversation %s' "$(backup_day_said "$1" "$4/actors")"
}

# .what = where the crew sits now: its dir, or the two files a freeze made of it. sets CREW_KIND and CREW_PATH
backup_crew_now() { # <scratch>
  local now
  [[ "$CREW_KIND" == worktree || "$CREW_KIND" == packed ]] || return 0
  now="$(grove_backup_frozen_now "$CREW_KIND" "$CREW_PATH" "$CREW_UNIT" "$1")"
  [[ "$now" == deep* ]] && constraint "it is in the camp backup whole, frozen, so it needs no daily copy" "to call it back: $GIT_TREE_AT rhx git.tree.rethaw --name $ARG_NAME --mode apply"
  [[ -n "$now" ]] || constraint "it is laid in part here: a restore of it was cut" "run that restore again, then this"
  CREW_KIND="${now%%$'\t'*}" CREW_PATH="${now#*$'\t'}"
}

# .what = the restore line that lays this crew back from its newest copy
backup_way_back() { # <kind> <unit>
  local org at="--from $GROVE_BACKUP_GROVE"
  org="$(grove_backup_unit_field "$2" org)"
  [[ "$1" == orphan ]] && { printf 'rhx git.tree.backup.restore %s --orphan %s/%s' "$at" "$org" "$(grove_backup_unit_field "$2" orphan)"; return 0; }
  printf 'rhx git.tree.backup.restore %s --of %s/%s --tree %s' "$at" "$org" "$(grove_backup_unit_field "$2" repo)" "$(grove_backup_unit_field "$2" tree)"
}

# .what = end a verb whose cause the engine named, with the exit that cause earns
backup_cause_refuse() {
  local whole="the crew is as it was: a backup only reads it"
  grove_backup_cause_is_transient && malfunction "$GROVE_BACKUP_CAUSE" "$whole" "$GROVE_BACKUP_FIX" "once it answers, run this again"
  constraint "$GROVE_BACKUP_CAUSE" "$whole" "$GROVE_BACKUP_FIX"
}

# .what = end a verb whose step failed: each cause it named, a full disk or a name no pack lays as a ✋
backup_failed() { # <failures file>
  local -a whys=()
  mapfile -t whys < <(jq -r '.why' "$1")
  [[ "$(jq -rs 'all(.kind == "disk" or .kind == "name")' "$1")" == true ]] \
    && constraint "it could not be backed up: ${whys[0]:-no cause named}" "${whys[@]:1}"
  malfunction "it could not be backed up: ${whys[0]:-no cause named}" "${whys[@]:1}" "run it again; the timer's next pass tries it too"
}

# .what = the words of the call, judged, then the backup of one crew
backup_main() {
  local tmp index rc again
  if [[ " $* " == *" help "* || " $* " == *" --help "* || " $* " == *" -h "* ]]; then help; return 0; fi
  verb_args_set git.tree.backup "name mode" "$@"
  [[ "${#ARG_WORDS[@]}" -eq 0 ]] || constraint "unknown argument '${ARG_WORDS[0]}'" "see: rhx git.tree.backup --help"
  [[ -n "$ARG_NAME" ]] || constraint "--name <tree> is required" "see: rhx git.tree.backup --help"

  engine_load
  crew_find "$ARG_NAME"
  again="$GIT_TREE_AT rhx git.tree.backup --name $ARG_NAME --mode apply"

  echo "🗄️ git.tree.backup --name $ARG_NAME$([[ "$ARG_MODE" == apply ]] && echo ' --mode apply')"
  VERB_HEADER_OPEN=1
  grove_backup_run_begin || malfunction "no scratch dir could be made under $(grove_backup_state_dir)" "read its disk and its permissions, then run this again"
  trap grove_backup_run_end EXIT
  tmp="$GROVE_BACKUP_RUN_TMP" index="$GROVE_BACKUP_RUN_TMP/index"
  grove_backup_reach_check yes || backup_cause_refuse
  echo "   ├─ $(verb_on_line)"
  grove_backup_index_set "$index" || backup_cause_refuse
  grove_backup_units_latest <"$index" >"$tmp/latest"

  if [[ "$ARG_MODE" == plan ]]; then
    backup_crew_now "$tmp"
    echo "   ├─ last copy: $(backup_days_said "$tmp/latest" "$CREW_KIND" "$CREW_PATH" "$CREW_UNIT")"
    echo "   └─ to put it now: $again"
    return 0
  fi

  grove_backup_prefix_ask "$(grove_backup_state_dir)" "$index" || backup_cause_refuse
  crew_lock_or_refuse "$CREW_UNIT" git.tree.backup
  backup_crew_now "$tmp"
  # a pass puts a heavy one once a day at most; one asked for by name goes up as it is now
  GROVE_BACKUP_DAILY_PAST_BYTES=4611686018427387904
  grove_backup_unit_step "$CREW_KIND" "$CREW_PATH" "$CREW_UNIT" "$tmp" "$index" >"$tmp/said" 2>&1
  rc=$?
  [[ "$rc" -eq 3 ]] && { grove_backup_cause_denied; backup_cause_refuse; }
  [[ "$rc" -eq 2 ]] && backup_failed "$tmp/failures.json"

  [[ "$rc" -eq 0 ]] && echo "   ├─ put: $GROVE_BACKUP_STEP_SAID"
  [[ "$rc" -eq 1 ]] && echo "   ├─ unchanged since its last copy: $(backup_days_said "$tmp/latest" "$CREW_KIND" "$CREW_PATH" "$CREW_UNIT")"
  [[ "$GROVE_BACKUP_ORIGIN_UNCHECKED" -gt 0 ]] && echo "   ├─ 🌙 origin did not answer, so it is packed against what this box last saw of it"
  echo "   └─ way back: $GIT_TREE_AT $(backup_way_back "$CREW_KIND" "$CREW_UNIT")"
}

# run only when executed — a play sources this file and calls backup_main itself
if [[ "${BASH_SOURCE[0]}" == "$0" ]]; then
  # the real verb labels what it puts, as the pass does; a play swaps the seams and opts out
  export GROVE_BACKUP_RETENTION=1
  backup_main "$@"
  exit $?
fi
