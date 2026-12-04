#!/usr/bin/env bash
######################################################################
# .what = delete one npm package's installed copy from every git
#         worktree under <dir>/*/_worktrees
#
# .why  = a package pnpm cannot link from its shared cache (one with an
#         install step) costs its full size in each worktree; across
#         hundreds of worktrees one such package can fill tens of GiB.
#         a worktree that needs it back gets it on its next
#         `pnpm install`
#
# usage:
#   rhx git.worktrees.package.del --pkg onnxruntime-node                # plan: count + size, no change
#   rhx git.worktrees.package.del --pkg onnxruntime-node --mode apply   # delete
#   rhx git.worktrees.package.del --pkg node-pty --under /home/camper/git
#
# guarantee:
#   - plan by default; deletes only with --mode apply
#   - touches only `<wt>/node_modules/.pnpm/<pkg>@*` and
#     `<wt>/node_modules/<pkg>`, inside `<under>/*/_worktrees/*`
#   - never touches a main checkout, the pnpm cache, or a lockfile
#   - --pkg must be a plain package name; a path or glob is refused
#   - exit 0 = done · 2 = bad input
######################################################################
set -uo pipefail

under="$HOME/git"
pkg=""
mode="plan"
while [[ $# -gt 0 ]]; do
  case "$1" in
    --pkg) pkg="${2:-}"; shift 2 ;;
    --under) under="${2:-}"; shift 2 ;;
    --mode) mode="${2:-}"; shift 2 ;;
    # absorb harness-injected args; `rhx <skill>` prepends --repo/--role/--skill
    --repo|--role|--skill) shift 2 ;;
    -h|--help) sed -n '2,26p' "$0"; exit 0 ;;
    *) echo "✋ ConstraintError: unknown arg '$1'" >&2; exit 2 ;;
  esac
done

# reject malformed input before any walk; a slash or glob in --pkg could reach past one package
[[ -n "$pkg" ]] || { echo "✋ ConstraintError: --pkg is required, e.g. --pkg onnxruntime-node" >&2; exit 2; }
[[ "$pkg" =~ ^(@[a-z0-9._-]+\+)?[a-z0-9._-]+$ ]] || { echo "✋ ConstraintError: --pkg '$pkg' is not a plain package name (for a scope, write @scope+name)" >&2; exit 2; }
[[ "$mode" == plan || "$mode" == apply ]] || { echo "✋ ConstraintError: --mode is plan or apply" >&2; exit 2; }
[[ -d "$under" ]] || { echo "✋ ConstraintError: --under '$under' is not a dir" >&2; exit 2; }

# a scoped name sits as @scope+name in .pnpm and as @scope/name at the top of node_modules
pkg_top="${pkg/+//}"

mapfile -t dirs < <(
  find "$under" -mindepth 6 -maxdepth 6 -type d -path "$under/*/_worktrees/*/node_modules/.pnpm/$pkg@*" 2>/dev/null
  find "$under" -mindepth 5 -maxdepth 6 -type d -path "$under/*/_worktrees/*/node_modules/$pkg_top" 2>/dev/null
)

bytes=0
[[ ${#dirs[@]} -gt 0 ]] && bytes="$(du -scb "${dirs[@]}" 2>/dev/null | tail -1 | cut -f1)"
human="$(numfmt --to=iec "${bytes:-0}")"
wts="$(printf '%s\n' "${dirs[@]}" | sed -E 's#/node_modules/.*##' | sort -u | grep -c .)"

echo "🐢 $([[ $mode == plan ]] && echo "heres the wave..." || echo "cowabunga!")"
echo ""
echo "🐚 git.worktrees.package.del --pkg $pkg --under $under --mode $mode"
echo "   ├─ copies: ${#dirs[@]}, across $wts worktrees"
echo "   ├─ size: $human  (counted once per inode; a shared file is not double-counted)"

if [[ "$mode" == plan ]]; then
  echo "   └─ plan only; no change"
  echo ""
  echo "🥥 to delete: rhx git.worktrees.package.del --pkg $pkg --under $under --mode apply"
  exit 0
fi

df_before="$(df -B1 --output=avail "$under" | tail -1)"
failed=0
for dir in "${dirs[@]}"; do
  rm -rf -- "$dir" || failed=$((failed + 1))
done
df_after="$(df -B1 --output=avail "$under" | tail -1)"

echo "   ├─ deleted: $(( ${#dirs[@]} - failed ))$([[ $failed -gt 0 ]] && echo " · ✋ $failed failed")"
echo "   └─ disk freed: $(numfmt --to=iec $(( df_after - df_before )))"
echo ""
echo "🥥 a worktree that needs $pkg again gets it on its next pnpm install"
[[ $failed -eq 0 ]] || exit 1
