#!/usr/bin/env bash
######################################################################
# .what = a frozen crew, on its way back: ask what would stop it, fetch it from the bucket, and lay it where it was
#
# .why apart from the acts of a freeze (grove.backup.frozen.acts.sh, which this file leans on): a freeze never
#   lays a crew, and each file is read on its own
#
# 🛑 the one order of a call back (blueprint, "the rethaw is one road from every tier")
#   fetch → `packed/` is whole → lay → its record, then the mark off → the word to the bucket → `packed/` goes
#   the packed copy goes only once the crew is a whole dir again, so a run cut anywhere leaves one whole copy
#
# .why SOURCED, never run: it declares, and acts on naught until a verb asks. each act takes the crew's lock
#   as given: its caller has it
#
# each act: rc 0 · 1 = a fault · 2 = a constraint, and GROVE_BACKUP_FROZEN_WHY says what, GROVE_BACKUP_FROZEN_FIX
#   the way out, a line each
######################################################################

######################################################################
# what could stop it, asked before a byte comes down
######################################################################

######################################################################
# .what = can each file of a freeze be read from the bucket now?
# usage: grove_backup_frozen_readable_ask <unit> <grove> <freeze> <record> <list of the bucket>
# .why it never asks for the thaw itself: the grant lets no grove thaw its own archive (S8), and the admin's line
#   is what a human needs
######################################################################
grove_backup_frozen_readable_ask() {
  local unit="$1" grove="$2" freeze="$3" record="$4" index="$5" half key class since
  for half in contribution conversation; do
    [[ "$(jq -r --arg h "$half" '.files[$h] != null' "$record")" == true ]] || continue
    key="$(grove_backup_frozen_key "$grove" "$unit" "$freeze" "$half.tar.gz")"
    class="$(grove_backup_key_class_get "$key" "$index")"
    [[ -n "$class" ]] || { grove_backup_frozen_stop 1 "its $half.tar.gz is not in the backup, though its record names it" "$(grove_backup_frozen_aside_said "$unit" "$grove")" "what is there: $GROVE_BACKUP_FROZEN_AT rhx git.tree.backup.get --from $grove --list"; return; }
    grove_backup_object_readable_of "$key" "$class" "$GROVE_BACKUP_RUN_TMP/head"
    case $? in
      0) ;;
      3) grove_backup_frozen_s3_stop 3; return ;;
      4) since="$(cat "$(grove_backup_lay_thaw_record "$key")" 2>/dev/null)"
         grove_backup_frozen_stop 2 "its files sit in the slow archive, and their thaw is under way" "it reads 12 to 48 hours after it was asked${since:+, $(grove_backup_age $(( $(grove_backup_now) - since ))) ago}. then run this again"
         return ;;
      5) grove_backup_frozen_stop 2 "its files sit in the slow archive ($class), and no grove may thaw them" "at the admin tier: rhx git.grove.backup.thaw --grove $grove --key '$key'" "it reads 12 to 48 hours after that. then run this again"
         return ;;
      *) grove_backup_frozen_s3_stop 1; return ;;
    esac
  done
  return 0
}

# .what = the way on from a freeze whose own copy is no good: its last daily one, laid aside, so naught is over it
grove_backup_frozen_aside_said() { # <unit> <grove>
  printf 'its last daily copy, less its .temp, can be laid aside: %s --into ~/aside/%s' "$(grove_backup_frozen_daily_line "$1" "$2")" "$(grove_backup_unit_field "$1" tree)"
}

######################################################################
# .what = is there room for a crew: its two files where they are yet to come, what they unpack to, twice for the
#   lay, and its packages
# usage: grove_backup_frozen_back_room_ask <record> <its files are yet to come: true|false>
######################################################################
grove_backup_frozen_back_room_ask() {
  local need avail short home
  home="$(grove_backup_seat_home)"
  need="$(jq -r --argjson fetch "$2" '((if $fetch then ([.files[] | .bytes // 0] | add) else 0 end) + 2 * .bytes.laid + .bytes.modules) / 1024 | ceil' "$1")"
  grove_backup_disk_fits "$home" "$need" && return 0
  avail="$(df -Pk "$home" 2>/dev/null | awk 'NR == 2 { print $4 }')"
  short=$(( need + GROVE_BACKUP_DISK_FLOOR_KB - ${avail:-0} ))
  grove_backup_frozen_stop 2 "too little room for its files and its install, by $(grove_backup_bytes_human $(( short * 1024 )))"
}

######################################################################
# from deep: down to `packed/`, on this grove
######################################################################

