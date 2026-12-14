#!/usr/bin/env bash
######################################################################
# .what = what the grove backup costs: each recent pass's bytes and time, the units that
#         cost the most, and, on ask, which dirs moved since the last pass
#
# .why
#   - a count alone read as health for weeks while each pass moved ~11 GB: `170 put` said
#     naught about the bytes. this names the bytes, then the dirs that made them
#   - the bare read never walks the box: it reads the pass log the agent keeps
#     (passes.jsonl). the by-dir read walks every unit, so it runs only when asked, at idle
#     priority, and never inside a pass
#
# usage:
#   rhx grove.backup.cost.get                    # the recent passes, and the last pass's heaviest units
#   rhx grove.backup.cost.get --last 24          # more passes
#   rhx grove.backup.cost.get --why              # the dirs that moved since the last pass began
#   rhx grove.backup.cost.get --why --since 2026-12-02T09:00Z
#
# guarantee:
#   - READ-ONLY: it writes no object, and no file but the --why walk's own scratch, removed
#     before it exits
#   - exit 0 = the read completed (a 🌙 decline off a camp grove included) · 2 = constraint
#     (bad args, no pass recorded where one is needed)
######################################################################
set -uo pipefail

cost_help() {
  echo "grove.backup.cost.get — what the grove backup costs, and why"
  echo ""
  echo "usage:"
  echo "  rhx grove.backup.cost.get                           the recent passes, and the last pass's heaviest subjects"
  echo "  rhx grove.backup.cost.get --last <n>                the last <n> passes (default 8, at most $GROVE_BACKUP_PASSES_KEPT)"
  echo "  rhx grove.backup.cost.get --why                     the dirs that moved since the last pass began"
  echo "  rhx grove.backup.cost.get --why --since <iso time>  the dirs that moved since that time"
  echo ""
  echo "options:"
  echo "  --last <n>         how many passes to list"
  echo "  --why              walk each subject for the files that moved: slow, run at idle priority"
  echo "  --since <time>     with --why, the moment to measure from (default: the last pass's start)"
  echo ""
  echo "exit:"
  echo "  0  the read completed"
  echo "  2  a constraint: bad args, or no pass recorded where --why needs one"
  echo ""
  echo "on a grove, run it from this repo's checkout: cd ~/git/more/dev-env-setup"
}

# the root is four dirs above this skill, never `git rev-parse`: a grove's checkout is pushed
#   with no .git (as grove.backup.get explains)
COST_ROOT="$(cd "$(dirname "$(realpath "${BASH_SOURCE[0]}")")/../../../.." && pwd)"
# shellcheck source=../../../../src/grove.provision/5.devtools/5.27.backup/grove.backup.operations.sh
source "$COST_ROOT/src/grove.provision/5.devtools/5.27.backup/grove.backup.operations.sh" || {
  echo "💥 MalfunctionError: could not load grove.backup.operations.sh under $COST_ROOT" >&2; exit 1; }

cost_refuse() {
  echo "✋ ConstraintError: $1" >&2
  echo "   └─ $2" >&2
  exit 2
}

# .what = a duration as a human reads it; under a minute in seconds, since a lean pass takes seconds
cost_secs() {
  local secs="${1%%.*}"
  [[ "$secs" =~ ^[0-9]+$ ]] || secs=0
  [[ "$secs" -lt 60 ]] && { printf '%ds' "$secs"; return; }
  grove_backup_age "$secs"
}

