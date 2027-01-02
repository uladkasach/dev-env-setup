#!/usr/bin/env bash
######################################################################
# .what = the rules of a freeze and a rethaw, pure: facts in, one answer out. no process, no git, no bucket
#
# .why apart from the acts: each rule here decides whether a crew is touched, so each is tested as a list of
#   cases, with no grove
# .why SOURCED, never run: it declares alone
#
# .the facts of one crew, one json object (crew_facts_get builds it):
#   name org repo tree kind path now · tier beside beside_branch · branch head_sha · modules lockfile self
#   clones[]  crashed[]  { pid, role, session, config_dir, status, status_at, started_at, entrypoint, mode, enroll, socket }
#   windows[]            { role, command, socket, name, key, active }     key = when a key was last struck there, 0 = never
#   signs                { conversation, git }     when each last moved, in secs; asked where no clone runs
#   put_down  packed     { at, by, idle_since }, or null · the record beside its packed files, or null
#   unread[]             { pid, args }                             a clone that runs with no record of its own
#   processes[] strays[] { pid, start, rss, why, args }  · keyrack[] pids
#   history              the newest conversation a human typed in, or null
#   record  record_why   the crew's own record, or why it cannot be read
#   in_way               files with no git sit where a frozen crew had its dir
######################################################################

# how long after a key was struck a window still counts as one a human types in, for a freeze by name
FREEZE_TYPED_WAIT_SECS=600
# the commands a window shows where its shell is at rest
FREEZE_SHELLS='^-?(bash|zsh|sh|dash|ksh|fish)$'

# .what = a tier's place on the ladder, from the top down; rc 1 = no tier
freeze_tier_rank() {
  case "$1" in live) printf 0 ;; warm) printf 1 ;; cool) printf 2 ;; cold) printf 3 ;; deep) printf 4 ;; *) return 1 ;; esac
}

######################################################################
# .what = the steps from a tier down to another, one per line; naught where there is none to take
# usage: freeze_steps_of <tier> <target> <put down, and no process of it left: true|false>
# .why warm leads each walk of a crew whose dir is here: it writes the record and ends what the crew left in
#   ram, and a crew with no clone may still owe both. where neither is owed it changes naught
######################################################################
freeze_steps_of() {
  local tier="$1" target="$2" settled="$3" from into step rank
  from="$(freeze_tier_rank "$tier")" && into="$(freeze_tier_rank "$target")" || return 1
  [[ "$from" -gt "$into" ]] && return 0
  [[ "$from" -eq "$into" && ( "$settled" == true || "$from" -ge 3 ) ]] && return 0
  [[ "$from" -le 2 ]] && from=0
  for step in warm cool cold deep; do
    rank="$(freeze_tier_rank "$step")"
    [[ "$rank" -gt "$from" && "$rank" -le "$into" ]] && printf '%s\n' "$step"
  done
  return 0
}

######################################################################
# .what = the steps from a tier back up to another, one per line; naught where there is none to take
# usage: rethaw_steps_of <into: warm|live>     the facts of one crew on stdin, with `owed`, the seats that are not up
# .why one road from every tier: a crew at deep is fetched, and then it is a crew at cold, and so on up
# .why `finish` apart from the lay: a crew laid whole whose word to the bucket was refused goes on from there
# .why no install under a clone that runs: the packages are its own to move by then
######################################################################
rethaw_steps_of() {
  jq -r --arg into "$1" '
    (if   .tier == "deep" then ["fetch", "lay", "finish", "install"]
     elif .tier == "cold" or .tier == "rethaw unfinished" then ["lay", "finish", "install"]
     else (if .finish then ["finish"] else [] end) + (if .tier != "live" and (.install_begun or (.lockfile and (.modules | not))) then ["install"] else [] end) end)
    + (if $into == "live" and (.owed | length) > 0 then ["boot"] else [] end) | .[]'
}

