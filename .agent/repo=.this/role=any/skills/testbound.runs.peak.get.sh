#!/usr/bin/env bash
######################################################################
# .what = read how many jest runs lived on this box at once, per minute,
#         from the usage record, and name the peak
#
# .why  = a slot count or a wait bound is sized against the real peak of
#         concurrent jest runs; a guess sizes it wrong. the usage record
#         (`1.7.usage`, one sample a minute, with each process's args) has
#         the history, so the peak is a read
#
# usage:
#   rhx testbound.runs.peak.get                 # every day-file
#   rhx testbound.runs.peak.get --since 2026-11-25
#   rhx testbound.runs.peak.get --top 10        # the 10 busiest minutes
#   rhx testbound.runs.peak.get --dir D         # another record dir (a fixture)
#
# .how a run is counted, per minute sample
#   - a process whose args name jest's bin (jest/bin/jest.js, jest-cli/bin/jest.js,
#     node_modules/.bin/jest) is a run
#   - the parent of a jest worker (jest-worker processChild) is a run too: a
#     coordinator that only waits on its workers can fall under the record's
#     floor (0.5 cpu-s or 300M), while its workers clear it
#   - a jest whose parent is itself a jest run is nested, and rides its parent
#   - the union of these pids, per sample, is that minute's run count
#   - also read: the peak jest ram of one minute (rss of bins + workers), and
#     each run's life in minutes seen (p50 · p90 · p99 · max)
#
# guarantee:
#   - reads the record only; writes naught, signals no process
#   - a lower bound: a run that never cleared the floor in a minute, and had
#     no worker that did, is not seen in that minute
#   - a record with samples and no jest run reads `peak: 0`, and exits 0
#   - reads the record only through its writer: `machine_usage_record --read` for
#     the lines, `--days` for the files, `--columns` for each column's name (the
#     kind first); a name the writer no longer declares fails loud, never reads $0;
#     a P line of another width is counted, said, and left out of the peak
#   - exit 0 = read; 1 = the record's writer is unreadable; 2 = no record found,
#     or a bad arg
######################################################################
set -euo pipefail

# the record's writer owns its dir and its columns; this reader asks it for both,
#   found by this file's own location, so a worktree reads its own tree
RECORD="$(cd -- "$(dirname "${BASH_SOURCE[0]}")/../../../.." && pwd)/src/machine/machine_usage_record"
if [[ ! -r "$RECORD" ]]; then
  echo "💥 MalfunctionError: the usage record's writer is unreadable, so its columns have no declaration" >&2
  echo "   looked for: $RECORD" >&2
  echo "   fix: run this from a complete checkout of dev-env-setup" >&2
  exit 1
fi
# the kind token of each line is the token `--columns` takes: one name, both sides
KIND_B="B"
KIND_P="P"
if ! COLUMNS_P="$(bash "$RECORD" --columns "$KIND_P")" || ! COLUMNS_B="$(bash "$RECORD" --columns "$KIND_B")" \
  || ! DIR="$(bash "$RECORD" --record-dir)"; then
  echo "💥 MalfunctionError: machine_usage_record did not answer --columns or --record-dir" >&2
  echo "   ⇒ its contract is how this reader names each column; with none, no peak is read" >&2
  echo "   read why: bash $RECORD --columns P" >&2
  exit 1
fi
SINCE=""
TOP=5
while [[ $# -gt 0 ]]; do
  case "$1" in
    # a valued flag with no value stops here, named, and the fix shows the value it takes
    --dir) [[ $# -ge 2 ]] || { echo "✋ ConstraintError: --dir needs a value" >&2
             echo "   fix: rhx testbound.runs.peak.get --dir <record dir>" >&2; exit 2; } ;;&
    --since) [[ $# -ge 2 ]] || { echo "✋ ConstraintError: --since needs a value" >&2
               echo "   fix: rhx testbound.runs.peak.get --since <YYYY-MM-DD>" >&2; exit 2; } ;;&
    --top) [[ $# -ge 2 ]] || { echo "✋ ConstraintError: --top needs a value" >&2
             echo "   fix: rhx testbound.runs.peak.get --top <count of minutes>" >&2; exit 2; } ;;&
    --dir) DIR="$2"; shift 2 ;;
    --since) SINCE="$2"; shift 2 ;;
    --top) [[ "$2" =~ ^[1-9][0-9]*$ ]] || { echo "✋ ConstraintError: --top takes a count of minutes, not '$2'" >&2
             echo "   fix: rhx testbound.runs.peak.get --top <count of minutes>" >&2; exit 2; }
           TOP="$2"; shift 2 ;;
    --skill|--repo|--role) shift "$(( $# >= 2 ? 2 : 1 ))" ;;   # rhx passes these into every skill it runs
    --) shift ;;
    # the header block alone: from the first rule line to the second
    -h|--help) awk '/^#{10,}/ { n++; next } n == 1 { sub(/^# ?/, ""); print } n >= 2 { exit }' "${BASH_SOURCE[0]}"; exit 0 ;;
    *) echo "✋ ConstraintError: unknown argument '$1'" >&2
       echo "   see: rhx testbound.runs.peak.get --help" >&2; exit 2 ;;
  esac