# .what = each stdin line as a branch at <indent>, `└─` on the last (the library's glyph, as
#   grove.backup.get draws); <empty> as the one branch where stdin has no line
# usage: ... | cost_branches <indent> <empty>
cost_branches() {
  local indent="$1" empty="$2" i
  local -a lines=()
  mapfile -t lines
  [[ "${#lines[@]}" -eq 0 ]] && { echo "$indent└─ $empty"; return 0; }
  for i in "${!lines[@]}"; do echo "$indent$(grove_backup_tree_glyph "$i" "${#lines[@]}") ${lines[$i]}"; done
}

# .what = a verdict as its glyph: ✓ for ok, ✗ for each other
cost_verdict_glyph() {
  [[ "$1" == ok ]] && { printf '✓'; return 0; }
  printf '✗'
}

# .what = is <n> a count the pass log can answer? rc 0 = yes: a whole number from 1 to the passes kept
cost_last_is_valid() { [[ "$1" =~ ^[0-9]+$ && "$1" -ge 1 && "$1" -le "$GROVE_BACKUP_PASSES_KEPT" ]]; }

# .what = the sum of `.bytes` of the pass lines on stdin (json lines); `null` for no line
cost_bytes_total() { jq -s '[.[].bytes] | add'; }

# .what = the note a moved dir earns when it rides in a chain: its bytes alone; empty for any other dir
# usage: cost_chain_note <unit without its seat> <top dir>
cost_chain_note() {
  [[ "$2" == "$GROVE_BACKUP_CHAIN_DIR_REL" || "$1" == */home=.claude ]] || return 0
  printf '%s' '  (rides in its chain: the bytes alone)'
}

# .what = does a --since lack the --why it measures? rc 0 = yes
cost_since_lacks_why() { [[ -n "$1" && "$2" -eq 0 ]]; }

# .what = bytes by unit and top dir, from `<bytes>\t<path under the unit>` lines on stdin
#   (`.agent/.actors` and `.agent/.cache` each stand as their own dir)
# usage: ... | cost_sum_by_top_dir <unit without its seat>
cost_sum_by_top_dir() {
  awk -F'\t' -v u="$1" '{
    n = split($2, p, "/"); d = (n > 1 ? p[1] : ".")
    if (d == ".agent" && n > 2) d = p[1] "/" p[2]
    s[u "\t" d] += $1 }
  END { for (k in s) print s[k] "\t" k }'
}

######################################################################
# .what = the recent passes, from the pass log: when, verdict, count, bytes, time
######################################################################
cost_passes() {
  local last="$1" file n total
  file="$(grove_backup_passes_file)"
  if [[ ! -s "$file" ]]; then
    echo "   └─ passes: 🌙 none recorded yet; the agent writes one line per pass to $file"
    return 0
  fi
  n="$(wc -l <"$file")"
  echo "   ├─ passes (the last $(( last < n ? last : n )) of $n kept)"
  tail -n "$last" "$file" | jq -r '"\(.at)\t\(.verdict)\t\(.put)\t\(.skipped)\t\(.bytes)\t\(.secs)"' \
    | while IFS=$'\t' read -r at verdict put skipped bytes secs; do
        echo "$at · $(cost_verdict_glyph "$verdict") · $put put · $skipped skipped · $(grove_backup_bytes_human "$bytes") · $(cost_secs "$secs")"
      done | cost_branches "   │  " "(no pass)"
  total="$(tail -n "$last" "$file" | cost_bytes_total)"
  echo "   ├─ across those passes: $(grove_backup_bytes_human "${total:-0}")"
  echo "   └─ heaviest, the last pass"
  # a pass that put units but named none ran an agent that kept no per-unit sizes; say so,
  #   never "(no unit put)" over a pass that put 172
  local empty="(no subject put)"
  [[ "$(tail -n 1 "$file" | jq -r '(.put // 0) > 0 and ((.heaviest // []) | length) == 0')" == true ]] \
    && empty="(this pass kept no per-subject sizes: its agent predates them; the next pass names them)"
  tail -n 1 "$file" | jq -r '(.heaviest // [])[] |"\(.bytes)\t\(.unit)"' \
    | while IFS=$'\t' read -r bytes unit; do printf '%-9s %s\n' "$(grove_backup_bytes_human "$bytes")" "$(grove_backup_unit_without_seat "$unit")"; done \
    | cost_branches "      " "$empty"
}

# .what = run a command at idle priority where nice and ionice both exist; else run it plain
# .why a box with no ionice must still measure: the walk's end line says which priority it ran at
cost_at_idle() {
  if cost_has_idle; then nice -n 19 ionice -c3 "$@"; else "$@"; fi
}
cost_has_idle() { command -v nice >/dev/null && command -v ionice >/dev/null; }
cost_idle_note() {
  cost_has_idle && echo "at idle priority" || echo "at normal priority (nice or ionice is absent here)"
}

# .what = the walk's subjects: each line a seat, a path, a subject; a gap line names no subject
# .why a half-laid restore or a cut restore mark prints its own line on the walk's stderr; it
#   passes through, so a subject skipped by the walk is named, never read as "naught moved"
cost_walk_subjects() {
  grove_backup_units_walk | awk -F'\t' '$1 != "gap"'
}

# .what = how many distinct subjects a moved-bytes file names (the second field)
cost_count_subjects_moved() {
  cut -f2 "$1" | sort -u | wc -l
}

# .what = the 16 heaviest lines of a moved-bytes file, the first field the bytes, largest first
cost_heaviest_dirs() {
  sort -t$'\t' -k1,1nr "$1" | head -n 16
}

