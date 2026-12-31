#!/usr/bin/env bash
######################################################################
# .what = delete claude's /rewind file checkpoints from transcripts that
#         are already on disk: each `file-history-snapshot` line, plus
#         the `file-history/<session>/` backup copies beside them
#
# .why  = each turn rewrites a snapshot of every file the session has
#         touched, so one long session can carry a gigabyte of them.
#         no crew uses /rewind; the 5.3.brains settings key turns new
#         ones off, and this clears the ones already written. the
#         conversation, its tool calls, and its edits stay
#
# usage:
#   rhx brains.claude.checkpoints.del                                 # plan: every transcript, sizes only
#   rhx brains.claude.checkpoints.del --mode apply                    # prune every idle transcript
#   rhx brains.claude.checkpoints.del --file <x.jsonl> --mode apply --keep-backup   # one transcript, a .bak kept
#   rhx brains.claude.checkpoints.del --under /home/camper/git --idle-min 120
#   rhx brains.claude.checkpoints.del --file <x.jsonl> --check        # prove a pruned file vs its .bak
#
# guarantee:
#   - plan by default; writes only with --mode apply
#   - every line it keeps is byte-equal to the source: lines are dropped by
#     their exact prefix, never re-serialized
#   - a transcript is pruned only when each of these is true, else it is skipped and named:
#     · no process has it open, and its last write is over --idle-min ago
#     · the prefix count equals jq's count of file-history-snapshot + -delta entries
#     · the result parses as one json value per line, with the expected line count
#   - the swap is a rename in the same dir; mode and mtime are carried over
#   - `file-history/<session>/` is deleted only for a session that is idle too
#   - exit 0 = done · 1 = a transcript failed its check · 2 = bad input
######################################################################
set -uo pipefail

under="$HOME/git"
file=""
mode="plan"
idle_min=60
keep_backup=0
while [[ $# -gt 0 ]]; do
  case "$1" in
    --under) under="${2:-}"; shift 2 ;;
    --file) file="${2:-}"; shift 2 ;;
    --mode) mode="${2:-}"; shift 2 ;;
    --idle-min) idle_min="${2:-}"; shift 2 ;;
    --keep-backup) keep_backup=1; shift ;;
    --check) mode="check"; shift ;;
    # absorb harness-injected args; `rhx <skill>` prepends --repo/--role/--skill
    --repo|--role|--skill) shift 2 ;;
    -h|--help) sed -n '2,31p' "$0"; exit 0 ;;
    *) echo "✋ ConstraintError: unknown arg '$1'" >&2; echo "   fix: rhx brains.claude.checkpoints.del --help" >&2; exit 2 ;;
  esac
done

[[ "$mode" == plan || "$mode" == apply || "$mode" == check ]] || { echo "✋ ConstraintError: --mode is plan or apply" >&2; exit 2; }
[[ "$idle_min" =~ ^[0-9]+$ ]] || { echo "✋ ConstraintError: --idle-min is a whole number of minutes" >&2; exit 2; }
command -v jq >/dev/null || { echo "✋ ConstraintError: jq is absent" >&2; echo "   fix: rhx grove.provision --what 5.3.brains --mode apply" >&2; exit 2; }

# both checkpoint entry kinds: a snapshot of every touched file, and a delta per edit; each
# points into file-history/<session>/, so once those backups go, a kept line would dangle
prefix=(-e '{"type":"file-history-snapshot"' -e '{"type":"file-history-delta"')
jq_is_checkpoint='select(.type == "file-history-snapshot" or .type == "file-history-delta")'

# --check: prove a pruned transcript is its .bak minus the checkpoint lines, byte for byte
if [[ "$mode" == check ]]; then
  [[ -f "$file" && -f "$file.bak" ]] || { echo "✋ ConstraintError: --check needs --file <x.jsonl> with x.jsonl.bak beside it" >&2; exit 2; }
  echo "🐢 lets dive in 🫧"
  echo ""
  echo "🐚 brains.claude.checkpoints.del --check --file $file"
  same=0; cmp -s <(grep -v -F "${prefix[@]}" "$file.bak") "$file" && same=1
  parse=0; jq -e -c 'true' "$file" > /dev/null 2>&1 && parse=1
  left="$(grep -c -F "${prefix[@]}" "$file")"
  kinds="$(jq -r '.type // "?"' "$file" 2>/dev/null | sort | uniq -c | sort -rn | awk '{ printf "%s%s=%s", (NR>1 ? " · " : ""), $2, $1 }')"
  echo "   ├─ byte-equal to .bak minus checkpoint lines: $([[ $same == 1 ]] && echo yes ✔ || echo NO ✋)"
  echo "   ├─ every line parses: $([[ $parse == 1 ]] && echo yes ✔ || echo NO ✋)"
  echo "   ├─ checkpoint lines left: $left"
  echo "   └─ entries kept: $kinds"
  [[ $same == 1 && $parse == 1 && $left == 0 ]] || exit 1
  exit 0
fi

# the transcripts in scope: one --file, or every claude projects dir under --under plus ~/.claude
if [[ -n "$file" ]]; then
  [[ -f "$file" && "$file" == *.jsonl ]] || { echo "✋ ConstraintError: --file '$file' is not a .jsonl transcript" >&2; exit 2; }
  files=("$(realpath "$file")")