done

# the read args the writer takes: where (a fixture's --dir) and from when
READ_ARGS=(--dir "$DIR")
[[ -n "$SINCE" ]] && READ_ARGS+=(--since "$SINCE")

# .what = a count with its noun, singular at one: `1 day-file`, `2 day-files`;
#         named args: n= one= many=
as_count() {
  local n="" one="" many="" arg
  for arg in "$@"; do
    case "$arg" in
      n=*) n="${arg#n=}" ;;
      one=*) one="${arg#one=}" ;;
      many=*) many="${arg#many=}" ;;
    esac
  done
  [[ "$n" == 1 ]] && { printf '1 %s' "$one"; return 0; }
  printf '%s %s' "${n:-0}" "$many"
}

# the day-files, as the writer names them; how it keeps them is its own
days_rc=0; DAYS="$(bash "$RECORD" --days "${READ_ARGS[@]}")" || days_rc=$?
if [[ "$days_rc" -eq 2 ]]; then
  echo "   fix: rhx testbound.runs.peak.get --help" >&2
  exit 2
fi
if [[ "$days_rc" -ne 0 ]]; then
  echo "💥 MalfunctionError: machine_usage_record --days faulted (rc $days_rc)" >&2
  echo "   read why: bash $RECORD --days ${READ_ARGS[*]}" >&2
  exit 1
fi
NDAYS=0; [[ -n "$DAYS" ]] && NDAYS="$(wc -l <<< "$DAYS")"
if [[ "$NDAYS" -eq 0 ]]; then
  echo "✋ ConstraintError: no usage record under $DIR${SINCE:+ from $SINCE on}" >&2
  echo "   fix: rhx grove.provision --what 1.7.usage --mode apply, then wait a few minutes" >&2
  exit 2
fi

