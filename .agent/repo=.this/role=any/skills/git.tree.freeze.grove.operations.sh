#!/usr/bin/env bash
######################################################################
# .what = each crew of this grove in one read: its facts, what it weighs, and what a set of them gives back
#
# .why  = `freeze get` and a sweep both ask of every crew at once. the process table, tmux, and the bucket's list
#         are read once for all of them, and what is asked per crew is asked of many at a time
#
# .why SOURCED, never run: it declares, and acts on naught until a verb asks
######################################################################

# how many crews are read at one time: half the cores, so the clones at work keep the other half
GROVE_CREWS_SLICES=$(( $(nproc) / 2 ))
[[ "$GROVE_CREWS_SLICES" -ge 4 ]] || GROVE_CREWS_SLICES=4
# how long an act may be silent before a line says it is still at work
FREEZE_TICK_SECS=30

######################################################################
# .what = run one function per crew, many at a time, and keep the order
# usage: grove_crews_each <function> <crews: a json object per line> <out>
#   the function finds its crew as the verb's own: CREW_KIND · CREW_PATH · CREW_UNIT · CREW_NAME, its line at
#   <tmp>/facts.json, and a scratch dir of its own as <tmp>. it prints one line
#   rc 0 · 1 = one of them was not read, FREEZE_WHY says so
######################################################################
grove_crews_each() {
  local each="$1" in="$2" out="$3" run_tmp="$GROVE_BACKUP_RUN_TMP" n pid line rc=0
  local -a pids=()
  mkdir -p "$run_tmp/base" || { freeze_stop 1 "no scratch dir could be made under $run_tmp"; return; }
  for ((n = 0; n < GROVE_CREWS_SLICES; n++)); do
    (
      GROVE_BACKUP_RUN_TMP="$run_tmp/slice.$n"
      mkdir -p "$GROVE_BACKUP_RUN_TMP" || exit 1
      # origin's part is asked once per repo, whichever slice asks
      [[ -e "$GROVE_BACKUP_RUN_TMP/base" ]] || ln -s "$run_tmp/base" "$GROVE_BACKUP_RUN_TMP/base" || exit 1
      while IFS= read -r line <&3; do
        printf '%s\n' "${line#*$'\t'}" >"$GROVE_BACKUP_RUN_TMP/facts.json" && grove_crew_take || exit 1
        printf '%s\t%s\n' "${line%%$'\t'*}" "$("$each" </dev/null)"
      done 3< <(awk -v n="$n" -v of="$GROVE_CREWS_SLICES" -v OFS='\t' 'NR % of == n { print NR, $0 }' "$in")
    ) >"$out.$n" 2>"$out.$n.err" &
    pids+=("$!")
  done
  for pid in "${pids[@]}"; do wait "$pid" || rc=1; done
  for ((n = 0; n < GROVE_CREWS_SLICES; n++)); do cat "$out.$n"; done | sort -n | cut -f2- >"$out"
  [[ "$rc" -eq 0 && "$(wc -l <"$out")" -eq "$(wc -l <"$in")" ]] && return 0
  freeze_stop 1 "the crews of this grove could not each be read: $(cat "$out".*.err 2>/dev/null | grep -m 1 . | verb_sink)"
}

# .what = the crew of <tmp>/facts.json, made the verb's own
grove_crew_take() { IFS=$'\t' read -r CREW_KIND CREW_PATH CREW_UNIT CREW_NAME < <(jq -r '[.kind, .path, .unit, .name] | @tsv' "$GROVE_BACKUP_RUN_TMP/facts.json"); }

