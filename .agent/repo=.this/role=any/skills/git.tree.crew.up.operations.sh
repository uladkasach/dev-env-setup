#!/usr/bin/env bash
######################################################################
# .what = a crew that is a dir again, back at work: its packages, its windows, and each clone in the
#   conversation it left
#
# .why apart from git.tree.crew.operations.sh: a freeze reads a crew and ends it, and starts naught
# .why SOURCED, never run: it declares, and acts on naught until a verb asks
######################################################################

# how long an install has, and how long the clones of a crew have to come up, and one to be ready to read
CREW_INSTALL_WAIT_SECS=900
CREW_BOOT_WAIT_SECS=120
CREW_TELL_WAIT_SECS=30

# .what = run what may leave a process behind on purpose, a tmux server or a daemon an install starts: it gets
#   no lock of this run, so none outlives the verb with it
crew_free_run() { ( [[ -n "${GROVE_BACKUP_RUN_FD:-}" ]] && exec {GROVE_BACKUP_RUN_FD}>&-; grove_backup_crew_lock_free_run "$@" ); }

# .what = the ram this box has free, in bytes
crew_ram_free() { awk '/^MemAvailable:/ { print $2 * 1024 }' /proc/meminfo; }

######################################################################
# its packages
######################################################################

######################################################################
# .what = install a crew's packages, by its own lockfile
# usage: crew_modules_set <crew path> <git dir> <scratch dir>
#   rc 0, with CREW_INSTALL_WHY empty, or the error of the first try, where it took the second
#      1 = both failed, CREW_INSTALL_WHY says why; the crew's lockfile is its own, and the install reads unfinished
#   CREW_INSTALL_CHANGED = each file git reads otherwise after it: a repo's own `prepare` may write one
#
# 🛑 .why a second try: a crew frozen in the midst of an edit may not build, or may have a lockfile behind its
#   package.json, and the clone that could mend it is the one asleep. it runs no code of the repo, and may write
#   the lockfile, so the crew's own waits in `install-begun` meanwhile
# .why `install-begun` stays until an install ended well: a cut one leaves a node_modules that looks whole
######################################################################
crew_modules_set() {
  local path="$1" gd="$2" tmp="$3" begun="$2/install-begun" first="" rc
  CREW_INSTALL_CHANGED=()
  crew_install_begun_settle "$path" "$gd" || return 1
  command -v pnpm >/dev/null || { CREW_INSTALL_WHY="pnpm is not on this seat's PATH"; return 1; }
  : >"$begun" || { CREW_INSTALL_WHY="no file could be written into $gd"; return 1; }
  grove_backup_git "$path" status --porcelain -z --no-renames 2>/dev/null | LC_ALL=C sort -z >"$tmp/git.before"

  crew_install_try "$path" "$tmp" --frozen-lockfile
  rc=$?
  if [[ "$rc" -ne 0 ]]; then
    first="$(crew_install_error "$tmp/install.said" "$rc")" first="${first%.}"
    cp -p -- "$path/pnpm-lock.yaml" "$begun.new" && mv -fT -- "$begun.new" "$begun" || { CREW_INSTALL_WHY="$first; and its pnpm-lock.yaml could not be kept aside for a second try"; return 1; }
    crew_install_try "$path" "$tmp" --no-frozen-lockfile --ignore-scripts
    rc=$?
    crew_lockfile_back "$path" "$gd" || return 1
    [[ "$rc" -eq 0 ]] && crew_install_built "$path" "$tmp" && first=""
  fi
  [[ "$rc" -eq 0 ]] || { CREW_INSTALL_WHY="$first"; return 1; }
  rm -f -- "$begun"
  grove_backup_git "$path" status --porcelain -z --no-renames 2>/dev/null | LC_ALL=C sort -z >"$tmp/git.after"
  mapfile -d '' -t CREW_INSTALL_CHANGED < <(LC_ALL=C comm -z -3 "$tmp/git.before" "$tmp/git.after" | sed -z 's/^\t//; s/^...//' | LC_ALL=C sort -zu)
  CREW_INSTALL_WHY="$first"
}

# .what = build the crew, and install once more, whole. rc 1 = it has no build, or one of the two failed
# .why a repo's own install may need what its build makes, and no freeze keeps that: a role repo links its hooks
#   from there, so with no build its clones would run with none of their guards
crew_install_built() { # <crew path> <scratch>
  jq -e '.scripts.build' "$1/package.json" >/dev/null 2>&1 || return 1
  crew_pnpm_run "$1" "$2" run build && crew_install_try "$1" "$2" --frozen-lockfile
}