# count runs per sample — each column read by the name the writer gave it; a P line
#   of another width is skipped and counted, so a format change is said, never misread
# ⚠️ a read that faults is said, never a bare `set -e` exit
if ! REPORT="$(bash "$RECORD" --read "${READ_ARGS[@]}" | awk -F'\t' -v top="$TOP" -v columns="$COLUMNS_P" -v columns_b="$COLUMNS_B" -v kind_b="$KIND_B" -v kind_p="$KIND_P" '
  function isJestBin(a) { return a ~ /(jest|jest-cli)\/bin\/jest(\.js)?( |$)/ || a ~ /node_modules\/\.bin\/jest( |$)/ }
  function isJestWorker(a) { return a ~ /jest-worker/ || a ~ /processChild\.js/ }
  BEGIN {
    ncols = split(columns, names, "\t"); for (i = 1; i <= ncols; i++) col[names[i]] = i
    nb = split(columns_b, names_b, "\t"); for (i = 1; i <= nb; i++) colb[names_b[i]] = i
    # every name this reader needs must be declared: an absent one would read $0
    need = "kind ts pid ppid args rss_mb where"; nneed = split(need, needs, " ")
    for (i = 1; i <= nneed; i++) if (!(needs[i] in col)) { print "ABSENT\t" kind_p "\t" needs[i]; exit 3 }
    if (!("kind" in colb) || !("ts" in colb)) { print "ABSENT\t" kind_b "\tkind or ts"; exit 3 }
  }
  $colb["kind"] == kind_b { samples[$colb["ts"]] = 1; next }
  $col["kind"] != kind_p { next }
  NF != ncols { skipped++; next }
  {
    ts = $col["ts"]; pid = $col["pid"]; ppid = $col["ppid"]; args = $col["args"]; rss = $col["rss_mb"]
    samples[ts] = 1
    if (isJestBin(args)) { bin[ts SUBSEP pid] = ppid; said[ts SUBSEP pid] = $col["where"] " · " substr(args, 1, 110) }
    if (isJestWorker(args)) { run[ts SUBSEP ppid] = 1; workers[ts]++ }
    if (isJestBin(args) || isJestWorker(args)) ram[ts] += rss
    if (isJestBin(args)) { runram[ts SUBSEP pid] += rss }
    if (isJestWorker(args)) { runram[ts SUBSEP ppid] += rss; runworkers[ts SUBSEP ppid]++ }
  }
  END {
    printf "SKIP\t%d\n", skipped + 0
    # a jest bin is a run unless its parent is a jest bin in that sample
    for (k in bin) {
      split(k, kk, SUBSEP)
      if ((kk[1] SUBSEP bin[k]) in bin) continue
      run[k] = 1
    }
    for (k in run) { split(k, kk, SUBSEP); runs[kk[1]]++; seen[kk[2]]++ }
    # how long a run lives: the minutes each run pid was seen
    for (p in seen) printf "LIFE\t%d\n", seen[p]
    rampeak = 0; for (ts in ram) if (ram[ts] > rampeak) { rampeak = ram[ts]; rampeakts = ts }
    printf "RAM\t%d\t%s\n", rampeak, rampeakts
    # the ram of one run (its bin + its workers), per worker, at its peak minute
    for (k in runram) {
      if (!(k in run)) continue
      w = runworkers[k] + 0
      printf "RUNRAM\t%d\t%d\t%d\n", runram[k], w, (w > 0 ? runram[k] / w : runram[k])
    }
    nsamples = 0; for (ts in samples) nsamples++
    peak = 0; nbusy = 0
    for (ts in runs) {
      nbusy++
      hist[runs[ts]]++
      if (runs[ts] > peak) peak = runs[ts]
    }
    printf "SUM\t%d\t%d\t%d\n", nsamples, nbusy, peak
    for (n = 1; n <= peak; n++) printf "HIST\t%d\t%d\n", n, hist[n] + 0
    for (ts in runs) printf "TS\t%s\t%d\t%d\n", ts, runs[ts], workers[ts] + 0
    # the runs of the busiest minute (latest of a tie), so the peak can be checked by eye
    best = ""; for (ts in runs) if (runs[ts] == peak && ts > best) best = ts
    for (k in run) {
      split(k, kk, SUBSEP)
      if (kk[1] != best) continue
      printf "RUN\t%s\t%s\n", kk[2], ((k in said) ? said[k] : "(a coordinator seen by its workers)")
    }
  }
')"; then
  # awk, never grep: a report with no ABSENT line must read as empty, not as a `set -e` exit
  absent="$(awk -F'\t' '$1 == "ABSENT" { $1 = ""; print substr($0, 2); exit }' <<< "$REPORT")"
  if [[ -n "$absent" ]]; then
    echo "💥 MalfunctionError: machine_usage_record declares no '${absent#* }' column for its ${absent%% *} lines" >&2
    echo "   ⇒ no peak was counted from its $(as_count n="$NDAYS" one=day-file many=day-files)" >&2
    echo "   read why: bash $RECORD --columns $KIND_P" >&2
    exit 1
  fi
  echo "💥 MalfunctionError: the usage record under $DIR could not be read" >&2
  echo "   ⇒ no peak was counted from its $(as_count n="$NDAYS" one=day-file many=day-files)" >&2
  echo "   read why: bash $RECORD --read ${READ_ARGS[*]}" >&2
  exit 1
fi

# .what = the utc minute of a unix second, as `2026-11-23 16:43`; named args: ts=
as_utc_minute() { date -u -d "@${1#ts=}" '+%Y-%m-%d %H:%M'; }

# .what = the p50 and p90 ram of one worker, across every run that had workers
get_one_ram_per_worker_pcts() {
  grep '^RUNRAM' <<<"$REPORT" | awk -F'\t' '$3 > 0 { print $4 }' | sort -n \
    | awk '{ a[NR] = $1 } END {
        # every run ran in band (no worker records): a fact, said so, never a line of blanks
        if (NR == 0) { print "none — no run in this record had worker records"; exit }
        print "p50 " a[int((NR + 1) / 2)] "M · p90 " a[int(NR * 0.9) + 1] "M"
      }'
}