######################################################################
# .what = the facts of every crew of this grove, a json object per line, into <tmp>/crews.jsonl
# usage: grove_crews_facts_set [<list of the bucket>]     with one, each crew at deep is among them
# .why a crew that cannot be read is a line too, with its cause: a read of a grove that left one out would say
#   there is none
# .why the org goes ahead of a name that two of them have: that is the name each verb takes
######################################################################
grove_crews_facts_set() {
  # one clock for all of them: two that sat still since the same second are told as idle for the same time
  local tmp="$GROVE_BACKUP_RUN_TMP" index="${1:-}" CREW_FACTS_NOW
  local -a paths=()
  CREW_FACTS_NOW="$(grove_backup_now)"
  GROVE_CREWS_INDEX=""
  # each crew asks this list for its own lines, so it has no other kind in it
  [[ -n "$index" ]] && { GROVE_CREWS_INDEX="$tmp/index.freezes"; grep -F '/freeze=' "$index" >"$GROVE_CREWS_INDEX"; }
  crew_walk "$GROVE_CREWS_INDEX" | jq -cnR '
    [inputs | split("\t") | { kind: .[0], path: .[1], unit: .[2], tree: (.[1] | split("/") | last), org: ((.[2] | capture("(^|/)org=(?<o>[^/]*)") | .o) // "") }] as $all
    | (reduce $all[] as $c ({}; .[$c.tree] += 1)) as $n
    | $all[] | . + { name: (if $n[.tree] > 1 then "\(.org)/\(.tree)" else .tree end) }' >"$tmp/crews.walk"
  mapfile -t paths < <(jq -r .path "$tmp/crews.walk")
  # what cannot be read here, no crew of this grove can be judged by
  grove_facts_get "$tmp/facts" "${paths[@]}" || { GROVE_BACKUP_FROZEN_SHARED=1; freeze_stop 1 "$CREW_FACTS_WHY" "once it answers, run this again"; return; }
  GROVE_CREWS_LINES="$tmp/facts/lines"
  grove_crews_each grove_crew_facts "$tmp/crews.walk" "$tmp/crews.jsonl"
}

# .what = the facts of one crew of the walk; where they cannot be read, a line that says why
grove_crew_facts() {
  local d="$GROVE_BACKUP_RUN_TMP/facts"
  mkdir -p "$d" && { [[ -e "$d/lines" ]] || ln -s "$GROVE_CREWS_LINES" "$d/lines"; } || return 1
  crew_facts_get "$d" "$CREW_KIND" "$CREW_PATH" "$CREW_UNIT" "$GROVE_CREWS_INDEX" && return 0
  jq -c --arg why "$(<"$d/why")" --argjson now "$(grove_backup_now)" '. + { why: $why, tier: "unread", beside: "none", now: $now, repo: ((.unit | capture("repo=(?<r>[^/]*)") | .r) // ""),
    clones: [], crashed: [], windows: [], unread: [], processes: [], strays: [], keyrack: [], self: false, put_down: null, packed: null }' "$GROVE_BACKUP_RUN_TMP/facts.json"
}

######################################################################
# .what = weigh every crew: each one's own files, and one copy of each package, into <tmp>/iron.*
# usage: grove_crews_iron_set     once grove_crews_facts_set has read them
# .why by package name: a walk of each tree's node_modules reads the same files hundreds of times, and ran past 25
#   minutes on a full grove. one copy of each name says what the others weigh
# .why pnpm's own global packages count as a tree: what they use too stays
######################################################################
grove_crews_iron_set() {
  local tmp="$GROVE_BACKUP_RUN_TMP" path unit
  local -a dirs=() links=()
  while IFS= read -r path; do
    [[ -d "$path" ]] || continue
    dirs+=("$path")
    [[ -d "$path/node_modules/.pnpm" ]] && links+=("$path/node_modules/.pnpm")
  done < <(jq -r .path "$tmp/crews.jsonl")
  for path in "$(grove_backup_seat_home)"/.local/share/pnpm/global/*/.pnpm; do [[ -d "$path" ]] && links+=("$path"); done
  : >"$tmp/iron.own"
  : >"$tmp/iron.users"
  [[ "${#dirs[@]}" -eq 0 ]] || printf '%s\0' "${dirs[@]}" | xargs -0 -P "$GROVE_CREWS_SLICES" -n 4 du -sk --exclude=node_modules -- 2>/dev/null | awk -v OFS='\t' '{ kb = $1; sub(/^[0-9]+\t/, ""); printf "%s\t%.0f\n", $0, kb * 1024 }' >"$tmp/iron.own"
  jq -r 'select(.tier == "cold") | [.path, ([.packed.files[]?.bytes // 0] | add // 0)] | @tsv' "$tmp/crews.jsonl" >>"$tmp/iron.own"
  # one whose freeze was cut has its files aside, whole, and goes by its own path
  while IFS=$'\t' read -r path unit; do
    du -sk --exclude=node_modules -- "$(grove_backup_frozen_dir_of "$unit")/gone" 2>/dev/null | P="$path" awk -F'\t' -v OFS='\t' '{ printf "%s\t%.0f\n", ENVIRON["P"], $1 * 1024 }'
  done < <(jq -r 'select(.tier == "freeze unfinished") | [.path, .unit] | @tsv' "$tmp/crews.jsonl") >>"$tmp/iron.own"
  [[ "${#links[@]}" -eq 0 ]] || find "${links[@]}" -mindepth 1 -maxdepth 1 -type d ! -name node_modules -printf '%f\t%H\n' 2>/dev/null \
    | awk -F'\t' -v OFS='\t' '{ tree = $2; sub(/\/node_modules\/\.pnpm$/, "", tree); print $1, tree, $2 "/" $1 }' >"$tmp/iron.users"
  # what more than one name points at sits in the shared cache; what one alone does is this copy's own
  # each lane adds up its own packages, whole, into a file of its own: two that share a pipe would cut each other's lines
  mkdir -p "$tmp/iron.lanes"
  awk -F'\t' '!seen[$1]++ { print $3 }' "$tmp/iron.users" | tr '\n' '\0' | LANES="$tmp/iron.lanes" xargs -0 -r -P "$GROVE_CREWS_SLICES" -n 100 sh -c '
    find "$@" -type f -printf "%H\t%n\t%b\n" | awk -F"\t" "{ n = \$1; sub(/^.*\\//, \"\", n); seen[n] = 1; if (\$2 > 1) shared[n] += \$3 * 512; else alone[n] += \$3 * 512 }
        END { for (n in seen) printf \"%s\t%.0f\t%.0f\n\", n, shared[n], alone[n] }" >>"$LANES/$$"' _ 2>/dev/null
  cat "$tmp/iron.lanes"/* >"$tmp/iron.weights" 2>/dev/null
  return 0
}

# .what = the facts of crews on stdin, each with `own`, the bytes of its files less its packages
grove_crews_weighed() {
  jq -cn --rawfile own "$GROVE_BACKUP_RUN_TMP/iron.own" '
    ([$own | split("\n")[] | select(. != "") | split("\t") | { key: .[0], value: (.[1] | tonumber) }] | from_entries) as $o | inputs | .own = ($o[.path] // 0)'
}

# .what = what a set of crews gives back at least, in bytes: "path<TAB>yes|no" lines on stdin (iron_of_set)
grove_crews_iron_of() { iron_of_set "$GROVE_BACKUP_RUN_TMP/iron.users" "$GROVE_BACKUP_RUN_TMP/iron.weights" "$GROVE_BACKUP_RUN_TMP/iron.own"; }

# .what = ram in use on this box, and all it has, in bytes: "used<TAB>all"
grove_ram_used() { awk '/^MemTotal:/ { all = $2 } /^MemAvailable:/ { free = $2 } END { printf "%.0f\t%.0f\n", (all - free) * 1024, all * 1024 }' /proc/meminfo; }

######################################################################
# .what = a line each 30 s that an act is still at work, and on what
# usage: freeze_tick_begin · freeze_at "<what it does>" at each act · freeze_tick_end
# .why begun ahead of every lock: a child keeps the locks it was born with
# .why it ends with its verb, however the verb ends: it looks for the verb, and for its scratch, each second
######################################################################
FREEZE_TICK_PID=""
freeze_tick_begin() {
  local verb="$BASHPID" at="$GROVE_BACKUP_RUN_TMP/at" since words now prior="" last=0
  : >"$at"
  while [[ -d "/proc/$verb" && -e "$at" ]]; do
    sleep 1
    IFS=$'\t' read -r since words <"$at" 2>/dev/null || continue
    printf -v now '%(%s)T' -1
    [[ "$since $words" == "$prior" ]] || { prior="$since $words"; last="$since"; }
    [[ $((now - last)) -ge "$FREEZE_TICK_SECS" ]] || continue
    last="$now"
    echo "   ├─ ⋯ $words, $((now - since))s so far"
  done 2>/dev/null &
  FREEZE_TICK_PID="$!"
}
# .what = say what the verb does from here on, for the tick to tell
freeze_at() {
  local now
  [[ -n "$FREEZE_TICK_PID" ]] || return 0
  printf -v now '%(%s)T' -1
  printf '%s\t%s\n' "$now" "${FREEZE_AT_LEAD:-}$1" >"$GROVE_BACKUP_RUN_TMP/at"
}
# .what = end the tick, where one runs
freeze_tick_end() {
  [[ -n "$FREEZE_TICK_PID" ]] || return 0
  kill "$FREEZE_TICK_PID" 2>/dev/null
  wait "$FREEZE_TICK_PID" 2>/dev/null
  FREEZE_TICK_PID=""
}
