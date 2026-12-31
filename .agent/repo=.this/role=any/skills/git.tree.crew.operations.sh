#!/usr/bin/env bash
######################################################################
# .what = who a crew is, and the acts on it: read its clones, its windows, and its processes; end them; take
#   its packages out; name what is left of it
#
# .why SOURCED, never run: it declares, and acts on naught until a verb asks
# .why it reads all of a grove at once: one read each of the process table, tmux, and claude's records
#   answers for one crew or four hundred. which process is whose is a rule, and sits with the rules
#   (git.tree.freeze.rules.sh, crew_lines_of)
#
# 🛑 .why each read that fails is a fault, never an empty answer: "no clone runs here" is what lets a freeze
#   go on, so a table that could not be read must never say it
######################################################################

# .what = tmux, as this seat has it. a play swaps in a server of its own
crew_tmux() { tmux "$@"; }

# how long a process has to end by itself, before it is made to; and how long after that
CREW_END_WAIT_SECS=20
CREW_KILL_WAIT_SECS=5

######################################################################
# .what = the facts of this grove, for the crews named, into one dir of small tables
# usage: grove_facts_get <facts dir> <crew path>…
#   rc 0, with <facts dir>/lines as crew_lines_of prints them · 1 = a read failed, CREW_FACTS_WHY names it
######################################################################
grove_facts_get() {
  local d="$1" home path tree file
  local -a records=()
  shift
  CREW_FACTS_WHY=""
  home="$(grove_backup_seat_home)"
  { mkdir -p -- "$d" && : >"$d/crews"; } 2>/dev/null || { CREW_FACTS_WHY="no scratch file could be written under $d"; return 1; }
  for path in "$@"; do
    tree="${path##*/}"
    printf '%s\t%s\n' "$path" "${tree//[.:]/_}" >>"$d/crews"
    for file in "$path"/.agent/.actors/*/brain/.claude/sessions/*.json; do [[ -f "$file" ]] && records+=("$file"); done
  done

  # claude's own records first: a clone that starts after this read is one with no record, which refuses
  : >"$d/records"
  if [[ "${#records[@]}" -gt 0 ]]; then
    # claude ends a record with no newline, and jq reads files of raw lines as one: two records would be one line
    { grep -aHsZ '' -- "${records[@]}" || :; } | tr '\0' '\t' | jq -rR '
      index("\t") as $i | .[:$i] as $file | (.[$i + 1:] | try fromjson catch null) | select(type == "object")
      | [$file, .pid, .procStart, .status, .statusUpdatedAt, .startedAt, .entrypoint, .sessionId, .tmux] | map(. // "" | tostring) | @tsv' \
      >"$d/records" 2>/dev/null || { CREW_FACTS_WHY="claude's session records could not be read"; return 1; }
  fi

  # a process that ends as it is read is no fault, so each read is judged by what it brought back
  # a process counts for the ram that is its own alone: the program's own pages are shared, and stay with the next one
  grep -hs -e '^Pid:' -e '^RssAnon:' /proc/[0-9]*/status | awk -v OFS='\t' '$1 == "Pid:" { p = $2 } $1 == "RssAnon:" { print p, $2 }' >"$d/ram"
  cat /proc/[0-9]*/stat 2>/dev/null | awk -v OFS='\t' -v ram="$d/ram" 'BEGIN { while ((getline l < ram) > 0) { split(l, a, "\t"); kb[a[1]] = a[2] } }
    /^[0-9]+ \(/ {
    pid = $1; c = $0; sub(/^[0-9]+ \(/, "", c); r = c; sub(/^.*\) /, "", r); sub(/\) [^)]*$/, "", c); gsub(/\t/, " ", c)
    split(r, f, " "); print pid, f[2], f[20], kb[pid] + 0, c }' >"$d/procs"
  ps -ww -eo pid=,args= 2>/dev/null | awk -v OFS='\t' '{ p = $1; sub(/^ *[0-9]+ /, ""); gsub(/\t/, " "); print p, $0 }' >"$d/args"
  grep -Hazs -e '^TMUX=' -e '^TMUX_PANE=' /proc/[0-9]*/environ | tr '\0' '\n' | sed -n 's#^/proc/\([0-9]*\)/environ:\(TMUX\|TMUX_PANE\)=\(.*\)$#\1\t\2\t\3#p' >"$d/env"
  grep -Hs '' /proc/[0-9]*/cgroup | sed -n 's#^/proc/\([0-9]*\)/cgroup:0::\(.*/\)\{0,1\}\([^/]*\)$#\1\t\3#p' >"$d/cgroups"
  # this shell's own dir is asked for too, so an empty answer can only be a read that failed
  find /proc/[0-9]*/cwd /proc/[0-9]*/exe /proc/[0-9]*/fd -maxdepth 1 \( -lname "$(sed 's/[][*?\\]/\\&/g' <<<"$home")/git/*" -o -path "/proc/$$/cwd" \) -printf '%p\t%l\n' 2>/dev/null \
    | sed -n 's#^/proc/\([0-9]*\)/\(cwd\|exe\|fd\)[^\t]*\t\(.*\)$#\1\t\2\t\3#p' >"$d/places"
  for file in procs args places; do [[ -s "$d/$file" ]] || { CREW_FACTS_WHY="the process table could not be read ($file)"; return 1; }; done

  crew_tmux_read "$d/panes" list-panes -a -F $'#{pid}\t#{pane_id}\t#{session_name}\t#{pane_pid}\t#{pane_start_path}\t#{pane_current_path}\t#{pane_current_command}\t#{socket_path}\t#{session_activity}' || return 1
  crew_tmux_read "$d/clients" list-clients -F $'#{pid}\t#{client_session}\t#{client_activity}\t#{client_created}' || return 1

  crew_lines_of "$d" "$$" >"$d/lines" || { CREW_FACTS_WHY="the process table could not be sorted by crew"; return 1; }
}

