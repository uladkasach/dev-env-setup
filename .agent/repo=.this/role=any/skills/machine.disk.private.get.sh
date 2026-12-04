#!/usr/bin/env bash
######################################################################
# .what = rank what git worktrees own alone on disk, by cause, per tree
#
# .why  = pnpm hardlinks each package file from one shared cache into
#         every worktree, so a lone `du` charges a worktree for bytes it
#         shares with hundreds. a file with nlink=1 is the only true
#         per-worktree cost. this sums those files, grouped by cause
#         (a pnpm package by name, .terraform providers, a top-level
#         dir), per `<org>/_worktrees` tree
#
# usage:
#   rhx machine.disk.private.get                          # every */_worktrees under ~/git
#   rhx machine.disk.private.get --sample 10              # 10 random worktrees per tree, scaled up
#   rhx machine.disk.private.get --under /home/camper/git --top 20
#
# guarantee:
#   - read-only: one `find` walk per tree, never removes
#   - uses `sudo -n` where the seat has password-free root (an admin
#     seat that cannot read the owner's home); else reads as this user
#   - --sample scales each cause by (all worktrees / sampled); a heavy
#     outlier the sample misses is absent — run the full walk to rank
#   - exit 0 = answered · 2 = bad input or no trees found
######################################################################
set -uo pipefail

under="$HOME/git"
sample=0
top=12
while [[ $# -gt 0 ]]; do
  case "$1" in
    --under) under="${2:-}"; shift 2 ;;
    --sample) sample="${2:-}"; shift 2 ;;
    --top) top="${2:-}"; shift 2 ;;
    # absorb harness-injected args; `rhx <skill>` prepends --repo/--role/--skill
    --repo|--role|--skill) shift 2 ;;
    -h|--help) sed -n '2,25p' "$0"; exit 0 ;;
    *) echo "✋ ConstraintError: unknown arg '$1'" >&2; exit 2 ;;
  esac
done

# reject malformed input before the walk
[[ "$sample" =~ ^[0-9]+$ ]] || { echo "✋ ConstraintError: --sample is a whole number, 0 = every worktree" >&2; exit 2; }
[[ "$top" =~ ^[0-9]+$ ]] || { echo "✋ ConstraintError: --top is a whole number" >&2; exit 2; }

# root reach where the seat has it; a glob as this user may come back empty on another user's home
sudo_prefix=()
sudo -n true 2>/dev/null && sudo_prefix=(sudo -n)
reach="${sudo_prefix[*]:-$(whoami), no root}"

mapfile -t roots < <("${sudo_prefix[@]}" find "$under" -mindepth 2 -maxdepth 2 -type d -name _worktrees 2>/dev/null | sort)
if [[ ${#roots[@]} -eq 0 ]]; then
  echo "✋ ConstraintError: no <org>/_worktrees dir under '$under'" >&2
  echo "   fix: pass --under <the dir with org dirs inside>, or run from a seat that can read it (reach: $reach)" >&2
  exit 2
fi

echo "🐢 lets see what each worktree owns alone..."
echo ""
echo "🐚 machine.disk.private.get --under $under --sample $sample --top $top"
echo "   ├─ reach: $reach"
echo "   └─ trees  (private = files with nlink=1; shared cache files cost ~0)"

grand=0
for i in "${!roots[@]}"; do
  root="${roots[$i]}"
  mapfile -t all < <("${sudo_prefix[@]}" find "$root" -mindepth 1 -maxdepth 1 -type d)
  n_all=${#all[@]}
  if [[ "$sample" -gt 0 && "$sample" -lt "$n_all" ]]; then
    mapfile -t wts < <(printf '%s\n' "${all[@]}" | shuf -n "$sample")
  else
    wts=("${all[@]}")
  fi
  n_wts=${#wts[@]}
  [[ $n_wts -gt 0 ]] || continue

  last=$([[ $i -eq $((${#roots[@]} - 1)) ]] && echo 1 || echo 0)
  branch=$([[ $last -eq 1 ]] && echo "└─" || echo "├─")
  pad=$([[ $last -eq 1 ]] && echo "   " || echo "│  ")

  # one walk over the chosen worktrees; group: .terraform · pnpm package by name, no version · top two path parts
  out="$(for wt in "${wts[@]}"; do
      "${sudo_prefix[@]}" find "$wt" -xdev -type f -links 1 -printf "${wt##*/}\t%s\t%P\n" 2>/dev/null
    done | awk -F'\t' -v k="$(awk -v a="$n_all" -v b="$n_wts" 'BEGIN { print a / b }')" '
      {
        rel = $3
        if (rel ~ /(^|\/)\.terraform\//) g = ".terraform providers"
        else if (rel ~ /^node_modules\/\.pnpm\//) {
          split(rel, b, "/"); g = b[3]
          sub(/_patch_hash.*/, "", g); sub(/@[0-9][^@]*$/, "", g); g = "pkg " g
        }
        else if (rel ~ /^node_modules\//) { split(rel, b, "/"); g = "pkg " b[2] " (outside .pnpm)" }
        else { split(rel, b, "/"); g = b[1] (b[2] != "" ? "/" b[2] : "") }
        sum[g] += $2; seen[g SUBSEP $1] = 1; total += $2
      }
      END {
        for (key in seen) { split(key, p, SUBSEP); wts[p[1]]++ }
        printf "TOTAL\t%.1f\n", total * k / 2^30
        for (g in sum) printf "%.2f\t%d\t%s\n", sum[g] * k / 2^30, wts[g], g
      }')"

  total_g="$(printf '%s\n' "$out" | awk -F'\t' '$1 == "TOTAL" { print $2 }')"
  grand="$(awk -v a="$grand" -v b="${total_g:-0}" 'BEGIN { printf "%.1f", a + b }')"
  label=$([[ $n_wts -lt $n_all ]] && echo "~${total_g}G est. from $n_wts of $n_all worktrees" || echo "${total_g}G across $n_all worktrees")

  echo "      $branch ${root#"$under"/}  ($label)"
  printf '%s\n' "$out" | awk -F'\t' '$1 != "TOTAL"' | sort -t$'\t' -k1,1nr | head -n "$top" \
    | awk -F'\t' -v pad="      $pad" -v n="$n_wts" '
        { lines[NR] = $0 }
        END {
          for (i = 1; i <= NR; i++) {
            split(lines[i], f, "\t")
            printf "%s%s %6.2fG  %3d/%-3d %s\n", pad, (i == NR ? "└─" : "├─"), f[1], f[2], n, f[3]
          }
        }'
done

echo ""
echo "🌊 private total: ~${grand}G"
echo "🥥 the n/m column = worktrees with that cause / worktrees walked"