# render
read -r _ nsamples nbusy peak < <(grep '^SUM' <<<"$REPORT")
echo "🐢 lets read the peak..."
echo ""
echo "🐚 testbound.runs.peak.get"
echo "   ├─ record: $DIR · $(as_count n="$NDAYS" one=day-file many=day-files) · $(as_count n="$nsamples" one='minute sample' many='minute samples')"
echo "   ├─ minutes with ≥1 jest run: $nbusy"
read -r _ nskipped < <(grep '^SKIP' <<<"$REPORT")
if [[ "${nskipped:-0}" -gt 0 ]]; then
  echo "   ├─ ⚠️ $(as_count n="$nskipped" one='P line' many='P lines') skipped: a width other than the $(awk -F'\t' '{ print NF }' <<< "$COLUMNS_P") columns the writer declares"
  echo "   │  ⇒ another version of machine_usage_record wrote it; the peak omits it"
fi
# a record with no jest run is a fact, not a fault: say so, and stop clean
if [[ "${peak:-0}" -eq 0 ]]; then
  echo "   └─ peak: 0 jest runs at once — no jest run cleared the floor in this record"
  exit 0
fi
echo "   ├─ peak: $(as_count n="$peak" one='jest run' many='jest runs') at once"
echo "   ├─ minutes, by runs at once"
# .what = print stdin's lines as one tree branch: `├─` each, `└─` the last;
#         named args: pad=<indent>
say_branch() { awk -v pad="${1#pad=}" '{ if (NR > 1) print pad "├─ " prior; prior = $0 } END { if (NR > 0) print pad "└─ " prior }'; }

grep '^HIST' <<<"$REPORT" \
  | awk -F'\t' '{ print $2 " at once: " $3 ($3 == 1 ? " minute" : " minutes") }' | say_branch pad='   │  '
read -r _ rampeak rampeakts < <(grep '^RAM' <<<"$REPORT")
LIVES="$(grep '^LIFE' <<<"$REPORT" | cut -f2 | sort -n)"
nlives="$(wc -l <<<"$LIVES")"
# .what = the life at a percentile; named args: q=<0..1>
pct() { awk -v n="$nlives" -v q="${1#q=}" 'NR == int((n - 1) * q) + 1 { print; exit }' <<<"$LIVES"; }
echo "   ├─ jest ram, peak of one minute: ${rampeak}M at $(as_utc_minute ts="${rampeakts:-0}") (rss of jest bins + workers)"
read -r _ rr rw rper < <(grep '^RUNRAM' <<<"$REPORT" | sort -t$'\t' -k2,2nr | awk 'NR == 1')
# a run with no worker records ran in band: it has no per-worker share to divide
per_worker_said="${rper:-0}M per worker"
[[ "${rw:-0}" -eq 0 ]] && per_worker_said="in band, no per-worker share"
echo "   ├─ one run's ram, peak: ${rr:-0}M · $(as_count n="${rw:-0}" one='worker record' many='worker records') · $per_worker_said"
echo "   ├─ ram per worker across runs: $(get_one_ram_per_worker_pcts)"
echo "   ├─ run life, in minutes seen: $(as_count n="$nlives" one=run many=runs) · p50 $(pct q=0.5) · p90 $(pct q=0.9) · p99 $(pct q=0.99) · max $(tail -n1 <<<"$LIVES")"
BUSIEST="$(grep '^TS' <<<"$REPORT" | sort -t$'\t' -k3,3nr -k2,2r || true)"
nshown="$(awk -v top="$TOP" 'NR <= top' <<<"$BUSIEST" | grep -c .)"
if [[ "$nshown" -eq 1 ]]; then
  echo "   ├─ the busiest minute (utc · runs · worker records)"
else
  echo "   ├─ the $nshown busiest minutes (utc · runs · worker records)"
fi
while IFS=$'\t' read -r _ ts n w; do
  echo "$(as_utc_minute ts="$ts") · $(as_count n="$n" one=run many=runs) · $(as_count n="$w" one='worker record' many='worker records')"
done < <(awk -v top="$TOP" 'NR <= top' <<<"$BUSIEST") | say_branch pad='   │  '
echo "   └─ the runs of the latest peak minute (pid · where · args)"
grep $'^RUN\t' <<<"$REPORT" | sort -t$'\t' -k2,2n | awk -F'\t' '{ print $2 " · " $3 }' | say_branch pad='      '