# .what = one try, bounded; what it said goes to <scratch>/install.said
# .why `timeout` keeps the crew's lock, and what it runs does not: a ctrl-c of the verb leaves the install at
#   work, and a rerun must wait for it; a daemon the install starts must not make one wait for good
crew_install_try() { crew_pnpm_run "$1" "$2" install "${@:3}" --fetch-timeout 60000 --config.confirmModulesPurge=false; } # <crew path> <scratch> <flag>…
crew_pnpm_run() { # <crew path> <scratch> <word>…
  local path="$1" said="$2/install.said"
  shift 2
  (cd -- "$path" && timeout -k 30 "$CREW_INSTALL_WAIT_SECS" bash -c 'for fd in $1; do exec {fd}>&-; done; shift; exec "$@"' _ "${GROVE_BACKUP_CREW_LOCK_FDS[*]} ${GROVE_BACKUP_RUN_FD:-}" \
    pnpm "$@" </dev/null >"$said" 2>&1)
}

# .what = the one line of an install that says why it failed
# .why `error` as a word of its own, or the end of one: a package may have it in its name, as helpful-errors does
crew_install_error() { # <what it said> <its rc>
  [[ "$2" -ne 124 && "$2" -ne 137 ]] || { printf 'it did not end in %sm' "$(( CREW_INSTALL_WAIT_SECS / 60 ))"; return 0; }
  # pnpm pads its error's name with a thin space (e2 80 89), which no trim below takes for one
  LC_ALL=C sed 's/\x1b\[[0-9;?]*[A-Za-z]//g; s/\xe2\x80\x89/ /g' "$1" | LC_ALL=C tr -d '\000-\010\013-\037\177' | awk -v rc="$2" '
    /[^ \t]/ { last = $0 }
    !found && tolower($0) ~ /(^|[^a-z-])[a-z]*error([: ]|$)|err_|elifecycle/ { found = $0 }
    END { s = found != "" ? found : (last != "" ? last : "it ended with " rc); sub(/^[ \t]+/, "", s); print substr(s, 1, 200) }'
}

######################################################################
# its windows and its clones
######################################################################

# .what = the name tmux gives a window of a crew
crew_window_name() { local tree="${1##*/}"; printf '%s/%s' "${tree//[.:]/_}" "$2"; } # <crew path> <role>

# .what = open the duct of one seat, from within the crew's dir. a play swaps in a server of its own
crew_duct_open() { (cd -- "$1" && crew_free_run bash "$FREEZE_DIR/duct.open.sh" --on "duct:///${1##*/}/$2" </dev/null); } # <crew path> <role>

# .what = the time a crew slept, given back to each of its own files, up to now
# usage: crew_clock_shift <crew path> <when it was put down, in secs>
# .why claude deletes each conversation file older than its config says, as the first clone of a seat starts. a
#   crew that slept past it would lose what it came back for. their order stays, since each moves by as much
crew_clock_shift() {
  local slept=$(( $(grove_backup_now) - $2 ))
  [[ "$slept" -gt 0 ]] || return 0
  find "$1/.agent/.actors" -path '*/brain/.claude/*' -type f ! -newermt "@$2" -print0 2>/dev/null \
    | perl -0 -ne 'BEGIN { $by = shift @ARGV; $now = time } chomp; @s = lstat or next; $to = $s[9] + $by; $to = $now if $to > $now; utime $to, $to, $_' "$slept"
}

######################################################################
# .what = the line that opens one conversation, in the window of its seat
# usage: crew_seat_line <crew path> <seat json>
# .why through the role's own enroll, never a bare claude: what a role boots with, a resume does not give back
# .why each word is quoted for the shell of the window, though the record's reader called each one plain
######################################################################
crew_seat_line() {
  local path="$1" seat="$2" session mode word line
  session="$(jq -r '.session // ""' <<<"$seat")" mode="$(jq -r '.mode // ""' <<<"$seat")"
  line="cd -- $(printf '%q' "$path") && rhx enroll claude"
  while IFS= read -r word; do line+=" $(printf '%q' "$word")"; done < <(jq -r '(.enroll // [])[], "--as", "@:\(.role)"' <<<"$seat")
  [[ -n "$session" ]] && line+=" --resume $(printf '%q' "$session")"
  printf '%s --permission-mode %s' "$line" "$(crew_mode_plain "$mode")"
}

