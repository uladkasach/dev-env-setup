#!/usr/bin/env bash
######################################################################
# .what = restore a dead grove's work onto this box, from its backup
#
# usage:
#   rhx git.tree.backup.restore --from grove-1 --of ahbode/svc-quotes --tree svc-quotes         # a clone
#   rhx git.tree.backup.restore --from grove-1 --of ahbode/svc-quotes --tree svc-quotes.feat-x  # a worktree
#   rhx git.tree.backup.restore --from grove-1 --home .claude                                   # a home dir
#   rhx git.tree.backup.restore --from grove-1 --orphan ahbode/svc-quotes.feat-y               # a dropped worktree's files
#   rhx git.tree.backup.restore --from grove-1 --of ahbode/svc-quotes --setaside <name>         # a set-aside tree
#   rhx git.tree.backup.restore --from grove-1 --all                    # every unit of this seat
#   rhx git.tree.backup.restore --from grove-1 --of … --tree … --into ~/aside/x   # lay it aside, whole
#
# 🛑 .why `--of` and never `--repo`
#   rhachet injects `--repo <registry>` into every skill it runs, so a skill
#   flag named `--repo` reads the registry slug as a repo name
#   (`git.grove.provision.test` measured it 2026-08-31, and took `--of`)
#
# .each tree restores from its OWN unit, alone
#   a tree's unit carries the commits origin lacks, its checkout, its changed and
#   untracked files, and its transcripts. the rest is origin's: the restore clones
#   origin, adds the subject's commits, checks out its HEAD with its index, and lays
#   its files. a worktree with no clone on this box gets the clone first, from origin
#
# 🛑 .it never overwrites
#   - a present clone GRAFTS: the subject's branches and stash are added, fast-forward
#     only; a diverged one lands beside the live one as `<grove>/<branch>`, named,
#     and never forced. the live checkout is left as it stands
#   - a present worktree is kept as it stands: `--all` reruns pass over it
#   - a home dir, an orphan, and a set-aside lay each absent file and keep each
#     present one, named
#
# 🛑 .what it never lays
#   `~/.rhachet/keyrack/`: it is sealed to the dead grove's own key, which died
#   with it. the plaintext credentials never left the dead grove at all
#
# .why one seat at a time: a unit carries the seat that wrote it (`user=`), and
#   a restore writes only the caller's own home
#
# guarantee:
#   - one restore per seat at a time (a lock), so two racers never both see a
#     target as absent
#   - `--all` is a resume: a tree already here is kept, and the rest land
#   - a unit in DEEP_ARCHIVE is thawed and named, never failed raw; the same
#     command resumes it once the thaw reads
#   - two streams, split by WHAT refused: a refusal of the CALL (its args, its
#     reach, its lock) goes to stderr and no unit runs; each UNIT's verdict, a
#     refusal included, is a line of the run's tree on stdout, beside its peers
#   - a frozen crew is never laid in its place: `--all` passes it by and counts it,
#     and `git.tree.rethaw` calls it back
#   - exit 0 = each unit landed, grafted, was kept, or was passed by; one named
#     alone may await a thaw · 1 = a unit failed at run time (named) ·
#     2 = constraint (bad args, no reach, no such unit, a present target), or a
#     run of `--all` that left a unit behind: refused, or it awaits a thaw
######################################################################
set -uo pipefail

help() {
  echo "git.tree.backup.restore — restore a dead grove's work onto this box"
  echo ""
  echo "usage:"
  echo "  rhx git.tree.backup.restore --from <grove> --of <org/repo> --tree <dir> [--into <dir>]"
  echo "  rhx git.tree.backup.restore --from <grove> --home <.claude|.rhachet>   [--into <dir>]"
  echo "  rhx git.tree.backup.restore --from <grove> --orphan <org>/<dir>        [--into <dir>]"
  echo "  rhx git.tree.backup.restore --from <grove> --of <org/repo> --setaside <name> [--into <dir>]"
  echo "  rhx git.tree.backup.restore --from <grove> --all"
  echo ""
  echo "options:"
  echo "  --from <grove>     the grove whose backup to read (required)"
  echo "  --of <org/repo>    with --tree: one clone (--tree <repo>) or one worktree (--tree <dir>)"
  echo "                     with --setaside: one tree a clone set aside, laid at ~/git/<org>/_setaside/<repo>/"
  echo "  --orphan <o>/<d>   one worktree dir git had dropped, laid back at ~/git/<org>/_worktrees/<dir>"
  echo "  --home <dir>       one home dir"
  echo "  --all              every subject of this seat; a tree already here is kept"
  echo "  --into <dir>       lay the subject at <dir> as a clone of its own, rather than in ~/git"
  echo "  --day <YYYY-MM-DD> lay ONE subject as it was on that day: its newest snapshot at or before it (not with --all)"
  echo ""
  echo "it never overwrites: a present clone grafts, a home dir keeps each present file."
  echo "a frozen crew is passed by: rhx git.tree.rethaw calls it back. to read a copy of one, name its"
  echo "freeze as the day: --day <YYYY-MM-DDTHHMMSSZ> --into <dir>"
  echo "see what a grove left first:  rhx git.tree.backup.get --from <grove> --list"
  echo "on a grove, run it as the seat that owns the work, from this repo's checkout:"
  echo "  cd ~/git/more/dev-env-setup && rhx git.tree.backup.restore --from <grove> --all"
}