######################################################################
# .what = both files of a freeze, and its record, from the bucket into `packed/`, each checked first
# usage: grove_backup_frozen_fetch <unit> <grove> <freeze> <its record, as it came from the bucket>
# .why `put-begun` ahead of the first byte: from here on the bucket has this freeze, and only that file says so
#   once the crew reads as cold
######################################################################
grove_backup_frozen_fetch() {
  local unit="$1" grove="$2" freeze="$3" record="$4" dir half rc want
  dir="$(grove_backup_frozen_dir_of "$unit")"
  (umask 077; mkdir -p -- "$dir") && : >"$dir/put-begun" && grove_backup_scratch_clear "$dir/trash" "$dir/packed.new" && (umask 077; mkdir -- "$dir/packed.new") \
    || { grove_backup_frozen_stop 1 "no dir could be made at $dir"; return; }
  for half in contribution conversation; do
    want="$(jq -r --arg h "$half" '.files[$h].sha256 // ""' "$record")"
    [[ -n "$want" ]] || continue
    grove_backup_s3_get "$(grove_backup_frozen_key "$grove" "$unit" "$freeze" "$half.tar.gz")" "$dir/packed.new/$half.tar.gz"
    rc=$?
    [[ "$rc" -eq 0 ]] || { grove_backup_frozen_fetch_undo "$unit"; grove_backup_frozen_s3_stop "$rc"; return; }
    [[ "$(sha256sum <"$dir/packed.new/$half.tar.gz" | cut -c1-64)" == "$want" ]] && continue
    grove_backup_frozen_fetch_undo "$unit"
    GROVE_BACKUP_FROZEN_TORN=1
    grove_backup_frozen_stop 1 "what came down is not the file its record names: $half.tar.gz" "naught of it was laid. run this again; if it says so again, the copy in the backup is torn" "$(grove_backup_frozen_aside_said "$unit" "$grove")"
    return
  done
  cp -- "$record" "$dir/packed.new/crew.json" && sync -- "$dir/packed.new"/* "$dir/packed.new" && mv -T -- "$dir/packed.new" "$dir/packed" \
    || { grove_backup_frozen_fetch_undo "$unit"; grove_backup_frozen_stop 1 "what came down could not be put at $dir/packed"; return; }
}

# .what = take back what a fetch put here: the crew is in the bucket whole, as it was
grove_backup_frozen_fetch_undo() { # <unit>
  local dir
  dir="$(grove_backup_frozen_dir_of "$1")"
  grove_backup_scratch_clear "$dir/packed.new" "$dir/packed"
  rm -f -- "$dir/put-begun"
  grove_backup_frozen_dir_prune "$1"
}

######################################################################
# from cold: a dir again
######################################################################

######################################################################
# .what = a crew at cold, laid where it was: its tree, its conversation, and its record; then it is whole
# usage: grove_backup_frozen_laid <unit> [fetched]     fetched = this very run brought it from the bucket
#   leaves LAY_LINES, what the lay has to say, for its caller to print
# .why the mark of a lay in part goes last: a rerun wipes a tree that has it, and never one that does not
# .why the clone beside it is left as it is: its stash, its hooks, and its other branches are its neighbors' now
######################################################################
grove_backup_frozen_laid() {
  local unit="$1" dir path gd rc why half
  local -a fix=()
  local LAY_WORK="$GROVE_BACKUP_RUN_TMP/lay" LAY_FROM LAY_INTO="" LAY_ALL=0 LAY_GIT_MORE=yes LAY_LEAVE=yes LAY_KEEP_MARK=yes UNIT_DIR=""
  dir="$(grove_backup_frozen_dir_of "$unit")"
  path="$(grove_backup_lay_tree_target "$unit")"
  LAY_FROM="$(jq -r '.grove // ""' "$dir/packed/crew.json")"
  LAY_LINES=()
  # a fetch compared both as they came down. a pack that sat on this disk since is compared here
  for half in $([[ "${2:-}" == fetched ]] || jq -r '.files | to_entries[] | select(.value != null) | .key' "$dir/packed/crew.json"); do
    grove_backup_frozen_half_fits "$dir/packed" "$half" "$dir/packed/crew.json" || { grove_backup_frozen_half_stop "$dir/packed" "$half" "$unit" "$GROVE_BACKUP_GROVE"; return; }
  done
  grove_backup_scratch_clear "$LAY_WORK" && mkdir -p "$LAY_WORK" || { grove_backup_frozen_stop 1 "no scratch dir could be made at $LAY_WORK"; return; }
  grove_backup_lay_worktree "$unit" "$dir/packed/contribution.tar.gz" here
  rc=$?
  if [[ "$rc" -eq 0 && -f "$dir/packed/conversation.tar.gz" ]]; then
    grove_backup_scratch_clear "$UNIT_DIR"
    grove_backup_lay_files "$unit/actors" "$dir/packed/conversation.tar.gz" here
    rc=$?
    # each file of it is a kind the pack cuts, so there was none to lay
    [[ "$rc" -eq "$UNIT_KEPT" ]] && rc=0
  fi
  if [[ "$rc" -ne 0 ]]; then
    why="$(printf '%s\n' "${LAY_LINES[@]}" | grep -m 1 -e '^💥' -e '^✋' || printf '%s' "${LAY_LINES[-1]:-no cause was given}")"
    # what the lay says to do about it sits beneath its cause
    mapfile -t fix < <(printf '%s\n' "${LAY_LINES[@]}" | sed -nE '/^(💥|✋)/,$ s/^   └─ //p')
    [[ "$rc" -eq "$UNIT_REFUSED" ]] || rc=1
    # one that came down in this run, with no part of it laid, is in the bucket as it was
    [[ "${2:-}" == fetched ]] && ! grove_backup_frozen_path_is_taken "$path" && { grove_backup_frozen_fetch_undo "$unit"; grove_backup_frozen_stop "$rc" "it could not be laid: ${why#*Error: }" "${fix[@]}"; return; }
    grove_backup_frozen_stop "$rc" "it could not be laid: ${why#*Error: }" "${fix[@]}" "its packed copy is whole, at $dir/packed"
    return
  fi
  # what a clone was at the moment it was frozen is the record's to say: a note of claude's own from then would
  #   seat one that was closed since
  rm -rf -- "$path/$GROVE_BACKUP_CONVERSATION_DIR_REL"/*/brain/.claude/sessions
  gd="$(grove_backup_git "$path" rev-parse --absolute-git-dir 2>/dev/null)" && grove_backup_frozen_record_set "$dir/packed/crew.json" "$gd" \
    || { grove_backup_frozen_stop 1 "its record could not be written into its git dir"; return; }
  grove_backup_scratch_clear "$LAY_WORK"
  grove_backup_lay_unfinished_clear "$path"
}
