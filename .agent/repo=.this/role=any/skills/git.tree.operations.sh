#!/usr/bin/env bash
######################################################################
# .what = what each `git.tree.*` verb here shares: its refusals, its one sink, its arguments, the load of
#   the backup engine, a crew's name, and the wait for a crew's lock
#
# .why SOURCED, never run: it declares, and acts on naught until a verb asks
######################################################################

# .what = the engine this checkout's verbs were written for (grove.backup.sh names its own)
GIT_TREE_ENGINE_NUMBER=2

# where a human runs a verb on a grove; every fix line that names a command starts there
GIT_TREE_AT="cd ~/git/more/dev-env-setup &&"

######################################################################
# the refusals: a refusal after the header closes that tree, as its last `└─`, with its own lines one level
#   in. before the header, it stands alone at column 0
######################################################################
VERB_HEADER_OPEN=0

# .what = a refusal and its lines; `constraint` is for the caller to fix (exit 2), `malfunction` is the box's (exit 1)
# .how  = a line that starts with a tab is one of the line above it, as a step is of the words that ask for it
verb_refuse() { # <what> [<line>…]
  local lead="" pad="   " line next glyph over
  [[ "$VERB_HEADER_OPEN" -eq 1 ]] && { lead="   └─ "; pad="      "; }
  echo "${lead}$1"
  shift
  while [[ $# -gt 0 ]]; do
    line="$1"
    shift
    # is there a line yet to come at the outer level?
    over=0
    for next in "$@"; do [[ "$next" == $'\t'* ]] || over=1; done
    glyph="└─"
    if [[ "$line" == $'\t'* ]]; then
      [[ "${1:-}" == $'\t'* ]] && glyph="├─"
      echo "$pad$([[ "$over" -eq 1 ]] && echo '│' || echo ' ')  $glyph ${line#$'\t'}"
      continue
    fi
    [[ "$over" -eq 1 ]] && glyph="├─"
    echo "$pad$glyph $line"
  done
}
constraint()  { local what="$1"; shift; verb_refuse "✋ ConstraintError: $what" "$@" | verb_sink >&2; exit 2; }
malfunction() { local what="$1"; shift; verb_refuse "💥 MalfunctionError: $what" "$@" | verb_sink >&2; exit 1; }

# 🛑 .why every line passes ONE sink that strips control bytes (C0, DEL, and the utf-8 C1 set, `C2 80` to
#   `C2 9F`, where CSI sits), with tab, newline, and every utf-8 glyph kept: a line may carry text a unit
#   supplied (a path kept, an origin, a branch), and an escape sequence there could forge a ✓ line, move
#   the cursor over a 🌙, or write the clipboard. one sink, so no lane is left raw
verb_sink() { LC_ALL=C tr -d '\000-\010\013-\037\177' | LC_ALL=C sed 's/\xc2[\x80-\x9f]//g'; }

######################################################################
# .what = read a verb's arguments, each verb with the ones it takes, and refuse any other
# usage: verb_args_set "<skill>" "<flags it takes: name mode into idle until-free skip all>" "$@"
#   sets ARG_WORDS (each plain word, such as `set`) · ARG_NAME · ARG_MODE (plan unless named) · ARG_INTO ·
#   ARG_IDLE · ARG_UNTIL_FREE · ARG_SKIP (each one) · ARG_ALL
# .why one reader: a flag one verb misreads and a peer refuses is a surprise a human meets on a crew
######################################################################
verb_args_set() {
  local skill="$1" takes=" $2 " flag see
  shift 2
  see="see: rhx $skill --help"
  ARG_WORDS=() ARG_NAME="" ARG_MODE=plan ARG_INTO="" ARG_IDLE="" ARG_UNTIL_FREE="" ARG_SKIP=() ARG_ALL=0
  while [[ $# -gt 0 ]]; do
    flag="${1#--}"
    # rhachet injects these three into every skill it runs
    [[ "$1" =~ ^--(skill|repo|role)$ && $# -ge 2 ]] && { shift 2; continue; }
    [[ "$1" == -- ]] && { shift; continue; }
    [[ "$1" != -* ]] && { ARG_WORDS+=("$1"); shift; continue; }
    [[ "$1" == --* && "$takes" == *" $flag "* ]] || constraint "unknown argument '$1'" "it takes:$(for flag in $takes; do printf ' --%s' "$flag"; done)" "$see"
    [[ "$flag" == all ]] && { ARG_ALL=1; shift; continue; }
    # a value flag with no value refuses: `shift 2` past the last arg shifts naught, and would loop forever
    [[ $# -ge 2 && "$2" != --* ]] || constraint "$1 needs a value" "$see"
    case "$flag" in
      name) ARG_NAME="$2" ;; mode) ARG_MODE="$2" ;; into) ARG_INTO="$2" ;; idle) ARG_IDLE="$2" ;; until-free) ARG_UNTIL_FREE="$2" ;; skip) ARG_SKIP+=("$2") ;;
    esac
    shift 2
  done
  [[ "$ARG_MODE" == plan || "$ARG_MODE" == apply ]] || constraint "--mode takes plan or apply, got '$ARG_MODE'" "$see"
}

######################################################################
# .what = load the backup engine this box runs, or refuse with the way to get it
# usage: engine_load [<checkout root>]
#   a verb that acts on a live crew names no root: the engine a pass runs and the one a verb runs must be one.
#   the restore and the backfill name theirs, since a box may be restored onto before it has an engine
# .why the installed copy ahead of the checkout's: the pass, its locks, and its marks are the installed one's
# .why its number is read from the file before the file is sourced: an engine that is unlike this checkout
#   may declare what it likes, and naught of it should be loaded
######################################################################
engine_dir() { printf '/usr/local/lib/grove-backup'; }

# .what = load the backup engine this verb runs on, once
engine_load() {
  local root="${1:-}" file number
  # a caller that sourced it already, as a play does, keeps what it has
  declare -F grove_backup_run_begin >/dev/null && return 0
  file="$(engine_dir)/grove.backup.sh"
  if [[ ! -r "$file" ]]; then
    [[ -n "$root" ]] && { engine_source "$root/src/grove.provision/5.devtools/5.27.backup/grove.backup.sh"; return; }
    [[ "${GROVE_ENV_SERVER:-}" == cloud@* || -e /etc/grove/name ]] \
      || constraint "this box is no camp grove, so it has no backup to put a crew into, or call one back from" "run it on the grove the crew is on; to see each grove: rhx git.grove.list"
    constraint "this grove has no backup engine yet" "from ground: $GIT_TREE_AT rhx grove.provision --what 5.27.backup --mode apply"
  fi
  number="$(sed -n 's/^GROVE_BACKUP_ENGINE_NUMBER=\([0-9][0-9]*\)$/\1/p' "$file" | head -n 1)"
  [[ "${number:-0}" -lt "$GIT_TREE_ENGINE_NUMBER" ]] \
    && constraint "the backup engine on this box is older than this checkout: number ${number:-0}, where $GIT_TREE_ENGINE_NUMBER is asked" \
      "from ground: $GIT_TREE_AT rhx grove.provision --what 5.27.backup --mode apply"
  [[ "${number:-0}" -gt "$GIT_TREE_ENGINE_NUMBER" ]] \
    && constraint "this checkout is older than the backup engine on this box: it asks number $GIT_TREE_ENGINE_NUMBER, where $number is here" \
      "push the current dev-env-setup to this seat, then run this again: rhx git.grove.push <grove> --from . --into git/more/dev-env-setup --mode apply"
  engine_source "$file"
}

# .what = source one engine file, or fail loud
engine_source() {
  # shellcheck source=../../../../src/grove.provision/5.devtools/5.27.backup/grove.backup.sh
  source "$1" || malfunction "could not load the backup engine: $1"
}

######################################################################
# .what = each crew of this grove, wherever it sits: one with a dir, one half-laid, one frozen here, and, where a
#   list of the bucket is given, one that is deep there → "kind<TAB>path<TAB>unit" lines, one per path
# usage: crew_walk [<list of the bucket>]
# .why from each place it may sit: a frozen crew has no tree a walk could find, and the verb that calls it
#   back must find it by the same name
# .why a dir with no git goes last: a tool may write a log where a frozen crew had its dir, and that would hide it
######################################################################
crew_walk() {
  local index="${1:-}" home user path unit repo
  # the seat, as the walk of a pass names it
  home="$(grove_backup_seat_home)"; user="${home##*/}"
  {
    grove_backup_units_walk 2>/dev/null | awk -F'\t' -v OFS='\t' '$1 == "clone" || $1 == "worktree" || $1 == "orphan" { print $1, $3, $4 }'
    grove_backup_frozen_walk | sed 's/^/worktree\t/'
    # a lay that was cut: the walk of a pass names it as a gap, and never as a crew
    for path in "$home"/git/*/_worktrees/*"$GROVE_BACKUP_RESTORE_UNFINISHED_SUFFIX"; do
      path="${path%"$GROVE_BACKUP_RESTORE_UNFINISHED_SUFFIX"}"
      [[ -d "$path" ]] && grove_backup_restore_is_unfinished "$path" || continue
      repo="$(grove_backup_worktree_repo "$path")"
      [[ "$repo" == _unlinked ]] && continue
      unit="${path%/_worktrees/*}"
      printf 'worktree\t%s\tuser=%s/org=%s/repo=%s/tree=%s\n' "$path" "$user" "${unit##*/}" "$repo" "${path##*/}"
    done
    [[ -n "$index" ]] && grove_backup_frozen_bucket_walk "$index" | awk -F'\t' -v OFS='\t' -v home="$home" -v me="user=$user/" '
      $5 == "false" && index($1, me) == 1 { split($1, u, "/"); sub(/^org=/, "", u[2]); sub(/^tree=/, "", u[4]); print "worktree", home "/git/" u[2] "/_worktrees/" u[4], $1 }'
  } | awk -F'\t' '$1 == "orphan" { last[++n] = $0; next } !seen[$2]++ { print } END { for (i = 1; i <= n; i++) { split(last[i], l, "\t"); if (!seen[l[2]]++) print last[i] } }'
}

######################################################################
# .what = find one crew by its tree's name
# usage: crew_look <name | org/name> [<list of the bucket>]
#   rc 0, with CREW_KIND · CREW_PATH · CREW_UNIT set · 1 = none or more than one, CREW_HITS names each
# .why a name alone is enough: it is what a human reads in a tab. where two orgs have one, the org goes ahead
#   of it, so no guess picks between two crews
######################################################################
crew_look() {
  local want="$1" kind path unit org tree
  CREW_KIND="" CREW_PATH="" CREW_UNIT="" CREW_HITS=() CREW_NAMES=()
  while IFS=$'\t' read -r kind path unit; do
    org="$(grove_backup_unit_field "$unit" org)"
    tree="${path##*/}"
    CREW_NAMES+=("$tree")
    [[ "$tree" == "$want" || "$org/$tree" == "$want" ]] || continue
    CREW_HITS+=("$org/$tree")
    CREW_KIND="$kind" CREW_PATH="$path" CREW_UNIT="$unit"
  done < <(crew_walk "${2:-}")
  [[ "${#CREW_HITS[@]}" -eq 1 ]]
}

# .what = the same, or refuse: with each org that has one, or with the closest names
crew_find() { # <name | org/name> [<list of the bucket>]
  crew_look "$@" && return 0
  [[ "${#CREW_HITS[@]}" -gt 1 ]] && constraint "${#CREW_HITS[@]} crews are named '$1', each of another org" "name the org too: $(printf '%s\n' "${CREW_HITS[@]}" | paste -sd' ' | sed 's/ / · /g')"
  constraint "no crew is named '$1' on this grove" "$(crew_names_close "$1" "${CREW_NAMES[@]}")"
}

# .what = the up to three names closest to one that was not found: by the longest run of letters they share
#   from the start, then each that has it somewhere within
crew_names_close() { # <name> <each name here…>
  local want="${1##*/}" close
  shift
  close="$(printf '%s\n' "$@" | awk -v w="$want" '
    { n = 0; while (n < length($0) && n < length(w) && substr($0, n + 1, 1) == substr(w, n + 1, 1)) n++
      if (index($0, w)) n += length(w)
      if (n > 2) print n "\t" $0 }' | sort -t$'\t' -k1,1nr -k2,2 | head -n 3 | cut -f2 | paste -sd' ' | sed 's/ / · /g')"
  [[ -n "$close" ]] && { printf 'the closest: %s' "$close"; return 0; }
  printf 'each one here: rhx git.tree.backup.get --list'
}

######################################################################
# .what = take a crew's lock for a verb: at once where it is free, else say who has it and wait
# usage: crew_lock_await <unit> <verb> <lead of the ⏳ line>
# rc: as grove_backup_crew_lock_set · CREW_LOCK_WAITED=1 where it waited: what was read before is old by then
######################################################################
crew_lock_await() {
  local rc
  CREW_LOCK_WAITED=0
  grove_backup_crew_lock_set "$1" "$2" 0
  rc=$?
  [[ "$rc" -eq 1 ]] || return "$rc"
  CREW_LOCK_WAITED=1
  echo "$3⏳ under another act: $GROVE_BACKUP_CREW_LOCK_WHO. waits up to $(( GROVE_BACKUP_CREW_LOCK_WAIT_SECS / 60 ))m"
  grove_backup_crew_lock_set "$1" "$2" "$GROVE_BACKUP_CREW_LOCK_WAIT_SECS"
}

# .what = the same, for a verb of one crew: not taken → the verb ends here, and says who has it
crew_lock_or_refuse() { # <unit> <verb>
  crew_lock_await "$1" "$2" "   ├─ "
  case $? in
    1) constraint "another act is on this crew: $GROVE_BACKUP_CREW_LOCK_WHO" "once it ends, run this again" ;;
    2) malfunction "$GROVE_BACKUP_CREW_LOCK_WHY" ;;
  esac
}

# .what = which box, which seat: the first line of each verb's tree
verb_on_line() {
  printf 'on: %s (%s), as %s' "${GROVE_BACKUP_GROVE:-$(cat "$(grove_backup_name_file)" 2>/dev/null)}" "$(verb_tier_said)" "$(id -un)"
}

# .what = the kind of grove this is: cloud, house, or local
verb_tier_said() { local tier="${GROVE_ENV_SERVER:-cloud@}"; printf '%s' "${tier%%@*}"; }