else
  [[ -d "$under" ]] || { echo "✋ ConstraintError: --under '$under' is not a dir" >&2; exit 2; }
  mapfile -t files < <(
    # skip node_modules and .git: millions of entries, and never a transcript inside
    find "$under" \( -name node_modules -o -name .git \) -prune -o \
      -path '*/.agent/.actors/*/brain/.claude/projects/*' -type f -name '*.jsonl' -print 2>/dev/null
    find "$HOME/.claude/projects" -type f -name '*.jsonl' 2>/dev/null
  )
fi

# every transcript a process has open right now; a live session is never touched
declare -A live=()
while IFS= read -r p; do live["$p"]=1; done < <(find /proc/[0-9]*/fd -lname '*.jsonl' -printf '%l\n' 2>/dev/null | sort -u)

is_idle() {
  local f="$1"
  [[ -z "${live[$f]:-}" ]] || return 1
  [[ -z "$(find "$f" -mmin "-$idle_min" -print 2>/dev/null)" ]]
}

echo "🐢 $([[ $mode == plan ]] && echo "heres the wave..." || echo "cowabunga!")"
echo ""
echo "🐚 brains.claude.checkpoints.del --mode $mode --idle-min $idle_min$([[ -n $file ]] && echo " --file $file" || echo " --under $under")"

n_files=0; n_with=0; n_pruned=0; n_live=0; n_failed=0
bytes_lines=0; bytes_backups=0; bytes_live=0
declare -a failed=()

echo "   ├─ found ${#files[@]} transcripts; read each…"
for f in "${files[@]}"; do
  n_files=$((n_files + 1))
  (( n_files % 250 == 0 )) && echo "   │  • $n_files of ${#files[@]}"
  snap_bytes="$(grep -F "${prefix[@]}" "$f" 2>/dev/null | awk '{ s += length($0) + 1 } END { print s + 0 }')"
  sid="$(basename "$f" .jsonl)"
  hist="$(dirname "$(dirname "$f")")/../file-history/$sid"
  hist_bytes=0
  [[ -d "$hist" ]] && hist_bytes="$(du -sb "$hist" 2>/dev/null | cut -f1)"
  (( snap_bytes > 0 || hist_bytes > 0 )) || continue
  n_with=$((n_with + 1))

  if ! is_idle "$f"; then n_live=$((n_live + 1)); bytes_live=$((bytes_live + snap_bytes + hist_bytes)); continue; fi
  bytes_lines=$((bytes_lines + snap_bytes)); bytes_backups=$((bytes_backups + hist_bytes))
  [[ "$mode" == apply ]] || continue

  # the file-history backups of an idle session: no transcript line points a live reader at them
  [[ -d "$hist" ]] && rm -rf -- "$hist"
  (( snap_bytes > 0 )) || { n_pruned=$((n_pruned + 1)); continue; }

  # prove the prefix finds exactly the snapshot entries, and no others
  lines_all="$(wc -l < "$f")"
  by_prefix="$(grep -c -F "${prefix[@]}" "$f")"
  by_jq="$(jq -r "$jq_is_checkpoint | 1" "$f" 2>/dev/null | wc -l)"
  if [[ "$by_prefix" != "$by_jq" ]]; then
    failed+=("$f — prefix found $by_prefix checkpoint lines, jq found $by_jq; left untouched")
    n_failed=$((n_failed + 1)); continue
  fi

  # write the kept lines beside the source, then check them before the swap
  tmp="$(mktemp "$(dirname "$f")/.$sid.prune.XXXXXX")" || { failed+=("$f — could not create a temp file beside it"); n_failed=$((n_failed + 1)); continue; }
  grep -v -F "${prefix[@]}" "$f" > "$tmp"
  lines_kept="$(wc -l < "$tmp")"
  if (( lines_kept != lines_all - by_prefix )) || ! jq -e -c 'true' "$tmp" > /dev/null 2>&1; then
    rm -f -- "$tmp"
    failed+=("$f — the result had $lines_kept lines, want $((lines_all - by_prefix)), or a line failed to parse; left untouched")
    n_failed=$((n_failed + 1)); continue
  fi

  # the session may have woken while this ran; a write since the check means hands off
  if ! is_idle "$f"; then rm -f -- "$tmp"; n_live=$((n_live + 1)); continue; fi

  chmod --reference="$f" "$tmp"; touch -r "$f" "$tmp"
  [[ $keep_backup -eq 1 ]] && cp -p -- "$f" "$f.bak"
  mv -f -- "$tmp" "$f"
  n_pruned=$((n_pruned + 1))
done

echo "   ├─ transcripts scanned: $n_files · with checkpoints: $n_with · live, skipped: $n_live"
echo "   ├─ checkpoint lines: $(numfmt --to=iec "$bytes_lines")"
echo "   ├─ file-history backups: $(numfmt --to=iec "$bytes_backups")"
echo "   ├─ in live sessions, left alone: $(numfmt --to=iec "$bytes_live")"
if [[ "$mode" == plan ]]; then
  echo "   └─ plan only; no change"
  echo ""
  echo "🥥 try one first: rhx brains.claude.checkpoints.del --file <x.jsonl> --mode apply --keep-backup"
  exit 0
fi
echo "   ├─ pruned: $n_pruned$([[ $keep_backup -eq 1 ]] && echo " (a .bak kept beside each)")"
if [[ $n_failed -gt 0 ]]; then
  echo "   └─ ✋ $n_failed left untouched, each failed a check:"
  for m in "${failed[@]}"; do echo "      • $m"; done
  exit 1
fi
echo "   └─ every pruned transcript passed its line count and json check ✔"
