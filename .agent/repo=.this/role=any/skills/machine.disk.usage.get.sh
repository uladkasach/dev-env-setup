#!/usr/bin/env bash
######################################################################
# .what = show where a filesystem's space goes, as a size-ranked tree
#
# .why  = `df` says HOW full a disk is; this says WHAT fills it. a flat
#         `du | sort` lists parents beside their own children, so the
#         same bytes read three times and the split stays hidden. a tree
#         opens only the dirs big enough to matter, and sums the rest
#         into one "smaller" line per parent, so every line adds up
#
# usage:
#   rhx machine.disk.usage.get                         # / , 4 deep, dirs >= 2% of the root
#   rhx machine.disk.usage.get --path /home/camper     # one subtree
#   rhx machine.disk.usage.get --depth 6 --min-pct 1   # deeper, finer
#   rhx machine.disk.usage.get --timeout 1800          # a slow disk
#
# guarantee:
#   - read-only: one `du` pass, never removes
#   - stays on the filesystem of --path (du -x)
#   - uses `sudo -n` where the seat has password-free root, so every dir
#     is counted; else counts what this user can read, and says how many
#     dirs it could not
#   - bounded by --timeout; a scan cut short is refused loud, never shown
#     as a partial tree that would under-report
#   - exit 0 = answered · 1 = du failed · 2 = bad input or timeout
######################################################################
set -uo pipefail

path="/"
depth=4
min_pct=2
timeout_secs=900
while [[ $# -gt 0 ]]; do
  case "$1" in
    --path) path="${2:-}"; shift 2 ;;
    --depth) depth="${2:-}"; shift 2 ;;
    --min-pct) min_pct="${2:-}"; shift 2 ;;
    --timeout) timeout_secs="${2:-}"; shift 2 ;;
    # absorb harness-injected args; `rhx <skill>` prepends --repo/--role/--skill
    --repo|--role|--skill) shift 2 ;;
    -h|--help) sed -n '2,28p' "$0"; exit 0 ;;
    *) echo "✋ ConstraintError: unknown arg '$1'" >&2; exit 2 ;;
  esac
done

# reject malformed input before the scan
[[ "$depth" =~ ^[0-9]+$ ]] || { echo "✋ ConstraintError: --depth is a whole number" >&2; exit 2; }
[[ "$min_pct" =~ ^[0-9]+(\.[0-9]+)?$ ]] || { echo "✋ ConstraintError: --min-pct is a number, e.g. 2 or 0.5" >&2; exit 2; }
[[ "$timeout_secs" =~ ^[0-9]+$ ]] || { echo "✋ ConstraintError: --timeout is seconds" >&2; exit 2; }
[[ -d "$path" ]] || { echo "✋ ConstraintError: --path '$path' is not a dir" >&2; exit 2; }
path="$(cd "$path" && pwd -P)"

# root reach where the seat has it, else this user's view
sudo_prefix=()
sudo -n true 2>/dev/null && sudo_prefix=(sudo -n)
reach="${sudo_prefix[*]:-$(whoami), no root}"

# one du pass, in KiB; stderr counted, not shown
errfile="$(mktemp)"
trap 'rm -f "$errfile"' EXIT
scan="$(timeout "$timeout_secs" "${sudo_prefix[@]}" du -x -k --max-depth="$depth" -- "$path" 2>"$errfile")"
rc=$?
if [[ $rc -eq 124 ]]; then
  echo "✋ ConstraintError: the scan of $path passed --timeout ${timeout_secs}s" >&2
  echo "   fix: raise --timeout, or narrow --path to a subtree" >&2
  exit 2
fi
if [[ -z "$scan" ]]; then
  echo "💥 MalfunctionError: du returned no output for $path (exit $rc)" >&2
  head -5 "$errfile" >&2
  exit 1
fi
unreadable="$(wc -l <"$errfile")"

# df line for the filesystem under --path
df_line="$(df -h --output=size,used,avail,pcent -- "$path" | tail -1 | awk '{print $2 " used of " $1 ", " $3 " free (" $4 ")"}')"

echo "🐢 lets see what fills the disk..."
echo ""
echo "🐚 machine.disk.usage.get --path $path --depth $depth --min-pct $min_pct"
echo "   ├─ disk: $df_line"
echo "   ├─ reach: $reach$( [[ $unreadable -gt 0 ]] && echo " · $unreadable dirs unreadable, not counted")"
echo "   └─ tree  (size · share of $path)"

# build the tree: a node opens if it is >= min_pct of the root; the rest sum into one line per parent
printf '%s\n' "$scan" | awk -F'\t' -v root="$path" -v min_pct="$min_pct" -v depth="$depth" '
  function human(kb,   u, i) {
    split("K M G T P", u, " "); i = 1
    while (kb >= 1024 && i < 5) { kb /= 1024; i++ }
    return (kb >= 10 || i == 1) ? sprintf("%d%s", kb + 0.5, u[i]) : sprintf("%.1f%s", kb, u[i])
  }
  function parent_of(p,   q) {
    q = p; sub(/\/[^\/]+$/, "", q)
    return (q == "") ? "/" : q
  }
  function base_of(p,   q) {
    q = p; sub(/^.*\//, "", q)
    return q
  }
  { size[$2] = $1; if ($2 != root) { par = parent_of($2); kids[par] = kids[par] SUBSEP $2 } }
  function render(p, prefix, lvl,   list, keep, n, i, j, tmp, c, shown, small, ssum, csum, rest, last, glyph, pad) {
    n = split(substr(kids[p], 2), list, SUBSEP)
    # sort children by size, largest first
    for (i = 2; i <= n; i++) {
      tmp = list[i]
      for (j = i - 1; j >= 1 && size[list[j]] + 0 < size[tmp] + 0; j--) list[j + 1] = list[j]
      list[j + 1] = tmp
    }
    shown = 0; small = 0; ssum = 0; csum = 0
    for (i = 1; i <= n; i++) {
      csum += size[list[i]]
      if (size[list[i]] * 100 >= min_pct * total) keep[++shown] = list[i]
      else { small++; ssum += size[list[i]] }
    }
    # files that sit directly in p, beside its subdirs, so the level sums to p
    ssum += size[p] - csum
    rest = (shown > 0 && ssum * 100 >= 0.1 * total)
    for (i = 1; i <= shown; i++) {
      c = keep[i]
      last = (i == shown && !rest)
      glyph = last ? "└─" : "├─"
      pad = last ? "   " : "│  "
      printf "%s%s %6s  %4.1f%%  %s%s\n", prefix, glyph, human(size[c]), size[c] * 100 / total, base_of(c), (kids[c] != "" ? "/" : "")
      if (lvl < depth) render(c, prefix pad, lvl + 1)
    }
    if (rest)
      printf "%s└─ %6s  %4.1f%%  (%d smaller dirs + loose files)\n", prefix, human(ssum), ssum * 100 / total, small
  }
  END {
    total = size[root]
    if (total == 0) total = 1
    printf "      └─ %6s  100%%   %s\n", human(size[root]), root
    render(root, "         ", 1)
  }'

echo ""
echo "🥥 a dir at --depth shows no children; rerun with --path on it to open it"