######################################################################
# .what = the dirs that moved since <epoch>: for each unit, the bytes of each file changed
#   since, summed by the unit's top dir (`.agent/.actors` and `.agent/.cache` apart)
# .why the question a heavy pass raises is WHICH dir moved; a tree unit repacks whole when any
#   file under it moves, so a top dir with a few bytes moved can still cost a whole repack
######################################################################
cost_why() {
  local since="$1" t0 walk n=0
  t0="$(date -u +%s)"
  echo "   ├─ since: $(grove_backup_iso "$since")"
  walk="$(mktemp)" || { echo "💥 MalfunctionError: mktemp failed, so the walk could not be kept (check TMPDIR and the disk)" >&2; return 1; }
  cost_walk_subjects | while IFS=$'\t' read -r _kind _user path unit; do
    [[ -d "$path" ]] || continue
    # at idle priority: the walk must never slow the clones it measures
    cost_at_idle find "$path" \( -name node_modules -o -name .git \) -prune -o -type f -newerct "@$since" -printf '%s\t%P\n' 2>/dev/null \
      | cost_sum_by_top_dir "$(grove_backup_unit_without_seat "$unit")"
  done >"$walk"
  n="$(cost_count_subjects_moved "$walk")"
  echo "   ├─ moved, by dir: the bytes of each file changed since"
  cost_heaviest_dirs "$walk" \
    | while IFS=$'\t' read -r bytes unit dir; do
        printf '%-9s %s · %s%s\n' "$(grove_backup_bytes_human "$bytes")" "$unit" "$dir" "$(cost_chain_note "$unit" "$dir")"
      done | cost_branches "   │  " "(naught moved)"
  echo "   └─ $(grove_backup_plural "$n" subject) moved · walked $(cost_idle_note) in $(cost_secs $(( $(date -u +%s) - t0 )))"
  rm -f "$walk"
}

######################################################################
# main
######################################################################
cost_main() {
  local last=8 why=0 since="" file began
  while [[ $# -gt 0 ]]; do
    [[ "$1" =~ ^--(last|since|skill|repo|role)$ && $# -lt 2 ]] && cost_refuse "$1 needs a value" "see: rhx grove.backup.cost.get --help"
    case "$1" in
      --help|-h|help) cost_help; return 0 ;;
      --last) last="$2"; shift 2 ;;
      --why) why=1; shift ;;
      --since) since="$2"; shift 2 ;;
      # rhachet injects these three into every skill it runs
      --skill|--repo|--role) shift 2 ;;
      --) shift ;;
      *) cost_refuse "unknown argument '$1'" "see: rhx grove.backup.cost.get --help" ;;
    esac
  done
  cost_last_is_valid "$last" \
    || cost_refuse "--last takes a count from 1 to $GROVE_BACKUP_PASSES_KEPT, the passes the log keeps" "e.g.: rhx grove.backup.cost.get --last 24"
  cost_since_lacks_why "$since" "$why" \
    && cost_refuse "--since measures the --why walk; it does not narrow the pass list" "add --why, or drop --since"

  echo "🐢 lets weigh the backup..."
  echo ""
  echo "🗄️ grove.backup.cost.get$([[ "$why" -eq 1 ]] && echo " --why")"
  # the backup runs on camp groves alone; off one, there is no pass to weigh
  if ! grove_backup_box_runs_backup; then
    echo "   └─ 🌙 not on this box: the grove backup runs on camp groves (cloud@*); this is ${GROVE_ENV_SERVER:-an undeclared server}"
    return 0
  fi

  if [[ "$why" -eq 0 ]]; then cost_passes "$last"; return 0; fi

  # the moment to measure from: named, or the last pass's start
  [[ -n "$since" ]] && { cost_why_named "$since"; return 0; }
  file="$(grove_backup_passes_file)"
  [[ -s "$file" ]] || cost_refuse "no pass recorded yet, so no moment to measure from" "name one: rhx grove.backup.cost.get --why --since <iso time>"
  began="$(date -u -d "$(tail -n 1 "$file" | jq -r '.began')" +%s 2>/dev/null)"
  [[ -n "$began" ]] || cost_refuse "the last pass names no start" "name one: rhx grove.backup.cost.get --why --since <iso time>"
  cost_why "$began"
}

# .what = the --why walk from a time the traveler named; a time that is no time is refused
cost_why_named() {
  local began
  began="$(date -u -d "$1" +%s 2>/dev/null)" || cost_refuse "--since '$1' is no time" "e.g.: --since 2026-12-02T09:00Z"
  cost_why "$began"
}

# sourced by a clamp: define, never run
[[ "${BASH_SOURCE[0]}" == "$0" ]] && cost_main "$@"