# .what = one read of tmux into a file; no server is no window, and any other failure is a fault
crew_tmux_read() { # <file> <tmux args…>
  local file="$1"
  shift
  crew_tmux "$@" >"$file" 2>"$file.err" && return 0
  grep -q -e 'no server running' -e 'No such file or directory' "$file.err" && { : >"$file"; return 0; }
  CREW_FACTS_WHY="tmux did not answer: $(head -n 1 "$file.err")"
  return 1
}

######################################################################
# .what = the facts of one crew, as one json object (its shape: git.tree.freeze.rules.sh)
# usage: crew_facts_get <facts dir> <kind> <path> <unit> [<index of the bucket>]     prints it
#   rc 0 · 1 = a read failed, <facts dir>/why names it
# .why the cause goes to a file: a caller reads the facts from a subshell, where a variable would be lost
######################################################################
crew_facts_get() {
  local d="$1" kind="$2" path="$3" unit="$4" index="${5:-}" org repo tree gd="" frozen tier beside_branch="" record_why=""
  local unfinished="" lockfile=false modules=false out=false begun=false there=false gone=null packed=null bucket=null branch="" head="" upstream=""
  local talked="" moved="" in_way=false
  : >"$d/why"
  printf 'null' >"$d/packed"
  org="$(grove_backup_unit_field "$unit" org)"
  repo="$(grove_backup_unit_field "$unit" repo)"
  tree="${path##*/}"
  frozen="$(grove_backup_frozen_dir "$org" "$repo" "$tree")"
  crew_who_of "$path" <"$d/lines" >"$d/who" || { echo "the facts of $tree could not be sorted" >"$d/why"; return 1; }
  crew_clones_dress "$path" "$d/who" || { echo "the clones of $tree could not be read" >"$d/why"; return 1; }

  printf 'null' >"$d/record"
  if [[ -d "$path" ]]; then
    there=true
    grove_backup_restore_is_unfinished "$path" && { unfinished=restore; [[ -d "$frozen/packed" ]] && unfinished=rethaw; }
    gd="$(grove_backup_git "$path" rev-parse --absolute-git-dir 2>/dev/null)"
    if [[ -n "$gd" ]]; then
      branch="$(grove_backup_git "$path" symbolic-ref -q HEAD 2>/dev/null)"
      head="$(grove_backup_git "$path" rev-parse -q --verify HEAD 2>/dev/null)"
      upstream="$(grove_backup_git "$path" rev-parse --abbrev-ref '@{upstream}' 2>/dev/null)"
    fi
    if [[ -n "$gd" && -e "$gd/$GROVE_BACKUP_FROZEN_RECORD_NAME" ]]; then
      grove_backup_frozen_record_get "$gd/$GROVE_BACKUP_FROZEN_RECORD_NAME" "$org" "$repo" "$tree" >"$d/record" || { record_why="$GROVE_BACKUP_FROZEN_WHY"; printf 'null' >"$d/record"; }
    fi
    [[ -f "$path/pnpm-lock.yaml" ]] && lockfile=true
    # an install leaves one at the top; one deeper down is asked for only where no lockfile could make it again
    [[ -d "$path/node_modules" && ! -L "$path/node_modules" ]] && modules=true
    [[ "$lockfile" == false && "$modules" == false && -n "$gd" && "$(crew_modules_get "$path" | wc -c)" -gt 0 ]] && modules=true
    [[ "$lockfile" == true && "$modules" == false ]] && out=true
    [[ -n "$gd" && -e "$gd/install-begun" ]] && begun=true
    # a clone that runs says itself when it last worked. where none does, its conversations and git's own log say it
    if [[ "$(jq '.clones | length' "$d/who")" -eq 0 ]]; then
      talked="$(find "$path"/.agent/.actors/*/brain/.claude/projects -mindepth 2 -maxdepth 2 -name '*.jsonl' -printf '%T@\n' 2>/dev/null | sort -n | tail -n 1)"
      moved="$(tail -n 1 -- "$gd/logs/HEAD" 2>/dev/null | cut -f1 | awk '{ print $(NF - 1) }')"
    fi
  fi
  if [[ -d "$frozen/packed" ]]; then
    grove_backup_frozen_record_get "$frozen/packed/crew.json" "$org" "$repo" "$tree" >"$d/packed" \
      || { echo "the record of the frozen crew at $frozen/packed is refused: $GROVE_BACKUP_FROZEN_WHY" >"$d/why"; return 1; }
    packed="$(jq -c '{ freeze }' "$d/packed")"
    beside_branch="$(jq -r '.branch // ""' "$d/packed")"
  fi
  if [[ -d "$frozen/gone" ]]; then
    gone="$packed"
    [[ "$gone" == null ]] && gone="$(crew_gone_freeze "$frozen/gone")"
  fi
  [[ -n "$index" ]] && bucket="$(grove_backup_frozen_bucket_get "$index" "$unit")"
  # files with no git, where a frozen crew had its dir, are not that crew: it is where it was put
  if [[ "$kind" == worktree && "$there" == true && -z "$gd" && -z "$unfinished" ]] \
    && [[ "$packed" != null || "$gone" != null || "$(jq -r '. != null and (.rethawed | not)' <<<"$bucket")" == true ]]; then
    there=false in_way=true lockfile=false modules=false out=false
  fi

  tier="$(jq -nc --slurpfile who "$d/who" --slurpfile record "$d/record" --arg unfinished "$unfinished" --argjson out "$out" --argjson there "$there" \
    --argjson packed "$packed" --argjson gone "$gone" --argjson bucket "$bucket" '
      { dir: (if $there then { unfinished: (if $unfinished == "" then null else $unfinished end), freeze: ($record[0].freeze // null),
                               clone_runs: (($who[0].clones | length) + ($who[0].unread | length) > 0), modules_out: $out } else null end),
        packed: $packed, gone: $gone, bucket: $bucket }' | grove_backup_frozen_tier_of_facts)"
  [[ -n "$tier" ]] || { echo "the tier of $tree could not be told" >"$d/why"; return 1; }

  printf 'null' >"$d/history"
  [[ -n "$gd" && "$(<"$d/record")" == null && "$(jq '.clones + .crashed | length' "$d/who")" -eq 0 ]] && crew_history_get "$path" >"$d/history"
  jq -nc --slurpfile who "$d/who" --slurpfile record "$d/record" --slurpfile history "$d/history" \
    --arg name "${CREW_NAME:-$tree}" --arg org "$org" --arg repo "$repo" --arg tree "$tree" --arg kind "$kind" --arg path "$path" --arg unit "$unit" \
    --arg tier "${tier%%$'\t'*}" --arg beside "${tier##*$'\t'}" --arg beside_branch "$beside_branch" --arg why "$record_why" --arg gd "$gd" --arg file "$GROVE_BACKUP_FROZEN_RECORD_NAME" \
    --argjson now "${CREW_FACTS_NOW:-$(grove_backup_now)}" --argjson modules "$modules" --argjson lockfile "$lockfile" --argjson bucket "$bucket" --slurpfile packed "$d/packed" --arg talked "$talked" --arg moved "$moved" \
    --argjson begun "$begun" --argjson finish "$([[ "$there" == true && -z "$unfinished" && "${tier##*$'\t'}" != cold && -e "$frozen" ]] && echo true || echo false)" \
    --arg branch "$branch" --arg head "$head" --arg upstream "$upstream" --argjson in_way "$in_way" '
      def text: if . == "" then null else . end;
      ($record[0]) as $r | (($r.put_down.at // null) | if . == null then null else fromdateiso8601 * 1000 end) as $down
      | $who[0] + { name: $name, org: $org, repo: $repo, tree: $tree, kind: $kind, path: $path, unit: $unit, now: $now,
          tier: $tier, beside: $beside, beside_branch: ($beside_branch | text), branch: ($branch | text), head_sha: ($head | text), upstream: ($upstream | text),
          git_dir: ($gd | text), modules: $modules, lockfile: $lockfile, bucket: $bucket, packed: $packed[0], history: $history[0],
          signs: { conversation: ($talked | tonumber? // null), git: ($moved | tonumber? // null) },
          # an install of it is unfinished · its dir is whole again, and what a rethaw or a cut freeze left is still there
          install_begun: $begun, finish: $finish, in_way: $in_way,
          record: $r, record_why: ($why | text), record_file: "\($gd)/\($file)",
          # a clone that began since the record says a hand woke the crew, so it is not put down any more
          put_down: (if $down == null or any($who[0].clones[]; .started_at > $down) then null else $r.put_down end) }'
}

# .what = the lines of one crew, as crew_lines_of prints them, → one json object
crew_who_of() { # <crew path>
  jq -nR --arg path "$1" '
    def text: if . == null or . == "" then null else . end;
    def num: if . == null or . == "" then null else (tonumber? // null) end;
    def clone: { pid: (.[3] | num), role: .[4], session: (.[5] | text), config_dir: .[6], status: (.[7] | text), status_at: (.[8] | num),
                 started_at: (.[9] | num // 0), entrypoint: (.[10] | text), socket: (.[11] | text) };
    def process: { pid: (.[2] | num), rss: (.[4] | num // 0), why: .[5], args: .[6], start: .[7] };
    [inputs | split("\t") | select(.[1] == $path)] as $l
    | { clones: [$l[] | select(.[0] == "C" and .[2] == "live") | clone], crashed: [$l[] | select(.[0] == "C" and .[2] == "crashed") | clone],
        windows: [$l[] | select(.[0] == "S") | { role: .[2], command: .[3], socket: .[4], name: .[5], key: (.[6] | num // 0), active: (.[7] | num // 0) }],
        unread: [$l[] | select(.[0] == "U") | { pid: (.[2] | num), args: .[3] }],
        processes: [$l[] | select(.[0] == "P" and .[3] == "crew") | process], strays: [$l[] | select(.[0] == "P" and .[3] == "stray") | process],
        keyrack: [$l[] | select(.[0] == "P" and .[3] == "keyrack") | (.[2] | num)], self: any($l[]; .[0] == "X") }'
}

# .what = the freeze a dir renamed to `gone/` is of, by the record its own git dir has → a json object
crew_gone_freeze() { # <gone dir>
  local gd freeze
  gd="$(grove_backup_git "$1" rev-parse --absolute-git-dir 2>/dev/null)"
  freeze="$(jq -r '.freeze // "" | strings' "$gd/$GROVE_BACKUP_FROZEN_RECORD_NAME" 2>/dev/null)"
  grove_backup_freeze_is_valid "$freeze" || freeze=unread
  jq -nc --arg f "$freeze" '{ freeze: $f }'
}

######################################################################
# .what = what each clone needs to boot as it was: its mode, its enroll line, and whether it has a
#   conversation yet
# usage: crew_clones_dress <crew path> <file of its clones>     rewrites the file
######################################################################
crew_clones_dress() {
  local path="$1" file="$2" pid dir session log mode has
  while IFS=$'\t' read -r pid dir session; do
    log="" mode="" has=false
    [[ "$session" != - ]] && log="$(crew_conversation_file "$path/$dir" "$session")"
    [[ -n "$log" ]] && { has=true; mode="$(crew_mode_of "$log")"; }
    [[ -z "$mode" ]] && mode="$(tr '\0' '\n' 2>/dev/null <"/proc/$pid/cmdline" | grep -a -A1 -x -e '--permission-mode' | tail -n 1)"
    jq -nc --argjson pid "$pid" --arg dir "$dir" --argjson has "$has" --arg mode "${mode:-acceptEdits}" --argjson enroll "$(crew_enroll_of "$path" "$dir")" \
      '{ pid: $pid, dir: $dir, has: $has, mode: $mode, enroll: $enroll }' || return 1
  done < <(jq -r '(.clones + .crashed)[] | select(.entrypoint == "cli") | [.pid, .config_dir, .session // "-"] | @tsv' "$file") >"$file.dress" 2>/dev/null
  jq --slurpfile dress "$file.dress" '
    def dressed: . as $c | (first($dress[] | select(.pid == $c.pid and .dir == $c.config_dir)) // null) as $d
      | if $d == null then . + { mode: null, enroll: [] } else . + { mode: $d.mode, enroll: $d.enroll, session: (if $d.has then .session else null end) } end;
    .clones |= [.[] | dressed] | .crashed |= [.[] | dressed]' "$file" >"$file.new" && mv -f -- "$file.new" "$file"
}

# .what = the file of one conversation, or naught: a clone no one has typed to yet has none
crew_conversation_file() { # <config dir> <session>
  local file
  for file in "$1"/projects/*/"$2".jsonl; do [[ -f "$file" ]] && { printf '%s' "$file"; return 0; }; done
  return 0
}

# .what = the permission mode a clone was last in, from its own conversation; read from the end, since a long
#   one runs to gigabytes
crew_mode_of() { tac -- "$1" 2>/dev/null | grep -a -m 1 '^{"type":"permission-mode"' | jq -r '.permissionMode // "" | strings' 2>/dev/null; }

# .what = the enroll arguments that lead a clone back to its config dir, by the dir's own actor record → json
# .why from there: rhachet picks the dir by how a clone was enrolled, so the same arguments pick the same dir
# .why a declared actor with a delta prints a pair the record refuses: no one line of enroll is known to lead
#   back to its dir, and a clone that woke in another would wake as a stranger
crew_enroll_of() { # <crew path> <config dir, from the crew's own>
  local actor="${2#.agent/.actors/}"
  actor="${actor%%/*}"
  [[ "$actor" == actor.via.slug=* ]] && { jq -nc --arg a "${actor#actor.via.slug=}" 'if ($a | contains("._.")) then ["@" + $a, "with a delta"] else ["@" + $a] end'; return 0; }
  jq -c --arg actor "$actor" '
    if (.rolesDelta // []) != [] then ["--roles", (.rolesDelta | join(","))]
    elif $actor == "actor.via.repo=ambient" then []
    else ["--roles", (.roles | join(","))] end' "$1/.agent/.actors/$actor/actor.json" 2>/dev/null || printf '["it has no actor record"]'
}

######################################################################
# .what = the newest conversation of this tree a human typed in, over each of its config dirs → json, or null
#   and up to eight others, newest first, as `others`: no record says which of them was open
# usage: crew_history_get <crew path>
# .why claude's own list of what was typed: a reviewer's conversation has no line there
######################################################################
crew_history_get() {
  local path="$1" file config dir session at log n=0
  for file in "$path"/.agent/.actors/*/brain/.claude/history.jsonl; do
    [[ -f "$file" ]] || continue
    config="${file%/*}"
    jq -rR --arg path "$path" --arg dir "${config#"$path"/}" '(try fromjson catch null) | select(type == "object" and .project == $path and (.sessionId | type) == "string" and (.timestamp | type) == "number")
      | [(.timestamp | floor), .sessionId, $dir] | @tsv' "$file" 2>/dev/null
  done | sort -t$'\t' -k1,1nr | awk -F'\t' '!seen[$2]++' | while IFS=$'\t' read -r at session dir; do
    log="$(crew_conversation_file "$path/$dir" "$session")"
    [[ -n "$log" ]] || continue
    n=$((n + 1))
    [[ "$n" -gt 9 ]] && break
    jq -nc --argjson at "$at" --arg session "$session" --arg dir "$dir" --arg mode "$(crew_mode_of "$log")" --argjson enroll "$(crew_enroll_of "$path" "$dir")" \
      '{ at: $at, session: $session, config_dir: $dir, mode: (if $mode == "" then "acceptEdits" else $mode end), enroll: $enroll }'
  done | jq -sc 'if length == 0 then null else (.[0] | del(.at)) + { others: .[1:] } end'
}

######################################################################
# the record
######################################################################

# .what = how much work a crew has that no one else has seen, as the record counts it → json
crew_counts_get() { # <crew path>
  local path="$1"
  jq -nc --argjson uncommitted "$(grove_backup_git "$path" status --porcelain -z --no-renames 2>/dev/null | tr -cd '\0' | wc -c)" \
    --argjson unpushed "$(grove_backup_git "$path" rev-list --count HEAD --not --remotes 2>/dev/null || echo 0)" \
    --argjson conversations "$(find "$path"/.agent/.actors/*/brain/.claude/projects -mindepth 2 -maxdepth 2 -name '*.jsonl' 2>/dev/null | wc -l)" \
    --argjson temp "$(find "$path/.temp" -name node_modules -prune -o -type f -print 2>/dev/null | wc -l)" \
    '{ uncommitted: $uncommitted, unpushed: $unpushed, conversations: $conversations, temp: $temp }'
}

######################################################################
# .what = the record a freeze of this crew would leave, judged before any act (its rules: grove.backup.frozen.sh)
# usage: crew_record_build <facts file> <the command that puts it down> <out>
#   rc 0 · 1 = refused, GROVE_BACKUP_FROZEN_WHY names the field
# .why a crew already put down keeps its time: that is when it went to rest
# .why `idle_since`, its last sign of work: the freeze itself leaves fresh ones, and a sweep that is run again must
#   still know how long this crew sat still
######################################################################
crew_record_build() {
  local facts="$1" by="$2" out="$3" path modules laid
  path="$(jq -r .path "$facts")"
  modules="$(du -sk -- "$path/node_modules" 2>/dev/null | cut -f1)"
  laid="$(du -sk --exclude=node_modules -- "$path" 2>/dev/null | cut -f1)"
  crew_seats_of <"$facts" >"$out.seats"
  jq -c --slurpfile seats "$out.seats" --argjson counts "$(crew_counts_get "$path")" --arg by "$by" --arg grove "$GROVE_BACKUP_GROVE" \
    --arg at "$(date -u -d "@$(grove_backup_now)" +%Y-%m-%dT%H:%M:%SZ)" --argjson v "$GROVE_BACKUP_FROZEN_RECORD_VERSION" --argjson laid "${laid:-0}" --argjson modules "${modules:-0}" "$FREEZE_SIGN_DEF"'
      .record as $r
      | { v: $v, grove: $grove, org, repo, tree, path, branch, head_sha, upstream, git_entry: (if .kind == "worktree" then (.git_dir | split("/") | last) else null end),
          # the last freeze of it stays named until the next one begins: a pack a cut run left is told by that name
          put_down: (.put_down // { at: $at, by: $by, idle_since: (sign | if . == null then null else floor | todate end) }), freeze: ($r.freeze // null), seats: $seats[0], files: { contribution: null, conversation: null },
          # what a rethaw needs room for. once a tier has let a part go, the record of the tier above is what says it
          bytes: { laid: ($laid * 1024), modules: (if $modules > 0 then $modules * 1024 else ($r.bytes.modules // 0) end),
                   ram: (([.processes[].rss] | add // 0) * 1024 | if . > 0 then . else ($r.bytes.ram // 0) end) },
          let_go: ($r.let_go // []), counts: $counts }' "$facts" >"$out.raw" || { GROVE_BACKUP_FROZEN_WHY="it could not be built"; return 1; }
  grove_backup_frozen_record_get "$out.raw" "$(jq -r .org "$facts")" "$(jq -r .repo "$facts")" "$(jq -r .tree "$facts")" >/dev/null || return 1
  # as built, never as read back: the reader turns a mode it would not boot into one it would, and says so then
  mv -f -- "$out.raw" "$out"
}

######################################################################
# the acts
######################################################################

# .what = is this pid the same process it was: up, and begun at the same moment? rc 0 = yes
# .why asked right before each signal: a pid is used again, and a signal to its next owner ends another's work
crew_pid_is() { # <pid> <start>
  local stat
  stat="$(cat "/proc/$1/stat" 2>/dev/null)" || return 1
  stat="${stat##*) }"
  # one that ended, and that its parent has yet to read the end of, is gone
  [[ "$stat" != Z* && "$(cut -d' ' -f20 <<<"$stat")" == "$2" ]]
}

# .what = is this clone of the crew up: the same process, at work in this tree? rc 0 = yes
crew_clone_is_live() { # <pid> <start> <crew path>
  local cwd
  crew_pid_is "$1" "$2" || return 1
  cwd="$(readlink "/proc/$1/cwd" 2>/dev/null)"
  [[ "$cwd" == "$3" || "$cwd" == "$3"/* ]]
}

######################################################################
# .what = end each process named, and only while it is that same one: told first, made to after a wait
# usage: crew_pids_end   "pid<TAB>start" lines on stdin     rc 0 = each is gone · 1 = one is not, named on stdout
######################################################################
crew_pids_end() {
  local signal pid start until n
  local -a pids=() starts=() left=()
  while IFS=$'\t' read -r pid start; do pids+=("$pid"); starts+=("$start"); done
  for signal in TERM KILL; do
    until="$CREW_END_WAIT_SECS"
    [[ "$signal" == KILL ]] && until="$CREW_KILL_WAIT_SECS"
    until=$(( SECONDS + until ))
    for n in "${!pids[@]}"; do crew_pid_is "${pids[$n]}" "${starts[$n]}" && kill -"$signal" "${pids[$n]}" 2>/dev/null; done
    while :; do
      left=()
      for n in "${!pids[@]}"; do crew_pid_is "${pids[$n]}" "${starts[$n]}" && left+=("${pids[$n]}"); done
      [[ "${#left[@]}" -eq 0 ]] && return 0
      [[ "$SECONDS" -ge "$until" ]] && break
      sleep 0.1
    done
  done
  printf '%s\n' "${left[*]}"
  return 1
}

# .what = close one window of a crew, and the note ductwork has of it. rc 0 = it is closed
# .why `=`: tmux takes a bare name for any session that begins with it
crew_window_close() { # <session, as tmux names it> <tree> <role>
  local ducts
  ducts="$(grove_backup_seat_home)/.ductwork/ducts"
  crew_tmux kill-session -t "=$1" 2>/dev/null
  rm -f -- "$ducts/$1.json" "$ducts/$2/$3.json"
  rmdir -- "$ducts/$2" "$ducts/${1%%/*}" 2>/dev/null
  ! crew_tmux has-session -t "=$1" 2>/dev/null
}

# .what = each `node_modules` an install makes again: git ignores it, and tracks no file in it → NUL-separated,
#   from the crew's own dir, the one at the top last
# .why the top one last: it is what says "cool", so a run that is cut leaves a crew that still reads warm
crew_modules_get() { # <crew path>
  local rel
  local -a rels=()
  # a dir git cannot open is named by the freeze itself, once; git's own word of it is dropped here
  mapfile -d '' -t rels < <(grove_backup_tree_rebuilt_paths "$1" 2>/dev/null)
  for rel in "${rels[@]}"; do [[ "$rel" == */node_modules/ ]] && printf '%s\0' "${rel%/}"; done
  for rel in "${rels[@]}"; do [[ "$rel" == node_modules/ ]] && printf 'node_modules\0'; done
  return 0
}

# .what = delete one `node_modules` whole, even where a package ships a dir its owner may not write
# .why only its dirs, and only once a plain delete fell short: a file in it is one with pnpm's shared copy, whose
#   mode is every other crew's too. `\;`: a dir is opened before the walk goes into it
crew_modules_rm() { # <dir>
  rm -rf --one-file-system -- "$1" 2>/dev/null && return 0
  find "$1" -xdev -type d ! -perm -u+rwx -exec chmod u+rwx -- {} \; 2>/dev/null
  rm -rf --one-file-system -- "$1"
}

######################################################################
# .what = take each `node_modules` out that an install makes again
# usage: crew_modules_del <crew path> <file: each one no install of this repo makes, a line each>
#   rc 0 = none is left · 1 = one is, CREW_MODULES_WHY names it
# .why one with no tracked package.json beside it is named: it sits in scratch, and only a hand makes it again
######################################################################
crew_modules_del() {
  local path="$1" unmade="$2" rel top
  local -a rels=()
  CREW_MODULES_WHY=""
  : >"$unmade"
  mapfile -d '' -t rels < <(crew_modules_get "$path")
  for rel in "${rels[@]}"; do
    top="${rel%node_modules}package.json"
    grove_backup_git "$path" ls-files --error-unmatch -- "$top" >/dev/null 2>&1 || printf '%s\n' "$rel" | tr -d '\000-\037\177' | head -c 300 | sed 's/$/\n/' >>"$unmade"
    crew_modules_rm "${path:?}/$rel" 2>"$unmade.err" || { CREW_MODULES_WHY="$rel could not be deleted: $(head -n 1 "$unmade.err")"; return 1; }
  done
  mapfile -d '' -t rels < <(crew_modules_get "$path")
  [[ "${#rels[@]}" -eq 0 ]] || { CREW_MODULES_WHY="${rels[0]} is there again: a process of no crew here makes it"; return 1; }
}

######################################################################
# .what = put back what a cut install left in the place of the crew's own lockfile
# usage: crew_install_begun_settle <crew path> <git dir>
#   rc 0, CREW_INSTALL_ASIDE = where the lockfile that was there sits now, or empty · 1 = CREW_INSTALL_WHY
# .why `install-begun` with bytes in it is the crew's own lockfile: the second try of an install writes over it
#   (crew_modules_set), and was cut before it could be put back. empty, it says an install is unfinished, no more
# .why the one that is there is never let go: a human may have made it since
# .why only once naught refused the verb, and no clone of the crew runs: it writes in the crew's tree
######################################################################
crew_install_begun_settle() {
  local path="$1" begun="$2/install-begun" aside
  CREW_INSTALL_WHY="" CREW_INSTALL_ASIDE=""
  [[ -s "$begun" ]] || return 0
  if [[ -e "$path/pnpm-lock.yaml" || -L "$path/pnpm-lock.yaml" ]] && ! cmp -s -- "$begun" "$path/pnpm-lock.yaml"; then
    aside=".temp/pnpm-lock.$(date -u -d "@$(grove_backup_now)" +%Y-%m-%dT%H%M%SZ).yaml"
    mkdir -p -- "$path/.temp" && mv -T --backup=numbered -- "$path/pnpm-lock.yaml" "$path/$aside" 2>/dev/null \
      || { CREW_INSTALL_WHY="its pnpm-lock.yaml could not be moved to $aside"; return 1; }
    CREW_INSTALL_ASIDE="$aside"
  fi
  crew_lockfile_back "$path" "$2"
}

# .what = the crew's own lockfile, out of `install-begun` and in its place; then that file is empty again
crew_lockfile_back() { # <crew path> <git dir>
  cp -p -- "$2/install-begun" "$2/install-begun.new" && mv -fT -- "$2/install-begun.new" "$1/pnpm-lock.yaml" && : >"$2/install-begun" && return 0
  CREW_INSTALL_WHY="its own pnpm-lock.yaml could not be put back; it is whole at $2/install-begun"
  return 1
}

######################################################################
# what a crew leaves outside its dir
######################################################################

######################################################################
# .what = each trace of one crew: a cache a tool makes again, by the tree's whole name → NUL-separated paths
# usage: crew_traces_get <crew path> [<role>…]
# 🛑 .why never the home's own ~/.claude/projects: what sits there under a tree's name is conversations (F23)
# .why no lock file of a review round: its name is cut short and hashed, so none says whose it is, and /tmp is
#   swept by the box itself
# .why a whole name, and never where a crew here is written alike: the tools turn each odd byte of a path into
#   one mark, so `a.b` and `a-b` share a trace, and it is then the neighbor's too
######################################################################
crew_traces_get() {
  local path="$1" home entry role slug name
  local -A roles=([mechanic]=1 [foreman]=1 [reflector]=1)
  shift
  for role in "$@"; do roles[$role]=1; done
  home="$(grove_backup_seat_home)"
  name="${path##*/}"
  crew_notes_get "$path"
  crew_name_is_alike "$path" && return 0
  name="${name//[.:]/_}"
  slug="$(crew_slug_of "$path")"
  for entry in "$(crew_tmp_dir)/claude-$(id -u)/$slug" "$home/.cache/claude-cli-nodejs/$slug"; do [[ -e "$entry" ]] && printf '%s\0' "$entry"; done
  for entry in "$home/.cache/rhachet/duct.poll"/tmux.*/"$name"+*; do [[ -e "$entry" ]] && printf '%s\0' "$entry"; done
  # each seat a crew may have, and those it had: a poll leaves one per seat it read, open or not
  for role in "${!roles[@]}"; do
    for entry in "$home/.rhachet/storage/repo=.this/role=any/skill=duct.poll/duct____$(sed 's/[^A-Za-z0-9]/_/g' <<<"${path##*/}/$role")_".*; do
      [[ -e "$entry" ]] && printf '%s\0' "$entry"
    done
  done
  return 0
}

# .what = the notes ductwork has of a crew's windows, by its name and by the name tmux gives it → NUL-separated
# .why asked for past the windows themselves: a run cut between a window's end and its note's leaves the note
crew_notes_get() { # <crew path>
  local tree="${1##*/}" ducts
  ducts="$(grove_backup_seat_home)/.ductwork/ducts"
  [[ -e "$ducts/$tree" ]] && printf '%s\0' "$ducts/$tree"
  [[ "$tree" == "${tree//[.:]/_}" || ! -e "$ducts/${tree//[.:]/_}" ]] || crew_name_is_alike "$1" || printf '%s\0' "$ducts/${tree//[.:]/_}"
  return 0
}

# .what = is another crew here written alike, once each odd byte is one mark? then what a tool left is its too
crew_name_is_alike() { # <crew path>
  local other slug
  slug="$(crew_slug_of "$1")"
  for other in "${1%/*}"/*/; do
    other="${other%/}"
    [[ "$other" != "$1" && "$(crew_slug_of "$other")" == "$slug" ]] && return 0
  done
  return 1
}
crew_slug_of() { sed 's/[^A-Za-z0-9]/-/g' <<<"$1"; }
crew_tmp_dir() { printf '/tmp'; }

# .what = delete each trace of one crew
crew_traces_del() { crew_traces_get "$@" | xargs -0 -r rm -rf --; }

######################################################################
# .what = what is left of a crew on this grove, one line each; naught where none is
# usage: crew_left_get <facts dir> <kind> <path> <unit> <branch> <git entry> [<role>…]
# .why each read that fails is a line of its own: "could not read" is never "naught"
######################################################################
crew_left_get() {
  local d="$1" path="$3" unit="$4" branch="$5" entry="$6" org repo tree frozen clone gd rc half file
  shift 6
  org="$(grove_backup_unit_field "$unit" org)" repo="$(grove_backup_unit_field "$unit" repo)" tree="${path##*/}"
  frozen="$(grove_backup_frozen_dir "$org" "$repo" "$tree")"
  clone="$(grove_backup_seat_home)/git/$org/$repo"
  if grove_facts_get "$d" "$path"; then
    awk -F'\t' '$1 == "P" { print "a process: pid " $3 ", " substr($7, 1, 80) } $1 == "S" { print "a window: " $6 }' "$d/lines"
  else
    echo "could not read: $CREW_FACTS_WHY"
  fi
  grove_backup_frozen_path_is_taken "$path" && echo "its dir: $path"
  [[ -e "$frozen" || -L "$frozen" ]] && echo "its packed copy: $frozen"
  gd="$clone/.git/worktrees/$entry"
  [[ -n "$entry" && -f "$gd/gitdir" && "$(<"$gd/gitdir")" == "$path/.git" ]] && echo "its worktree entry: $gd"
  if [[ -n "$branch" && -d "$clone" ]]; then
    grove_backup_git "$clone" show-ref --verify --quiet "$branch"
    rc=$?
    [[ "$rc" -eq 0 ]] && echo "its branch: $branch"
    [[ "$rc" -gt 1 ]] && echo "could not read: the branches of $clone"
  fi
  for half in "$unit" "$unit/actors"; do
    file="$(grove_backup_mark_file "$half")"
    [[ -e "$file" ]] && echo "a mark of its last backup: $file"
  done
  crew_traces_get "$path" "$@" | while IFS= read -r -d '' file; do echo "a trace: $file"; done
  return 0
}