# .what = the mode a clone boots in: its own, or the one that asks a human where its own asks none
crew_mode_plain() {
  local mode
  for mode in "${GROVE_BACKUP_FROZEN_MODES[@]}"; do [[ "$1" == "$mode" ]] && { printf '%s' "$mode"; return 0; }; done
  printf 'acceptEdits'
}

######################################################################
# .what = each seat named, up again: its window, and in it the clone it had, in the conversation it left
# usage: crew_seats_up <crew path> <seats: a json list> <out dir>
#   for each seat, <out>/<role>.up or <out>/<role>.why, and for a clone <out>/<role>.clone, a line of crew_seat_clone_get
#   rc 0 = each is up · 1 = one is not
# .why typed all at once, then awaited together: a boot takes a minute, and ten do too
######################################################################
crew_seats_up() {
  local path="$1" seats="$2" out="$3" seat role name began until rc=0
  local -a owed=() left=()
  began="$(date +%s%3N)"
  while IFS= read -r seat; do
    role="$(jq -r .role <<<"$seat")"
    name="$(crew_window_name "$path" "$role")"
    rm -f -- "$out/$role".up "$out/$role".why "$out/$role".clone
    crew_seat_open "$path" "$role" "$name" "$out" || { rc=1; continue; }
    [[ "$(jq -r .ran <<<"$seat")" == true ]] || { : >"$out/$role.up"; continue; }
    crew_tmux send-keys -t "=$name:" -l "$(crew_seat_line "$path" "$seat")" 2>/dev/null && crew_tmux send-keys -t "=$name:" Enter 2>/dev/null \
      || { echo "its window took no line" >"$out/$role.why"; rc=1; continue; }
    owed+=("$seat")
  done < <(jq -c '.[]' <<<"$seats")

  until=$(( SECONDS + CREW_BOOT_WAIT_SECS ))
  while [[ "${#owed[@]}" -gt 0 ]]; do
    left=()
    for seat in "${owed[@]}"; do
      role="$(jq -r .role <<<"$seat")"
      crew_seat_clone_get "$path" "$seat" "$began" >"$out/$role.clone" && { : >"$out/$role.up"; continue; }
      rm -f -- "$out/$role.clone"
      crew_dialog_answer "$(crew_window_name "$path" "$role")"
      left+=("$seat")
    done
    owed=("${left[@]}")
    [[ "${#owed[@]}" -eq 0 || "$SECONDS" -ge "$until" ]] && break
    sleep 0.5
  done
  for seat in "${owed[@]}"; do
    role="$(jq -r .role <<<"$seat")"
    printf 'no clone of it was up within %ss. its window says: %s\n' "$CREW_BOOT_WAIT_SECS" "$(crew_window_said "$(crew_window_name "$path" "$role")")" >"$out/$role.why"
    rc=1
  done
  return "$rc"
}

# .what = a window with a shell at rest in it: a new one, or the one that is there, its line cleared
# .why it waits for the prompt: a shell that is yet to start may drop what is typed ahead of it
crew_seat_open() { # <crew path> <role> <its name to tmux> <out dir>
  local path="$1" role="$2" name="$3" out="$4" n there=false
  crew_tmux has-session -t "=$name" 2>/dev/null && there=true
  [[ "$there" == true ]] && crew_tmux send-keys -t "=$name:" C-c 2>/dev/null
  if [[ "$there" == false ]]; then
    crew_duct_open "$path" "$role" >"$out/open.said" 2>&1 && crew_tmux has-session -t "=$name" 2>/dev/null \
      || { printf 'its window would not open: %s\n' "$(grep -m 1 . "$out/open.said")" >"$out/$role.why"; return 1; }
  fi
  for n in {1..100}; do [[ -n "$(crew_window_said "$name")" ]] && break; sleep 0.1; done
  return 0
}

# .what = the last line a window shows, plain
crew_window_said() { crew_tmux capture-pane -p -t "=$1:" 2>/dev/null | LC_ALL=C tr -d '\000-\010\013-\037\177' | awk '/[^ \t]/ { s = $0 } END { sub(/^[ \t]+/, "", s); print substr(s, 1, 160) }'; }