######################################################################
# .what = the seats of a crew that are not up: a clone that is to run and does not, a window that is not open
# usage: rethaw_owed_of <seats: a json list>     the facts of one crew on stdin → a json list
######################################################################
rethaw_owed_of() {
  jq -c --argjson seats "$1" '
    ([.clones[] | select(.entrypoint == "cli") | .role]) as $up | ([.windows[].role]) as $open
    | [$seats[] | select(.role as $r | if .ran then ($up | index($r)) == null else ($open | index($r)) == null and ($up | index($r)) == null end)]'
}

# .what = the cause both verbs give where files that are no crew's sit at a frozen one's path: a jq word
FREEZE_IN_WAY_DEF='
  def in_way_cause($f; $again): { what: "files that are no crew sit where \($f.name) had its dir: \($f.path)", fix: ["look at them, then move them aside: mv \($f.path) \($f.path).aside", "then: \($again)"] };'

######################################################################
# .what = the first cause that refuses a rethaw of one crew, or naught
# usage: rethaw_refusals_of_facts <where a fix line starts> <the clone of its repo>
#   in:  the facts of one crew on stdin, with `of`, the record it comes back by, and what the clone says of its
#        branch: `tip`, the commit it is at there, and `out_at`, another tree that has it checked out
#   out: { "what": "…", "fix": ["…"] }, or naught
# .why each is asked before the first act: a crew refused is as it was
######################################################################
rethaw_refusals_of_facts() {
  jq -c --arg at "$1" --arg clone "$2" --arg shells "$FREEZE_SHELLS" "$FREEZE_IN_WAY_DEF"'
    def cause($what; $fix): { what: $what, fix: $fix };
    def on: if . == null then "on no branch" else ltrimstr("refs/heads/") end;
    def brief: if length > 80 then .[0:77] + "…" else . end;
    . as $f | .name as $n
    | "\($at) rhx git.tree.rethaw --name \($n) --mode apply" as $again
    | ($f.of.branch // null) as $branch
    | first(
      (select($f.kind == "orphan")
        | cause("\($n) has no git of its own, so none was ever frozen, and no record says who worked there"; ["open it by hand: rhx duct.open --on duct:///\($f.tree)/mechanic"])),
      (select($f.tier == "restore unfinished")
        | cause("a restore of \($n) was cut, and laid it in part"; ["finish it first: \($at) rhx git.tree.backup.restore --from <its grove> --of \($f.org)/\($f.repo) --tree \($f.tree)"])),
      (select($f.record_why != null)
        | cause("the record of its last freeze cannot be read: \($f.record_why)"; ["it sits at \($f.record_file). move it aside, then run this again"])),
      (select($f.in_way) | in_way_cause($f; $again)),
      # one that a freeze put down wakes, and the caller names the other; one that no freeze put down is in the way
      (select($f.beside != "none" and $f.git_dir != null and $f.put_down == null)
        | cause("another tree sits at \($n)'"'"'s path";
            ["there now: \($f.branch | on), \(if ($f.clones | length) == 0 then "no clone up" else "\($f.clones | length) of its clones up" end)",
             "frozen: \($f.beside_branch | on), at \($f.beside)",
             "move the one that is there, then call both back"]
            + [([$f.windows[] | "rhx duct.stop --on duct:///\($f.tree)/\(.role)"]
                + ["git -C \($clone) worktree move \($f.path) \($f.path)-2", "\($at) rhx git.tree.rethaw --name \($n)-2 --mode apply", $again])[] | "\t\(.)"])),
      (select((["deep", "cold", "rethaw unfinished"] | index($f.tier)) != null and $branch != null and $f.tip != null and $f.tip != $f.of.head_sha)
        | cause("its branch moved since it was frozen: \($branch | on) was at \($f.of.head_sha[0:12]), and is at \($f.tip[0:12])";
            ["give what is there now a name of its own: git -C \($clone) branch -m \($branch | on) \($branch | on)-2", "then: \($again)"])),
      (select((["deep", "cold", "rethaw unfinished"] | index($f.tier)) != null and $branch != null and $f.out_at != null)
        | cause("its branch \($branch | on) is checked out in another tree: \($f.out_at)"; ["check out another branch there, then: \($again)"])),
      ($f.windows[] | select((.command | test($shells) | not) and (.role as $r | any($f.owed[]; .ran and .role == $r)))
        | cause("its \(.role) runs a command, where its clone would come back: `\(.command | brief)`"; ["once it ends, run this again, from a window that is not the crew'"'"'s"])),
      empty)'
}

######################################################################
# .what = who works where: the processes, the clones, and the windows of each crew named
# usage: crew_lines_of <facts dir> <self pid>
#   in, one tab-separated file each, under <facts dir>:
#     crews    path · the tree's name as tmux writes it (`.` and `:` as `_`)
#     procs    pid · parent · start · rss kb · comm       args     pid · command line
#     env      pid · TMUX|TMUX_PANE · value               cgroups  pid · its leaf
#     places   pid · cwd|fd|exe · path
#     panes    server pid · pane · session · pane pid · start path · current path · command · socket · last active
#     clientsserver pid · session · last key · opened
#     records  file · pid · start · status · status at · started at · entrypoint · session · tmux
#   out, tab-separated:
#     P path pid crew|stray|keyrack rss why args start
#     C path live|crashed pid role session config_dir status status_at started_at entrypoint socket
#     U path pid args
#     S path role command socket session last-key last-active
#     X path                                    this very command runs from within that crew
#
# 🛑 .why a process is the crew's only by proof: it works in the tree, and it sits in the scope of a window of
#   the crew, or its environment names one, or it descends from one. one that init adopted, with no window,
#   login, or service of its own, is a leftover of the crew. every other one is a stray, and refuses the freeze
# .why the tmux server is never the crew's, whichever crew began it: it has every crew's windows
# .why in bulk: one read of the process table answers for one crew or four hundred
######################################################################
crew_lines_of() {
  local d="$1"
  LC_ALL=C awk -F'\t' -v OFS='\t' -v self="$2" -v shells="$FREEZE_SHELLS" '
    function crew_at(p) {
      sub(/ \(deleted\)$/, "", p)
      while (p != "" && p != "/") { if (p in crew) return p; sub(/\/[^\/]*$/, "", p) }
      return ""
    }
    # the window a process hangs from: its own scope, then its environment, then its parents
    function pane_of(p,   n, key) {
      for (n = 0; n < 64 && p > 1 && (p in ppid); n++) {
        if (p in panepid) return panepid[p]
        if (cg[p] in scope) return scope[cg[p]]
        key = server[p] ":" pane[p]
        if (key in alive) return key
        p = ppid[p]
      }
      return ""
    }
    # the top of a process that init adopted, or 0 where its parents lead elsewhere
    function top_of(p,   n) {
      for (n = 0; n < 64 && (p in ppid); n++) {
        if (ppid[p] <= 1 || comm[ppid[p]] == "systemd" || comm[ppid[p]] == "init") return p
        p = ppid[p]
      }
      return 0
    }
    function owned(p) { return cg[p] ~ /^session-.*\.scope$/ || (cg[p] ~ /\.service$/ && cg[p] !~ /^user@/) }
    function last_of(s) { sub(/^.*\//, "", s); return s }

    part == "crews"   { crew[$1] = $2; next }
    part == "procs"   { ppid[$1] = $2 + 0; start[$1] = $3; rss[$1] = $4; comm[$1] = $5; next }
    part == "args"    { args[$1] = $2; next }
    part == "env"     { if ($2 == "TMUX_PANE") pane[$1] = $3; else { split($3, t, ","); server[$1] = t[2] } next }
    part == "cgroups" { cg[$1] = $2; next }
    part == "clients" { k = $1 ":" $2; if ($3 > $4 && $3 > typed[k]) typed[k] = $3; next }
    part == "panes"   {
      key = $1 ":" $2; alive[key] = 1; panepid[$4] = key; panesocket[key] = $8; panesession[key] = $3
      # a window that has just opened is in the scope of the server until systemd moves it: that one is no window'"'"'s own
      if (cg[$4] ~ /^tmux-spawn-.*\.scope$/ && cg[$4] != cg[$1]) scope[cg[$4]] = key
      name = $3; sub(/\/.*$/, "", name)
      c = crew_at($5); if (c == "" || crew[c] != name) c = crew_at($6)
      if (c == "" || $3 !~ /\/./ || crew[c] != name) next
      panecrew[key] = c
      s = c SUBSEP $1 SUBSEP $3
      if ($9 > active[s] + 0) active[s] = $9
      if (!(s in seat)) { seats[++nseats] = s; seat[s] = $7; seatsocket[s] = $8 }
      # a seat with two panes shows the one at work
      else if (seat[s] ~ shells) seat[s] = $7
      next
    }
    part == "places"  {
      c = crew_at($3); if (c == "") next
      if (!((c, $1) in at)) { at[c, $1] = 1; worker[++workers] = c SUBSEP $1 }
      if ($2 == "cwd") cwd[$1] = c
      next
    }
    part == "records" { if (crew_at($1) != "") record[++records] = $0; next }
    END {
      # this very command, and each parent of it
      for (p = self; p > 1 && (p in ppid) && !(p in mine); p = ppid[p]) mine[p] = 1
      for (p in mine) { if (p in cwd) inside[cwd[p]] = 1; key = pane_of(p); if (key in panecrew) inside[panecrew[key]] = 1 }
      for (c in inside) print "X", c

      # each clone, by its own record
      for (i = 1; i <= records; i++) {
        split(record[i], r, "\t"); c = crew_at(r[1]); p = r[2]
        live = (p in ppid) && start[p] == r[3] && cwd[p] == c
        if (live) recorded[p] = 1
        key = live ? pane_of(p) : ""
        s = r[9]; if (key in panesession) s = panesession[key]
        sub(/:.*$/, "", s)
        dir = r[1]; sub(/\/sessions\/[^\/]*$/, "", dir); dir = substr(dir, length(c) + 2)
        print "C", c, (live ? "live" : "crashed"), p, (s ~ /\/./ ? last_of(s) : ""), r[8], dir, r[4], r[5], r[6], r[7], (key in panesocket ? panesocket[key] : "")
      }

      for (p in comm) if (comm[p] ~ /^claude/) launches[ppid[p]] = 1
      for (i = 1; i <= workers; i++) {
        split(worker[i], w, SUBSEP); c = w[1]; p = w[2]
        if (!(p in ppid) || (p in mine) || comm[p] ~ /^tmux: server/) continue
        if (args[p] ~ /startKeyrackDaemon/) { print "P", c, p, "keyrack", rss[p], "", args[p], start[p]; continue }
        key = pane_of(p); top = top_of(p); why = ""
        if (key != "" && !(key in panecrew)) why = "of another window, " panesession[key]
        else if (key != "" && panecrew[key] != c) why = "of another crew, " last_of(panecrew[key])
        else if (key == "" && (owned(p) || (top && owned(top)))) why = "of a login or a service"
        else if (key == "" && !top) why = "of no window of this crew"
        print "P", c, p, (why == "" ? "crew" : "stray"), rss[p], why, args[p], start[p]
        # a clone with no record: its conversation cannot be told
        if (why != "" || (comm[p] !~ /^claude/ && args[p] !~ /^([^ ]*\/)?claude( |$)/)) continue
        # pnpm starts claude by a shell of its own, which waits on it: that claude is the clone, and is judged by itself
        if (p in launches && args[p] ~ /^([^ ]*\/)?(ba|da|z)?sh /) continue
        for (q = p; q > 1 && (q in ppid) && !(q in recorded); q = ppid[q]) ;
        if (!(q in recorded)) print "U", c, p, args[p]
      }

      # a daemon that works elsewhere may still run from the packages of a crew: its command line says whose
      for (p in args) if (args[p] ~ /startKeyrackDaemon/ && match(args[p], /\/[^ ]*\/node_modules\//)) {
        c = crew_at(substr(args[p], RSTART, RLENGTH - 1))
        if (c != "" && !((c, p) in at)) print "P", c, p, "keyrack", rss[p], "", args[p], start[p]
      }

      for (i = 1; i <= nseats; i++) { s = seats[i]; split(s, w, SUBSEP); print "S", w[1], last_of(w[3]), seat[s], seatsocket[s], w[3], typed[w[2] ":" w[3]] + 0, active[s] + 0 }
    }' \
    part=crews "$d/crews" part=procs "$d/procs" part=args "$d/args" part=env "$d/env" part=cgroups "$d/cgroups" \
    part=panes "$d/panes" part=clients "$d/clients" part=places "$d/places" part=records "$d/records"
}

######################################################################
# .what = the seats a rethaw brings back, one per duct: the first of these that has one for it (F28)
#   1. a clone that runs
#   2. one the crew's record names already, so a freeze cut after its first clone ended still has both. a
#      clone that began since that record, and crashed, goes ahead of it: it is the one that was open last
#   3. a clone that crashed
#   4. where none of those has a conversation: the newest one a human typed in, as `mechanic`
#   and each window with a shell alone, as itself
# usage: crew_seats_of   the facts of one crew on stdin → a json list
# .why a headless clone never counts: a reviewer names the duct of the mechanic that began it
######################################################################
crew_seats_of() {
  jq -c '
    .tree as $tree
    | ((.record.put_down.at // null) | if . == null then 0 else fromdateiso8601 * 1000 end) as $since
    | def seat: { role, ran: true, session, config_dir, mode, enroll: (.enroll // []),
                  tmux: (if .socket == null then null else { socket, session: "\($tree)/\(.role)" } end) };
      def by_role: [.[] | select(.entrypoint == "cli" and .role != "")] | group_by(.role) | [.[] | max_by(.started_at) | { key: .role, value: . }] | from_entries;
      (.clones | by_role) as $live | (.crashed | by_role) as $crashed
    | ([(.record.seats // [])[] | { key: .role, value: (. + { mode: (.mode_was // .mode) } | del(.mode_was)) }] | from_entries) as $prior
    | ([.windows[] | { key: .role, value: { role, ran: false, session: null, config_dir: null, mode: null, enroll: [], tmux: { socket, session: "\($tree)/\(.role)" } } }] | from_entries) as $shell
    | [([$live, $prior, $crashed, $shell] | add | keys_unsorted | unique)[] as $r
       | if   $live[$r] != null then ($live[$r] | seat)
         elif $crashed[$r] != null and $crashed[$r].started_at > $since and $prior[$r] != null then ($crashed[$r] | seat)
         elif $prior[$r] != null and $prior[$r].ran then $prior[$r]
         elif $crashed[$r] != null then ($crashed[$r] | seat)
         else ($prior[$r] // $shell[$r]) end] as $seats
    | if any($seats[]; .ran) or .history == null then $seats
      else [(.history + { role: "mechanic", socket: null } | seat)] + [$seats[] | select(.role != "mechanic")] end'
}

######################################################################
# .what = when a crew last showed a sign of work, in secs since 1970, or null where naught says: a jq word
#
# .why never by its files: a tool touches those of a crew no one has looked at for days
# .why a crew that was put down keeps the sign it had by then: claude writes to its conversation as it ends, and
#   each verb leaves a trace of its own, so what is there since says when it was put down, and no more
# .why a window counts only where no clone runs: a laptop that opens its tabs again looks at every crew at once
######################################################################
FREEZE_SIGN_DEF='
  def at_work: .status == "busy" or .status == "shell" or .entrypoint != "cli";
  def sign:
    def secs: if . == null then null else fromdateiso8601 end;
    def newest: [.[] | select(. != null and . > 0)] | max;
    if .tier == "cold" or .tier == "freeze unfinished" then (.packed.put_down // {} | .idle_since // .at | secs)
    elif (.clones | length) > 0 then [.clones[] | (.status_at // .started_at) / 1000] | newest
    elif .put_down != null then [(.put_down | .idle_since // .at | secs), .signs.git, .windows[].active] | newest
    else [.signs.conversation, .signs.git, (.crashed[].status_at // null | if . == null then null else . / 1000 end), .windows[].active] | newest end;'

# a turn that has run for this long is one a sweep asks about, by name
FREEZE_TURN_LONG_SECS=172800

# how long a crew sits still before a sweep with no tier named takes it to cold, and then to deep
FREEZE_AGE_COLD_DAYS=3
FREEZE_AGE_DEEP_DAYS=14

######################################################################
# .what = what a sweep does with each crew of a grove
# usage: freeze_class_of_facts <into | age> <idle for, in secs> <names to skip: a json list>
#   age: the tier is by how long the crew sat still, cold, or deep past FREEZE_AGE_DEEP_DAYS
#   in:  the facts of one crew per line · out: the same, each with
#          idle    how long since its last sign of work, in secs, or null
#          target  how far down it goes: a repo'"'"'s own clone stays on its grove, so to warm at most
#          class   go · skipped · own · orphan · down (there already) · work · young (idle for less) · unread
# .why `go` is no promise: what refuses a crew is asked of it by name, as any freeze asks
# .why a turn of days is `go`: it refuses, and so a human hears of it. a short one is work, and is left alone
######################################################################
freeze_class_of_facts() {
  jq -c --arg into "$1" --argjson wait "$2" --argjson skip "$3" --argjson long "$FREEZE_TURN_LONG_SECS" --argjson deep "$(( FREEZE_AGE_DEEP_DAYS * 86400 ))" "$FREEZE_SIGN_DEF"'
    def rank: { live: 0, warm: 1, cool: 2, cold: 3, deep: 4 }[.];
    . as $f
    | (sign | if . == null then null else [$f.now - ., 0] | max | floor end) as $idle
    | (if $into != "age" then $into elif ($idle // 0) >= $deep then "deep" else "cold" end) as $due
    | (if .kind == "clone" and ($due | rank) > 1 then "warm" else $due end) as $target
    | ((.clones + .unread + .processes + .windows | length) == 0) as $quiet
    | [.clones[] | select(at_work) | $f.now - (.status_at // .started_at) / 1000] as $turns
    | (.tier | rank) as $at | ($target | rank) as $to
    | . + { idle: $idle, target: $target, class: (
        if any($skip[]; . == $f.name or . == $f.tree or . == "\($f.org)/\($f.tree)") then "skipped"
        elif .why != null then "unread"
        elif .self then "own"
        elif .kind == "orphan" then "orphan"
        elif .tier == "none" then "down"
        elif .tier == "rethaw unfinished" or .tier == "restore unfinished" then "go"
        # a freeze that was cut was on its way to cold: a sweep that goes there finishes it
        elif .tier == "freeze unfinished" then (if $to >= 3 then "go" else "down" end)
        elif $at != null and $at >= $to and ($at >= 3 or $quiet or ($at > $to and .put_down != null)) then "down"
        elif (.unread | length) > 0 or any(.clones[]; (at_work | not) and .status != "idle" and .status != "waiting") then "unread"
        elif any($turns[]; . < ([$long, $wait] | max)) then "work"
        elif ($turns | length) > 0 then "go"
        elif $idle == null then "unread"
        elif $idle < $wait then "young"
        else "go" end) }'
}

######################################################################
# .what = the disk a set of crews gives back at least, in bytes
# usage: iron_of_set <users> <weights> <own>     the set on stdin
#   users    package · tree         each package a tree'"'"'s node_modules links, by its name and version
#   weights  package · shared · alone, in bytes: what one copy has in pnpm'"'"'s cache, and what each tree has apart
#   own      tree · bytes           its files, less node_modules
#   stdin    tree · yes|no          yes = its files go too, no = its packages alone
# .why a shared part counts once, and only where no tree outside the set has it: pnpm links each file of it from
#   one cache, so it goes with its last user
######################################################################
iron_of_set() {
  awk -F'\t' '
    part == "set"     { set[$1] = $2; next }
    part == "weights" { shared[$1] = $2; alone[$1] = $3; next }
    # asked with `in` first: awk makes an entry of a name it is asked for
    part == "own"     { if (($1 in set) && set[$1] == "yes") sum += $2; next }
    part == "users"   { if ($2 in set) { sum += alone[$1]; inside[$1] = 1 } else outside[$1] = 1 }
    END { for (p in inside) if (!(p in outside)) sum += shared[p]; printf "%.0f\n", sum }' \
    part=set - part=weights "$2" part=own "$3" part=users "$1"
}

######################################################################
# .what = the first cause that refuses a freeze of one crew into a tier, or naught
# usage: freeze_refusals_of_facts <target> <where a fix line starts>
#   in:  { "facts": <the facts of one crew>, "engine": [{ "what", "fix": [] }…] }, on stdin. `engine` = what no
#        pack carries (grove_backup_frozen_refusals), asked only for cold and below
#   out: { "what": "…", "fix": ["…"] }, or naught
# .why the first alone: one line a human acts on, in the order that costs a crew least to cure
# .why every one is asked before the first act: a crew refused is as it was
######################################################################
freeze_refusals_of_facts() {
  jq -c --arg into "$1" --arg at "$2" --argjson wait "$FREEZE_TYPED_WAIT_SECS" --arg shells "$FREEZE_SHELLS" "$FREEZE_IN_WAY_DEF"'
    def rank: { live: 0, warm: 1, cool: 2, cold: 3, deep: 4 }[.];
    def cause($what; $fix): { what: $what, fix: $fix };
    def on: if . == null then "on no branch" else ltrimstr("refs/heads/") end;
    def ago: (if . < 60 then "\(. | floor)s" elif . < 7200 then "\(. / 60 | floor)m" elif . < 172800 then "\(. / 3600 | floor)h" else "\(. / 86400 | floor)d" end);
    def brief: if length > 80 then .[0:77] + "…" else . end;
    .engine as $engine | .facts as $f | $f.name as $n
    | ($into | rank) as $to | ($f.tier | rank) as $from
    | "\($at) rhx git.tree.freeze set --name \($n)" as $again
    | "\($at) rhx git.tree.rethaw --name \($n)" as $rethaw
    | ([$f.clones[] | select(.entrypoint == "cli") | .role]) as $manned
    | first(
      (select($f.kind == "orphan")
        | cause("\($n) has no git of its own, so no record of a freeze could sit with it"; ["each pass backs its files up, as they are"])),
      (select($f.tier == "rethaw unfinished")
        | cause("a rethaw of \($n) was cut, and laid it in part"; ["finish it first: \($rethaw) --mode apply"])),
      (select($f.tier == "restore unfinished")
        | cause("a restore of \($n) was cut, and laid it in part"; ["finish it first: \($at) rhx git.tree.backup.restore --from <its grove> --of \($f.org)/\($f.repo) --tree \($f.tree)"])),
      (select($f.record_why != null)
        | cause("the record of its last freeze cannot be read: \($f.record_why)"; ["it sits at \($f.record_file). move it aside, then run this again"])),
      (select($f.in_way) | in_way_cause($f; "\($again) --into \($into) --mode apply")),
      # one that never had its packages, and was never put down, reads as cool: into warm it has naught to do
      (select($from != null and $from > $to and ($f.tier != "cool" or $f.put_down != null))
        | cause("\($n) is at \($f.tier) already, below \($into)"; ["to call it back up: \($rethaw)\(if $into == "warm" then " --into warm" else "" end) --mode apply"])),
      (select($f.beside == "cold")
        | cause("another crew of this name is frozen on this grove"; ["here now: \($f.branch | on)", "frozen: \($f.beside_branch | on), at cold", "see both: \($at) rhx git.tree.freeze get --name \($n)"])),
      (select($f.beside == "deep" and $to == 4)
        | cause("another crew of this name is deep in the backup"; ["here now: \($f.branch | on)", "frozen: \($f.beside_branch | on), at deep", "this one can go as far as cold: \($again) --into cold --mode apply"])),
      (select($f.self)
        | cause("this very command runs from within \($n)"; ["run it from a window of its own: \($again) --into \($into) --mode apply"])),
      ($f.clones[] | select(.status == "busy" or .status == "shell" or .entrypoint != "cli")
        | cause("its \(if .role == "" then "clone" else .role end) is at work\(if .entrypoint != "cli" then ", with a headless clone, pid \(.pid)" elif .status == "shell" then ", with a command that runs in its shell" else ", mid-turn" end)\(if .status_at == null then "" else ", for \($f.now - .status_at / 1000 | [., 0] | max | ago)" end)"; ["once it ends, run this again"])),
      ($f.clones[] | select(.status != "idle" and .status != "waiting")
        | cause("a clone of it cannot be read: pid \(.pid) says \"\(.status // "naught" | brief)\""; ["look at it, and close it by hand"])),
      ($f.clones[] | select(.role == "")
        | cause("a clone of it sits in no window of its own: pid \(.pid)"; ["it could not come back where it was. close it by hand"])),
      ($f.unread[]
        | cause("a clone of it has no session record, so its conversation cannot be told: pid \(.pid)"; ["look at it, and close it by hand"])),
      ($f.strays[]
        | cause("a stray works in it: pid \(.pid), `\(.args | brief)`, \(.why)"; ["end it, or move it out of \($f.path), then run this again"])),
      ($f.windows[] | . as $w | select(.key > 0 and $f.now - .key < $wait)
        | select(all($f.clones[] | select(.entrypoint == "cli" and .role == $w.role); $w.key * 1000 > (.status_at // 0)))
        | cause("someone typed to its \(.role) \($f.now - .key | [., 0] | max | ago) ago\(if ($manned | index($w.role)) then ", and naught was sent" else "" end)";
            [if $wait > 600 then "send it, or clear it; by name it goes 10m after the last key" else "send it, clear it, or wait \($wait / 60 | floor)m from the last key" end])),
      ($f.windows[] | select((.command | test($shells) | not) and (.role as $r | $manned | index($r) | not))
        | cause("its \(.role) runs a command: `\(.command | brief)`"; ["once it ends, run this again"])),
      (select($to >= 2 and $f.kind == "clone")
        | cause("\($n) is the clone its trees lean on, and each provision lays it again, so it goes to warm and no lower"; ["\($again) --into warm --mode apply"])),
      (select($to >= 2 and ($f.keyrack | length) > 0)
        | cause("the keyrack daemon of every crew here runs from its packages: pid \($f.keyrack[0])"; ["start it again from ~/git/more/dev-env-setup, then unlock", "or go no lower than warm: \($again) --into warm --mode apply"])),
      (select($to >= 2 and $f.modules and ($f.lockfile | not))
        | cause("it has a node_modules, and no pnpm-lock.yaml to make it again from"; ["delete that node_modules by hand, or: \($again) --into warm --mode apply"])),
      ($engine[]? | select($to >= 3) | cause(.what; .fix + (if $from != null and $from < 3 then ["or keep it on this grove: \($again) --into cool --mode apply"] else [] end))),
      empty)'
}
