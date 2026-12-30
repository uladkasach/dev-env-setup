#!/usr/bin/env bash
######################################################################
# .what = one lock per crew, so two acts on one crew never run at once
#
# .who takes it: callers alone, around the whole of their act: the pass per subject, the restore per
#   subject, the backfill per subject, and each verb. one step of the engine takes one too: the lay of a
#   repo's absent clone, since each tree of that repo may ask for it at the same moment
#   (grove_backup_lay_clone_base), always after its caller's own
#
# .why per crew, never per box: a pass runs for an hour or more, and a verb on one crew has no reason to
#   wait for all the others
#
# 🛑 .why no one ever removes a lock's file: a file removed while one process has it lets a second make
#   it afresh, and both would then have "the" lock. so the files sit beside the marks, one per crew, empty
#   but for who took it last
#
# 🛑 .why each child keeps the lock's descriptor: a ctrl-c of a verb can leave its install, its `git clone`,
#   or its `tar` at work. the lock ends with the last of them, so a rerun waits, and the two never meet.
#   what a verb starts on purpose, to outlive it, is run by grove_backup_crew_lock_free_run
######################################################################

# how long a verb waits for another act on its crew to end, before it names who has it
GROVE_BACKUP_CREW_LOCK_WAIT_SECS=300

# the locks this process has, by descriptor
GROVE_BACKUP_CREW_LOCK_FDS=()

# .what = where the lock files sit: beside the marks. a box with no engine has no such dir, and no pass
#   to meet, so a restore there keeps them under the seat's own cache
grove_backup_crew_lock_dir() {
  local state
  state="$(grove_backup_state_dir)"
  [[ -d "$state" ]] && { printf '%s/locks' "$state"; return 0; }
  printf '%s/.cache/grove-backup/locks' "$HOME"
}

# .what = who took a lock last, as a human reads it: "git.tree.rethaw, pid 4211, since 2026-12-27T09:12Z"
# .why a pid that is gone is said so: what it began still has the lock, and that is what to look for
grove_backup_crew_lock_who() { # <lock file>
  local verb pid at gone=""
  IFS=$'\t' read -r verb pid at <"$1" 2>/dev/null
  [[ "$pid" =~ ^[0-9]+$ && "$at" =~ ^[0-9]+$ ]] || { printf 'an act that just began'; return 0; }
  [[ -d "/proc/$pid" ]] || gone=" (it ended, and what it started has not)"
  printf '%s, pid %s%s, since %s' "$verb" "$pid" "$gone" "$(grove_backup_iso "$at")"
}

######################################################################
# .what = take one crew's lock, for as long as this process or any child of it lives
# usage: grove_backup_crew_lock_set <subject> <verb> <secs to wait, 0 = none>
#   sets GROVE_BACKUP_CREW_LOCK_FD, for grove_backup_crew_lock_del
# rc: 0 taken · 1 another act has it, GROVE_BACKUP_CREW_LOCK_WHO names it · 2 the file could not be
#   opened, GROVE_BACKUP_CREW_LOCK_WHY names why
# .why a tree and its conversation share one: they are two halves of one crew
######################################################################
grove_backup_crew_lock_set() {
  local subject="${1%/actors}" verb="$2" secs="$3" dir file fd
  GROVE_BACKUP_CREW_LOCK_FD="" GROVE_BACKUP_CREW_LOCK_WHO="" GROVE_BACKUP_CREW_LOCK_WHY=""
  dir="$(grove_backup_crew_lock_dir)"
  file="$dir/$(grove_backup_mark_id "$subject").lock"
  # opened to append, so a second taker never blanks the line of who has it
  if ! { mkdir -p -- "$dir" && exec {fd}>>"$file"; } 2>/dev/null; then
    GROVE_BACKUP_CREW_LOCK_WHY="its lock could not be opened at $file"
    return 2
  fi
  if ! flock -w "$secs" "$fd"; then
    GROVE_BACKUP_CREW_LOCK_WHO="$(grove_backup_crew_lock_who "$file")"
    exec {fd}>&-
    return 1
  fi
  printf '%s\t%s\t%s\n' "$verb" "$BASHPID" "$(grove_backup_now)" >"$file"
  GROVE_BACKUP_CREW_LOCK_FD="$fd"
  GROVE_BACKUP_CREW_LOCK_FDS+=("$fd")
}

# .what = let one lock go
# .why it closes, and never unlocks: a child still at work has the same lock, and an unlock here would
#   take it from that child too
grove_backup_crew_lock_del() { # <descriptor>
  local fd="$1" other
  local -a left=()
  [[ -n "$fd" ]] || return 0
  exec {fd}>&-
  for other in "${GROVE_BACKUP_CREW_LOCK_FDS[@]}"; do [[ "$other" == "$1" ]] || left+=("$other"); done
  GROVE_BACKUP_CREW_LOCK_FDS=("${left[@]}")
}

# .what = run a command that has none of this process's crew locks: one that leaves a process behind on
#   purpose, such as the tmux server a rethaw starts
grove_backup_crew_lock_free_run() {
  ( local fd; for fd in "${GROVE_BACKUP_CREW_LOCK_FDS[@]}"; do exec {fd}>&-; done; "$@" )
}