######################################################################
# .what = the clone of one seat, once it is up → "pid<TAB>start<TAB>session<TAB>record file"; rc 1 = not yet
# usage: crew_seat_clone_get <crew path> <seat json> <ms: it began past this>
# .why by its session where it had one, never by "a clone runs there": one that opened another conversation is not
#   the one that left. where it had none, by its window
######################################################################
crew_seat_clone_get() {
  local path="$1" seat="$2" since="$3" file pid start session name
  name="$(crew_window_name "$path" "$(jq -r .role <<<"$seat")")"
  for file in "$path"/.agent/.actors/*/brain/.claude/sessions/*.json; do
    [[ -f "$file" ]] || continue
    IFS=$'\t' read -r pid start session < <(jq -r --argjson seat "$seat" --argjson since "$since" --arg name "$name" '
      select((.startedAt // 0) >= $since and .entrypoint == "cli")
      | select(if $seat.session != null then .sessionId == $seat.session else ((.tmux // "") | sub(":.*$"; "")) == $name end)
      | [.pid, .procStart, .sessionId] | @tsv' "$file" 2>/dev/null) || continue
    [[ -n "$pid" ]] && crew_clone_is_live "$pid" "$start" "$path" || continue
    printf '%s\t%s\t%s\t%s\n' "$pid" "$start" "$session" "$file"
    return 0
  done
  return 1
}

######################################################################
# .what = answer the one question claude asks of a long conversation after a long break: all of it, as it is
# usage: crew_dialog_answer <window>
# .why never its own first choice: that one goes on from a summary, and the crew would come back without what it
#   knew. by the words of each choice, so another dialog is left for a human to read
######################################################################
crew_dialog_answer() {
  local name="$1" keys key
  keys="$(crew_tmux capture-pane -p -t "=$name:" 2>/dev/null | crew_dialog_keys_of)"
  [[ -n "$keys" ]] || return 0
  for key in $keys; do crew_tmux send-keys -t "=$name:" "$key" 2>/dev/null; sleep 0.05; done
  # one answer, then time for the screen to follow it
  sleep 1
}

# .what = the keys that pick "all of it, as it is", out of a screen; naught where that question is not on it
crew_dialog_keys_of() {
  # each glyph as a choice of its own: this awk reads bytes, and a set of glyphs would match a part of the cursor
  awk '
    { s = $0; gsub(/│|┃|\|/, " ", s); at = (s ~ /❯/); sub(/^.*❯/, "", s); gsub(/^[ \t]+|[ \t]+$/, "", s); n = ""
      if (match(s, /^[0-9]+\. +/)) { n = s; sub(/\..*$/, "", n); s = substr(s, RLENGTH + 1) } }
    s ~ /^(Resume|Resume full session as-is|Resume from summary.*|Start a new conversation|Don.t ask me again)$/ {
      c++; if (at) cur = c
      if (s == "Resume full session as-is" || (s == "Resume" && !want)) { want = c; num = n }
    }
    END {
      if (c < 2 || !want || !cur) exit
      if (num != "") { print num; exit }
      for (i = cur; i < want; i++) print "Down"
      for (i = want; i < cur; i++) print "Up"
      print "Enter" }'
}

######################################################################
# .what = tell one clone what it slept through, once it is ready to read
# usage: crew_clone_tell <crew path> <role> <its line of crew_seat_clone_get> <text file> <words of the text no other has>
#   rc 0 = its own conversation has it · 1 = it does not, so far
# .why judged by its conversation, never by the send: a paste can lose its Enter, and then sits in the box unsent
######################################################################
crew_clone_tell() {
  local path="$1" clone="$3" text="$4" mark="$5" name session file until log n
  name="$(crew_window_name "$path" "$2")"
  IFS=$'\t' read -r _ _ session file <<<"$clone"
  until=$(( SECONDS + CREW_TELL_WAIT_SECS ))
  until [[ "$(jq -r '.status // ""' "$file" 2>/dev/null)" =~ ^(idle|waiting)$ ]]; do [[ "$SECONDS" -lt "$until" ]] || return 1; sleep 0.2; done
  # a buffer of its own: two call-backs at once share one tmux server
  crew_tmux load-buffer -b "grove-rethaw $name" - <"$text" 2>/dev/null && crew_tmux paste-buffer -p -d -b "grove-rethaw $name" -t "=$name:" 2>/dev/null || return 1
  until=$(( SECONDS + CREW_TELL_WAIT_SECS ))
  while [[ "$SECONDS" -lt "$until" ]]; do
    sleep 0.5
    crew_tmux send-keys -t "=$name:" Enter 2>/dev/null
    for n in {1..10}; do
      log="$(crew_conversation_file "${file%/sessions/*}" "$session")"
      [[ -n "$log" ]] && tail -c 200000 -- "$log" | grep -caF -- "$mark" >/dev/null && return 0
      sleep 0.3
    done
  done
  return 1
}