# the root is four dirs above this skill, never `git rev-parse`: a grove's checkout
#   is pushed with no .git, so git finds no repo there (see git.tree.backup.get)
REPO_ROOT="$(cd "$(dirname "$(realpath "${BASH_SOURCE[0]}")")/../../../.." && pwd)"
# shellcheck source=git.tree.operations.sh
source "$(dirname "$(realpath "${BASH_SOURCE[0]}")")/git.tree.operations.sh" || {
  echo "💥 MalfunctionError: could not load git.tree.operations.sh beside this skill" >&2; exit 1; }
# a play that sources this file drives one step by hand, so it has the engine from here on
[[ "${BASH_SOURCE[0]}" == "$0" ]] || engine_load "$REPO_ROOT"

# .what = print the lines one unit gathered, as its branches, through the one sink
lines_flush() {
  local i j glyph trunk last
  for i in "${!LAY_LINES[@]}"; do
    [[ "${LAY_LINES[$i]}" == "   "* ]] && continue
    # the last PARENT closes the tree, whatever children follow it
    last=1
    for (( j = i + 1; j < ${#LAY_LINES[@]}; j++ )); do
      [[ "${LAY_LINES[$j]}" != "   "* ]] && { last=0; break; }
    done
    glyph="├─"; trunk="│  "
    [[ "$last" -eq 1 ]] && { glyph="└─"; trunk="   "; }
    echo "   │  $glyph ${LAY_LINES[$i]}"
    for (( j = i + 1; j < ${#LAY_LINES[@]}; j++ )); do
      [[ "${LAY_LINES[$j]}" == "   "* ]] || break
      echo "   │  $trunk${LAY_LINES[$j]#   }"
    done
  done | verb_sink
  LAY_LINES=()
}

# .what = put each line said since the <first>th under the one ahead of it, as its branches
# .why from the last one up: a line is the last branch where no other comes after it
lines_nest() { # <first>
  local i last=1
  for (( i = ${#LAY_LINES[@]} - 1; i >= $1; i-- )); do
    [[ "${LAY_LINES[$i]}" == "   "* ]] && { LAY_LINES[$i]="   $([[ "$last" -eq 1 ]] && echo '   ' || echo '│  ')${LAY_LINES[$i]#   }"; continue; }
    LAY_LINES[$i]="   $([[ "$last" -eq 1 ]] && echo '└─' || echo '├─') ${LAY_LINES[$i]}"
    last=0
  done
}

# .what = the tally word for a unit's rc; any rc outside the vocabulary is a failure
restore_outcome_of_rc() {
  case "$1" in
    "$UNIT_LANDED") echo landed ;;
    "$UNIT_KEPT") echo kept ;;
    "$UNIT_THAWS") echo waits ;;
    "$UNIT_REFUSED") echo refused ;;
    *) echo failed ;;
  esac
}

######################################################################
# .what = the unit id one named restore asks for, from its flags
# .why  a transformer, so the flag-to-id map reads in one place, each form an early return
######################################################################
restore_unit_of_args() {
  [[ -n "$HOME_ARG" ]] && { printf 'user=%s/home=%s' "$ME" "$HOME_ARG"; return 0; }
  [[ -n "$ORPHAN" ]] && { printf 'user=%s/org=%s/orphan=%s' "$ME" "${ORPHAN%%/*}" "${ORPHAN#*/}"; return 0; }
  [[ -n "$SETASIDE" ]] && { printf 'user=%s/org=%s/repo=%s/setaside=%s' "$ME" "${OF%%/*}" "${OF#*/}" "$SETASIDE"; return 0; }
  printf 'user=%s/org=%s/repo=%s/tree=%s' "$ME" "${OF%%/*}" "${OF#*/}" "$TREE"
}

######################################################################
# .what = refuse a named unit that --from does not hold for this seat
# .why  run in the caller's shell, so its exit 2 ends the restore. a unit another
#   seat holds is named with that seat; else the units this seat does hold are listed
######################################################################
restore_unit_assert_held() {
  local unit="$1" other
  awk -F'\t' -v u="$unit" '$1 == u { found = 1 } END { exit !found }' "$LAY_WORK/latest" && return 0
  other="$(awk -F'\t' -v rest="${unit#user=*/}" '{ r = $1; sub(/^user=[^\/]*\//, "", r) } r == rest { print $1 }' "$LAY_WORK/latest" | head -n 1)"
  [[ -n "$other" ]] && constraint "that subject belongs to seat $(grove_backup_unit_field "$other" user), not $ME" \
    "a restore writes only its own seat's home; become that seat and rerun (from ground: sudo -iu $(grove_backup_unit_field "$other" user))"
  echo "✋ ConstraintError: no backup of ${unit#user=*/} under grove=$LAY_FROM" >&2
  # a peer reads the bound alone: a subject never copied is out of reach, so naught here proves none exists [i013]
  [[ "$GROVE_BACKUP_OLD_LANE_UNREAD" -eq 1 ]] \
    && echo "   ├─ 🌙 this box reads $LAY_FROM's $GROVE_BACKUP_BOUND_INSIDE/ alone; a snapshot $LAY_FROM never copied is out of reach, so wait for $LAY_FROM's next pass, or ask ahbode/infrastructure to move it" >&2
  echo "   └─ the subjects this seat has there" >&2
  # each unit a child branch under its label, the last one closed; none held reads as such
  awk -F'\t' -v me="user=$ME/" '
    index($1, me) == 1 { sub(/^user=[^\/]*\//, "", $1); u[n++] = $1 }
    END {
      if (n == 0) { print "      └─ (none)"; exit }
      for (i = 0; i < n; i++) print "      " (i == n - 1 ? "└─ " : "├─ ") u[i]
    }' "$LAY_WORK/latest" >&2
  exit 2
}

######################################################################
# which object each half of a subject lays from
#
# a tree is two files, its contribution and its conversation, each put on the days it changed. so each
#   half is read on its own: the newest, or with --day, the newest at or before that day
#
# .the files under LAY_WORK: `keys` each listed object · `newest` each subject's latest, a tree's
#   conversation on a line of its own · `chained` each subject that has a chain, and the day it began ·
#   `latest` what a human may name: `newest`, less each conversation that lays with its tree, plus each
#   subject whose only copy is a chain, its key empty
######################################################################
restore_lists_set() {
  grove_backup_units_latest <"$LAY_WORK/keys" >"$LAY_WORK/newest"
  awk -F'\t' -v bound="$GROVE_BACKUP_BOUND_INSIDE/" '
    { k = $1; if (k !~ /\/chain=[^\/]+\/seg=/) next
      sub(/^grove=[^\/]*\//, "", k)
      if (index(k, bound) == 1) k = substr(k, length(bound) + 1); else if (k ~ /^bound=/) next
      d = k; sub(/^.*\/chain=/, "", d); sub(/\/chain=.*$/, "", k); d = substr(d, 1, 10)
      if (!seen[k, d]++) print k "\t" d }' "$LAY_WORK/keys" >"$LAY_WORK/chained"
  {
    cat "$LAY_WORK/newest"
    awk -F'\t' 'NR == FNR { has[$1] = 1; next } !($1 in has) && !seen[$1]++ { print $1 "\t\t\t" }' "$LAY_WORK/newest" "$LAY_WORK/chained"
  } | grove_backup_units_less_beside | sort -t$'\t' -k1,1 >"$LAY_WORK/latest"
}

# .what = the object this run reads for one subject, or empty
restore_key_of() {
  grove_backup_freeze_is_valid "$DAY" && { restore_frozen_key_of "$1"; return; }
  [[ -n "$DAY" ]] && { grove_backup_snapshot_key_by "$1" "$DAY" <"$LAY_WORK/keys"; return; }
  grove_backup_units_latest_field "$LAY_WORK/newest" "$1" key
}

# .what = the same, of the freeze --day names: a crew's two files sit side by side there; empty where it has none
restore_frozen_key_of() {
  local file=contribution key
  [[ "$1" == */actors ]] && file=conversation
  key="$(grove_backup_frozen_key "$LAY_FROM" "${1%/actors}" "$DAY" "$file.tar.gz")"
  awk -F'\t' -v k="$key" '$1 == k { print k; exit }' "$LAY_WORK/keys"
}

# .what = the times --day takes for one crew: each of its freezes whose record is up, the newest first
restore_freezes_said() { # <subject>
  local said
  said="$(awk -F'\t' -v lead="$(grove_backup_frozen_key "$LAY_FROM" "${1%/actors}" "" "")" '
    BEGIN { sub(/\/*$/, "", lead) } index($1, lead) == 1 && $1 ~ /\/crew\.json$/ { k = substr($1, length(lead) + 1); sub(/\/crew\.json$/, "", k); print k }' "$LAY_WORK/keys" \
    | sort -r | tr -dc '0-9TZ\n-' | paste -sd' ' | sed 's/ / · /g')"
  printf '%s' "${said:-none, for it was never put into the backup by a freeze}"
}

# .what = does the bucket have a chain of <subject> begun by the day asked for, and past <day>, the day of
#   its newest whole file? rc 0 = yes
# usage: restore_has_chain <subject> [<day of its whole file>]
restore_has_chain() {
  awk -F'\t' -v s="$1" -v past="${2:-}" -v d="${DAY:-9999-12-31}" '$1 == s && $2 <= d && $2 > past { f = 1; exit } END { exit !f }' "$LAY_WORK/chained"
}

# .what = refuse a subject whose copy is a chain: the shape no restore reads
restore_refuse_chain() {
  grove_backup_lay_say "✋ ConstraintError: $1 is backed up as a chain, a shape this restore does not read; naught of it is laid"
  grove_backup_lay_say "   └─ on $LAY_FROM, make each chain one whole file, of its last day, then rerun: rhx git.grove.backup.backfill --what chains --mode apply"
  return "$UNIT_REFUSED"
}

# .what = did a conversation ride beside the tree unpacked at <dir>? rc 0 = yes
# .why each version is asked its own way: v4 names it `conversation`; v3 named it `chain`, and one that
#   says naught owes it, since an unknown is never read as "none"; v2 has its conversations inside it
restore_conversation_is_owed() {
  local meta="$1/.grove-backup/meta.json"
  [[ -n "$1" && -f "$meta" ]] || return 1
  jq -e '(.version == 4 and .conversation == true) or (.version == 3 and .chain != false)' "$meta" >/dev/null 2>&1
}

######################################################################
# .what = after a tree lays, lay its conversation; rc = the outcome of the two together
# usage: restore_conversation_of <tree unit> <the tree's own outcome>
# .why the worse of the two is the outcome: a tree with no conversation did not come back whole, and
#   a thaw that is under way is laid by the rerun, which finds the tree already here
######################################################################
restore_conversation_of() {
  local talk="$1/actors" tree_rc="$2" key owed=0 rc first
  restore_conversation_is_owed "$UNIT_DIR" && owed=1
  key="$(restore_key_of "$talk")"
  if [[ -n "$key" ]]; then
    # the tree's own unpack is spent, and a conversation may be as large
    [[ -n "$UNIT_DIR" ]] && grove_backup_scratch_clear "$UNIT_DIR"
    grove_backup_lay_say "its conversation · $(grove_backup_key_day "$key")"
    first="${#LAY_LINES[@]}"
    grove_backup_lay_files "$talk" "$key" "$(grove_backup_key_class_get "$key" "$LAY_WORK/keys")"
    rc=$?
    lines_nest "$first"
    [[ "$rc" -eq "$UNIT_LANDED" || "$rc" -eq "$UNIT_KEPT" ]] && return "$tree_rc"
    return "$rc"
  fi
  restore_has_chain "$talk" && { restore_refuse_chain "its conversation"; return; }
  [[ "$owed" -eq 0 ]] && return "$tree_rc"
  if [[ -n "$DAY" ]]; then
    grove_backup_lay_say "✋ ConstraintError: its conversation has no snapshot on or before $DAY; the tree laid without it"
    grove_backup_lay_say "   └─ see the days it has: rhx git.tree.backup.get --from $LAY_FROM --list"
    return "$UNIT_REFUSED"
  fi
  grove_backup_lay_say "💥 MalfunctionError: its conversation is in no backup; the tree laid without it"
  return 1
}

######################################################################
# the ask — its shape, read from the parsed flags (LAY_FROM LAY_ALL OF TREE SETASIDE ORPHAN HOME_ARG LAY_INTO)
######################################################################

# .what = the command this run answers, as the tree header prints it
restore_ask_render() {
  local ask="--from $LAY_FROM"
  [[ "$LAY_ALL" -eq 1 ]] && ask="$ask --all"
  [[ -n "$SETASIDE" ]] && ask="$ask --of $OF --setaside $SETASIDE"
  [[ -n "$TREE" ]] && ask="$ask --of $OF --tree $TREE"
  [[ -n "$ORPHAN" ]] && ask="$ask --orphan $ORPHAN"
  [[ -n "$HOME_ARG" ]] && ask="$ask --home $HOME_ARG"
  [[ -n "$DAY" ]] && ask="$ask --day $DAY"
  [[ -n "$LAY_INTO" ]] && ask="$ask --into $LAY_INTO"
  printf '%s' "$ask"
}

# .what = how many restore forms the flags name; exactly one is a valid ask
restore_ask_forms() {
  local forms=0
  [[ "$LAY_ALL" -eq 1 ]] && forms=$((forms + 1))
  [[ -n "$OF$TREE$SETASIDE" ]] && forms=$((forms + 1))
  [[ -n "$HOME_ARG" ]] && forms=$((forms + 1))
  [[ -n "$ORPHAN" ]] && forms=$((forms + 1))
  printf '%s' "$forms"
}

# .what = is <value> one `<org>/<name>` pair, no more and no less?
restore_is_org_pair() { [[ "$1" == */* && "$1" != */*/* ]]; }

# .what = does --of name one repo, with exactly one of --tree or --setaside beside it?
restore_of_is_valid() {
  restore_is_org_pair "$OF" || return 1
  [[ -n "$TREE" && -z "$SETASIDE" ]] && return 0
  [[ -z "$TREE" && -n "$SETASIDE" ]]
}

# .what = refuse a run whose bucket cannot be read, with the exit its cause earns
restore_reach_refuse() {
  if grove_backup_cause_is_transient; then
    echo "💥 MalfunctionError: cannot reach the backup bucket · $GROVE_BACKUP_CAUSE" >&2
    echo "   └─ $GROVE_BACKUP_FIX" >&2
    exit 1
  fi
  constraint "cannot reach the backup bucket · $GROVE_BACKUP_CAUSE" "$GROVE_BACKUP_FIX"
}

######################################################################
# lay one subject by its shape, a tree with its conversation; echo naught, return its outcome
######################################################################
restore_unit_dispatch() {
  local unit="$1" key="$2" class="$3" rc

  # a pass never writes such a key, so naught of it is laid: a box other than $LAY_FROM put it
  grove_backup_unit_is_valid "$unit" || {
    grove_backup_lay_unit_refuse_foreign "its id is outside every shape a backup writes"
    return $?
  }

  case "$(grove_backup_unit_kind "$unit")" in
    clone)    grove_backup_lay_clone "$unit" "$key" "$class"; rc=$? ;;
    worktree) grove_backup_lay_worktree "$unit" "$key" "$class"; rc=$? ;;
    *)
      # its newest copy is a chain: an older whole file of it would lay old conversations as the newest
      restore_has_chain "$unit" "$(grove_backup_key_day "$key")" && { restore_refuse_chain "this subject"; return; }
      grove_backup_lay_files "$unit" "$key" "$class"
      return ;;
  esac
  [[ "$rc" -eq "$UNIT_LANDED" || "$rc" -eq "$UNIT_KEPT" ]] || return "$rc"
  restore_conversation_of "$unit" "$rc"
}

# .what = the same, under the crew's own lock; one another act has is refused by name, and the rest go on
# .why a lay aside takes none: it writes a dir no other act knows of
restore_unit_dispatch_alone() {
  local rc lock
  [[ -n "$LAY_INTO" ]] && { restore_unit_dispatch "$@"; return; }
  crew_lock_await "$1" git.tree.backup.restore "   │  ├─ "
  case $? in
    1) grove_backup_lay_say "✋ ConstraintError: another act is on this crew: $GROVE_BACKUP_CREW_LOCK_WHO"
       grove_backup_lay_say "   └─ once it ends, run this again: what is here by then is kept"
       return "$UNIT_REFUSED" ;;
    2) grove_backup_lay_say "💥 MalfunctionError: $GROVE_BACKUP_CREW_LOCK_WHY"; return 1 ;;
  esac
  lock="$GROVE_BACKUP_CREW_LOCK_FD"
  grove_backup_lay_admits "$1" "$LAY_WORK/frozen" "$DAY"
  rc=$?
  if [[ "$rc" -ne 0 ]]; then
    grove_backup_crew_lock_del "$lock"
    restore_refuse_frozen "$1" "$rc"
    return
  fi
  restore_unit_dispatch "$@"
  rc=$?
  grove_backup_crew_lock_del "$lock"
  return "$rc"
}

######################################################################
# a frozen crew, and the daily copies it left: `rhx git.tree.rethaw` calls it back whole, with its sessions,
#   and a daily copy laid in its place would stand in its way
######################################################################

# .what = the list a frozen crew is looked for in: the one of --from, and what this grove called back of it
# .why this grove's own too: it may write its own address alone, so a call back of the old one's crew is noted there
restore_frozen_list_set() {
  local own
  own="$(grove_backup_lay_this_grove)"
  cp -- "$LAY_WORK/keys" "$LAY_WORK/frozen"
  # a box with no name of its own has called none back
  [[ "$own" =~ $GROVE_BACKUP_SLUG_PATTERN && "$own" != "$LAY_FROM" ]] && grep -qF '/freeze=' "$LAY_WORK/keys" || return 0
  grove_backup_s3_list "grove=$own/$GROVE_BACKUP_BOUND_INSIDE/" "$LAY_WORK/own" && grep -F '/freeze=' "$LAY_WORK/own" >>"$LAY_WORK/frozen"
  return 0
}

restore_rethaw_line() { printf '%s rhx git.tree.rethaw --name %s --mode apply' "$GIT_TREE_AT" "$(grove_backup_unit_field "$1" tree)"; }
restore_newer_line() { # <unit> <day>
  printf '%s rhx git.tree.backup.restore --from %s --of %s/%s --tree %s --day %s' "$GIT_TREE_AT" "$LAY_FROM" "$(grove_backup_unit_field "$1" org)" "$(grove_backup_unit_field "$1" repo)" "$(grove_backup_unit_field "$1" tree)" "$2"
}

# .what = refuse one frozen crew: with its call back, and with the newer tree's line where one wore its name
restore_refuse_frozen() { # <unit> <rc of the ask>
  local unit="${1%/actors}"
  if [[ "$2" -eq 2 ]]; then
    grove_backup_lay_say "✋ ConstraintError: a frozen crew and a newer tree have this name, so neither is laid"
    grove_backup_lay_say "   ├─ the newer tree: $(restore_newer_line "$unit" "$GROVE_BACKUP_LAY_NEWER_DAY")"
    grove_backup_lay_say "   └─ the crew:       $(restore_rethaw_line "$unit")"
    return "$UNIT_REFUSED"
  fi
  grove_backup_lay_say "✋ ConstraintError: this crew is frozen, and a daily copy is not all of it"
  grove_backup_lay_say "   ├─ to call it back whole: $(restore_rethaw_line "$unit")"
  grove_backup_lay_say "   └─ to read a copy of it:  the same command, with --into <dir>"
  return "$UNIT_REFUSED"
}

######################################################################
# main
######################################################################
restore_main() {
  local ask="$*"
  # in main, never at source time: a play that sources this file calls main with its own args
  if [[ " $* " == *" help "* || " $* " == *" --help "* || " $* " == *" -h "* ]]; then help; return 0; fi
  engine_load "$REPO_ROOT"
  # a run prints only the lines it gathered: a caller that sourced this file and drove one step
  #   by hand may have left lines behind, and the first unit would print them as its own
  LAY_LINES=()
  LAY_FROM="" LAY_ALL=0 OF="" TREE="" HOME_ARG="" LAY_INTO="" ORPHAN="" SETASIDE="" DAY=""
  while [[ $# -gt 0 ]]; do
    # a value flag with no value refuses: `shift 2` past the last arg shifts naught,
    # so the loop would read the same flag forever
    [[ "$1" =~ ^--(from|of|tree|home|orphan|setaside|into|day|skill|repo|role)$ && $# -lt 2 ]] \
      && constraint "$1 needs a value" "see: rhx git.tree.backup.restore --help"
    case "$1" in
      --from) LAY_FROM="${2:-}"; shift 2 ;;
      --all)  LAY_ALL=1; shift ;;
      --of)   OF="${2:-}"; shift 2 ;;
      --tree) TREE="${2:-}"; shift 2 ;;
      --home) HOME_ARG="${2:-}"; shift 2 ;;
      --orphan)   ORPHAN="${2:-}"; shift 2 ;;
      --setaside) SETASIDE="${2:-}"; shift 2 ;;
      --into) LAY_INTO="${2:-}"; shift 2 ;;
      --day)  DAY="${2:-}"; shift 2 ;;
      # rhachet injects these three into every skill it runs
      --skill|--repo|--role) shift 2 ;;
      --) shift ;;
      *) constraint "unknown argument '$1'" "see: rhx git.tree.backup.restore --help" ;;
    esac
  done
  # the shape of the ask
  [[ -n "$LAY_FROM" ]] || constraint "--from <grove> is required" "see what each grove left: rhx git.tree.backup.get --list"
  [[ "$LAY_FROM" =~ $GROVE_BACKUP_SLUG_PATTERN ]] || constraint "'$LAY_FROM' is not a grove slug" "list the groves: rhx git.tree.backup.get --list"
  [[ "$(restore_ask_forms)" -eq 1 ]] || constraint "name exactly one of: --all · --of <org/repo> --tree <dir> · --of <org/repo> --setaside <name> · --orphan <org>/<dir> · --home <dir>" "see: rhx git.tree.backup.restore --help"
  [[ -z "$OF$TREE$SETASIDE" ]] || restore_of_is_valid \
    || constraint "--of takes <org/repo>, with one of --tree or --setaside beside it" "e.g.: --of ahbode/svc-quotes --tree svc-quotes"
  [[ -z "$ORPHAN" ]] || restore_is_org_pair "$ORPHAN" \
    || constraint "--orphan takes <org>/<dir>" "e.g.: --orphan ahbode/svc-quotes.feat-x"
  [[ -z "$HOME_ARG" ]] || grove_backup_home_is_in_scope "$HOME_ARG" \
    || constraint "--home takes one of the backed-up home dirs: .claude · .rhachet" "a clone or worktree takes --of and --tree"
  [[ "$LAY_ALL" -eq 1 && -n "$LAY_INTO" ]] && constraint "--into lays ONE subject aside; it does not combine with --all" "drop --into, or name one subject in place of --all"
  # a day names ONE subject's snapshot, in place of its newest: over --all it reads no subject
  if [[ -n "$DAY" ]]; then
    [[ "$LAY_ALL" -eq 1 ]] && constraint "--day names one subject's snapshot; it does not combine with --all" "name one subject in place of --all"
    grove_backup_freeze_is_valid "$DAY" && [[ -z "$LAY_INTO" || -z "$TREE" ]] \
      && constraint "a frozen copy is laid aside alone: it takes --of, --tree, and --into" "to call the crew back in its place: rhx git.tree.rethaw --name ${TREE:-<tree>} --mode apply"
    grove_backup_freeze_is_valid "$DAY" || { [[ "$DAY" =~ ^[0-9]{4}-[0-9]{2}-[0-9]{2}$ ]] && date -u -d "$DAY" +%F >/dev/null 2>&1; } \
      || constraint "--day takes a day as YYYY-MM-DD" "e.g.: --day 2026-12-10; see the days a subject has: rhx git.tree.backup.get --from $LAY_FROM --list"
  fi
  if [[ -n "$LAY_INTO" ]]; then LAY_INTO="$(realpath -m "$LAY_INTO")"; fi
  ask="$(restore_ask_render)"

  ME="$(id -un)"
  # a proof lays one subject aside under the seat its keeper is keyed by, as the admin run owns no such seat;
  #   only a lay into a scratch dir may name it, as that lay writes no seat's home. every other restore
  #   keeps the caller's own seat, and the seat refusal below stands
  if [[ -n "${GROVE_BACKUP_RESTORE_SEAT:-}" ]]; then
    [[ -n "$LAY_INTO" && "$LAY_ALL" -ne 1 ]] \
      || constraint "GROVE_BACKUP_RESTORE_SEAT names a seat for a proof lay, which takes --into with one subject" \
           "unset it, or name --into <dir> beside one subject"
    [[ "$GROVE_BACKUP_RESTORE_SEAT" =~ ^[a-z_][a-z0-9_-]*$ ]] \
      || constraint "GROVE_BACKUP_RESTORE_SEAT takes a plain seat name, got '$GROVE_BACKUP_RESTORE_SEAT'" "unset it to restore as $ME"
    ME="$GROVE_BACKUP_RESTORE_SEAT"
  fi

  # one restore per seat
  mkdir -p "$HOME/.cache/grove-backup"
  exec 8>"$HOME/.cache/grove-backup/restore.lock"
  flock -n 8 || constraint "a restore is active on this seat" "let it finish, then rerun this one"

  # the disk — a restore never fills the disk it lays onto; each unit asks again, of its own size
  grove_backup_disk_fits "$HOME" 0 \
    || constraint "no room to lay a restore: $GROVE_BACKUP_DISK_WHY" "free space on the disk that holds $HOME, then rerun"

  # the reach — a restore that cannot read lays naught
  grove_backup_reach_check no || restore_reach_refuse

  # an unmade scratch dir would root every path below at /, so it halts here
  LAY_WORK="$(mktemp -d "$HOME/.cache/grove-backup/restore.XXXXXX")" && [[ -d "$LAY_WORK" ]] || {
    echo "💥 MalfunctionError: could not make a scratch dir under $HOME/.cache/grove-backup" >&2
    echo "   └─ check its disk and permissions: df -h \"$HOME\"" >&2
    exit 1; }
  # a unit may hold a dir that denies its owner write: the clear lifts that first, and names a survivor
  trap 'grove_backup_scratch_clear "$LAY_WORK"' EXIT

  local rc
  # both lanes, merged: the bound first, the old address for a snapshot not yet copied [i010]
  grove_backup_s3_list_grove "$LAY_FROM" "$LAY_WORK/keys"
  rc=$?
  [[ "$rc" -eq 3 ]] && { grove_backup_cause_denied; restore_reach_refuse; }
  [[ "$rc" -eq 0 ]] || { GROVE_BACKUP_CAUSE="the list failed"; GROVE_BACKUP_FIX="$GROVE_BACKUP_AWS_ERR"; restore_reach_refuse; }
  # an empty bound, its old lane out of this box's reach: a peer that never moved, never "no backups" [i013]
  if [[ ! -s "$LAY_WORK/keys" && "$GROVE_BACKUP_OLD_LANE_UNREAD" -eq 1 ]]; then
    echo "✋ ConstraintError: grove=$LAY_FROM has no subject under $GROVE_BACKUP_BOUND_INSIDE/" >&2
    echo "   ├─ this box reads $LAY_FROM's $GROVE_BACKUP_BOUND_INSIDE/ alone; $LAY_FROM has not run a pass since the release" >&2
    echo "   ├─ if $LAY_FROM is alive: wait for its next pass (every 3 hours), then rerun" >&2
    echo "   └─ if $LAY_FROM is gone: its snapshots sit at the old address, which only $LAY_FROM's own seat or the admin tier can read; ask ahbode/infrastructure to move them under $GROVE_BACKUP_BOUND_INSIDE/" >&2
    exit 2
  fi
  [[ -s "$LAY_WORK/keys" ]] || constraint "no backups under grove=$LAY_FROM" "list the groves the bucket has: rhx git.tree.backup.get --list"

  local key class
  restore_lists_set

  # the targets, in lay order (grove_backup_unit_rank): a worktree finds its clone laid
  local -a targets=()
  local unit
  if [[ "$LAY_ALL" -eq 1 ]]; then
    mapfile -t targets < <(grove_backup_units_in_lay_order "$LAY_WORK/latest" "$ME")
    if [[ "${#targets[@]}" -eq 0 ]]; then
      constraint "grove=$LAY_FROM has no subject of seat $ME" \
        "a restore writes only its own seat's home; it holds $(cut -f1 "$LAY_WORK/latest" | sed 's#/.*##; s#^user=##' | sort -u | paste -sd, | sed 's#,#, #g'), so become that seat and rerun (from ground: sudo -iu <seat>)"
    fi
  fi

  # one named unit: its id from the flags, then held under --from or refused
  if [[ "$LAY_ALL" -ne 1 ]]; then
    unit="$(restore_unit_of_args)"
    grove_backup_unit_is_valid "$unit" \
      || constraint "that names no subject a backup writes: each name is plain, never . or .., never _worktrees or _setaside" \
           "see what $LAY_FROM holds: rhx git.tree.backup.get --from $LAY_FROM --list"
    # a tree whose contribution never landed is named by its tree, and its conversation is what there is
    awk -F'\t' -v u="$unit/actors" '$1 == u { f = 1; exit } END { exit !f }' "$LAY_WORK/latest" && unit="$unit/actors"
    grove_backup_freeze_is_valid "$DAY" && [[ -z "$(restore_key_of "$unit")" ]] \
      && constraint "no freeze of this crew has that time: $DAY" "it has: $(restore_freezes_said "$unit")"
    grove_backup_freeze_is_valid "$DAY" || restore_unit_assert_held "$unit"
    targets=("$unit")
  fi

  # each unit; one that fails does not stop the rest
  echo "🐢 lets carry $LAY_FROM's work home..."
  echo ""
  echo "🗄️ git.tree.backup.restore $ask"
  VERB_HEADER_OPEN=1
  local day outcome frozen=0
  local -a beside=()
  local -A tally=([landed]=0 [kept]=0 [waits]=0 [refused]=0 [failed]=0)
  restore_frozen_list_set
  for unit in "${targets[@]}"; do
    # of a whole grove, a frozen crew is passed by and counted: hundreds of them would bury the rest
    if [[ "$LAY_ALL" -eq 1 ]]; then
      grove_backup_lay_admits "$unit" "$LAY_WORK/frozen"
      case $? in
        1) frozen=$((frozen + 1)); continue ;;
        2) beside+=("${unit%/actors}"$'\t'"$GROVE_BACKUP_LAY_NEWER_DAY"); tally[refused]=$(( tally[refused] + 1 )); continue ;;
      esac
    fi
    key="$(restore_key_of "$unit")"
    [[ -n "$key" ]] || restore_has_chain "$unit" || constraint "no snapshot of this subject on or before $DAY" \
      "see the days it has: rhx git.tree.backup.get --from $LAY_FROM --list; a day past its window may return by: rhx git.tree.backup.recover"
    class="$(grove_backup_key_class_get "$key" "$LAY_WORK/keys")"
    day="$(grove_backup_key_day "$key")"
    UNIT_DIR=""
    # printed from a key any box may have written, so a byte outside a key's charset prints as `?`
    [[ -n "$key" ]] && echo "   ├─ $(grove_backup_unit_without_seat "$unit" | tr -c '[:alnum:]._@+=/-' '?') · ${day//[^0-9TZ-]/?} · ${class//[^A-Z_]/?}"
    [[ -z "$key" ]] && echo "   ├─ $(grove_backup_unit_without_seat "$unit" | tr -c '[:alnum:]._@+=/-' '?')"
    # a snapshot read from the old lane says so, and who else can read it [i010]
    [[ -n "$key" ]] && ! grove_backup_key_is_in_bound "$key" \
      && grove_backup_lay_say "🌙 from the old address: $LAY_FROM has not yet copied this snapshot into $GROVE_BACKUP_BOUND_INSIDE/; only $LAY_FROM's own seat or the admin tier can read it"
    restore_unit_dispatch_alone "$unit" "$key" "$class"
    rc=$?
    lines_flush
    grove_backup_scratch_clear "$LAY_WORK"/unit.* "$LAY_WORK/obj.tar.gz"
    outcome="$(restore_outcome_of_rc "$rc")"
    tally[$outcome]=$(( tally[$outcome] + 1 ))
  done

  [[ "$frozen" -gt 0 ]] && echo "   ├─ $(grove_backup_plural "$frozen" "frozen crew") passed by · which: $GIT_TREE_AT rhx git.tree.freeze get"
  for unit in "${beside[@]}"; do
    IFS=$'\t' read -r unit day <<<"$unit"
    echo "   ├─ ✋ a frozen crew and a newer tree have one name, so neither is laid: $(grove_backup_unit_field "$unit" tree)"
    echo "   │  ├─ the newer tree: $(restore_newer_line "$unit" "$day")"
    echo "   │  └─ the crew:       $(restore_rethaw_line "$unit")"
  done
  local tally_line="$(grove_backup_plural "$(( ${#targets[@]} - frozen ))" subject) · ${tally[landed]} restored · ${tally[kept]} already here · ${tally[waits]} await a thaw · ${tally[refused]} refused · ${tally[failed]} failed"
  if [[ "$GROVE_BACKUP_OLD_LANE_UNREAD" -eq 1 ]]; then
    # a peer reads the bound alone: it cannot count what it cannot list, so it names the edge [i013]
    echo "   ├─ $tally_line"
    echo "   └─ 🌙 this box reads $LAY_FROM's $GROVE_BACKUP_BOUND_INSIDE/ alone; a snapshot $LAY_FROM never copied is out of reach, and only $LAY_FROM's own seat or the admin tier can see whether one exists"
  fi
  [[ "$GROVE_BACKUP_OLD_LANE_UNREAD" -ne 1 ]] && echo "   └─ $tally_line"
  [[ "${tally[failed]}" -gt 0 ]] && return 1
  [[ "${tally[refused]}" -gt 0 ]] && return 2
  # a run of a whole grove that left a tree behind is not done, and is run again once the thaw ends
  [[ "$LAY_ALL" -eq 1 && "${tally[waits]}" -gt 0 ]] && return 2
  return 0
}

# run only when executed — a play sources this file and calls restore_main itself
if [[ "${BASH_SOURCE[0]}" == "$0" ]]; then
  restore_main "$@"
  exit $?
fi