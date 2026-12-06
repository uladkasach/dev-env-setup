#!/usr/bin/env bash
######################################################################
# .what = `rhx pnpm.patch.whole.set` plans and writes a whole-file swap patch
#
# .why  a pnpm patch of hunks throws EACCES on a read-only package file; a swap (delete, then
#   create) applies where a hunk cannot. the plan and the apply are the whole output a traveler
#   reads, so both are snapped, and the written patch is read back
#
# .the case
#   a temp git repo with one pristine package copy under node_modules/.pnpm and one edit dir
#   - plan names the swap and writes no patch
#   - apply writes patches/<name@version>.patch, a delete section then a create section
#   - a --path with no edit, an unchanged file, a package with no pristine copy: each refuses
######################################################################
set -u

HERE="$(cd "$(dirname "${BASH_SOURCE[0]}")/../.." && pwd)"
SKILL="$HERE/.agent/repo=.this/role=any/skills/pnpm.patch.whole.set.sh"

fixture="$(mktemp -d)"
trap 'rm -rf "$fixture"' EXIT

failed=0
pass() { echo "   • $1 ✔"; }
fail() { echo "   💥 MalfunctionError: $1" >&2; failed=1; }
claim() { local label="$1"; shift; if "$@"; then pass "$label"; else fail "$label"; fi; }
has() { grep -qF -- "$2" "$1"; }

echo "🌲 prove.pnpm-patch-whole-set-writes-a-swap"

# a repo, one pristine copy of widget@1.0.0, and an edit dir with a.sh changed, b.sh not
repo="$fixture/repo"
pristine="$repo/node_modules/.pnpm/widget@1.0.0_abc/node_modules/widget"
edit="$fixture/edit"
mkdir -p "$pristine/dist" "$edit/dist"
git -c init.defaultBranch=main init -q "$repo"
printf 'echo old\n' >"$pristine/dist/a.sh"
printf 'echo same\n' >"$pristine/dist/b.sh"
printf 'echo new\n' >"$edit/dist/a.sh"
printf 'echo same\n' >"$edit/dist/b.sh"

run() { local out="$1"; shift; ( cd "$repo" && bash "$SKILL" "$@" ) >"$out" 2>&1; }

run "$fixture/plan.out" --package widget@1.0.0 --edit "$edit" --path dist/a.sh; rc=$?
claim "plan · exits 0" test "$rc" -eq 0
claim "plan · names the pristine dir" has "$fixture/plan.out" "pristine: node_modules/.pnpm/widget@1.0.0_abc/node_modules/widget"
claim "plan · names the swap" has "$fixture/plan.out" "└─ dist/a.sh"
claim "plan · says it only planned" has "$fixture/plan.out" "plan only; rerun with --mode apply to write it"
claim "plan · writes no patch" test ! -e "$repo/patches/widget@1.0.0.patch"

run "$fixture/apply.out" --package widget@1.0.0 --edit "$edit" --path dist/a.sh --mode apply; rc=$?
claim "apply · exits 0" test "$rc" -eq 0
claim "apply · names the next step" has "$fixture/apply.out" "written; next: pnpm install"
patch="$repo/patches/widget@1.0.0.patch"
claim "apply · the patch deletes the pristine file" has "$patch" "-echo old"
claim "apply · the patch creates the edited file" has "$patch" "+echo new"
claim "apply · the patch names the package-relative path" has "$patch" "diff --git a/dist/a.sh b/dist/a.sh"
claim "apply · the patch carries no index line" bash -c "! grep -q '^index ' '$patch'"

run "$fixture/same.out" --package widget@1.0.0 --edit "$edit" --path dist/b.sh; rc=$?
claim "an unchanged file · exits 2" test "$rc" -eq 2
claim "an unchanged file · names the fix" has "$fixture/same.out" "edit it, or drop its --path"

run "$fixture/absent.out" --package widget@1.0.0 --edit "$edit" --path dist/none.sh; rc=$?
claim "an absent file · exits 2" test "$rc" -eq 2
claim "an absent file · names the pristine package" has "$fixture/absent.out" "is absent from the pristine package"

run "$fixture/nopkg.out" --package gadget@2.0.0 --edit "$edit" --path dist/a.sh; rc=$?
claim "a package with no pristine copy · exits 2" test "$rc" -eq 2
claim "a package with no pristine copy · names the fix" has "$fixture/nopkg.out" "run \`pnpm install\` so exactly one unpatched copy sits there"

run "$fixture/nopath.out" --package widget@1.0.0 --edit "$edit"; rc=$?
claim "no --path · exits 2" test "$rc" -eq 2
claim "no --path · names the fix" has "$fixture/nopath.out" "name at least one --path"

# every stdout a human reads, snapped; the patch body rides in after the apply
transcript=""
for name in plan apply same absent nopkg nopath; do
  transcript+="# $name"$'\n'"$(cat "$fixture/$name.out")"$'\n\n'
done
transcript+="# patch"$'\n'"$(cat "$patch")"$'\n'
# the temp dir differs per run: mask it
transcript="${transcript//"$fixture"/<fixture>}"
# shellcheck source=/dev/null
source "$HERE/.play/permanent/play.snap.operations.sh"
play_snap_verify dir="$HERE/.play/permanent/prove.pnpm-patch-whole-set-writes-a-swap.snap" name=transcript actual="$transcript" \
  || failed=1

if [[ "$failed" -ne 0 ]]; then
  sed 's/^/      │ /' "$fixture"/*.out >&2
  echo "💥 MalfunctionError: a claim failed" >&2
  exit 1
fi
echo "🌲 prove.pnpm-patch-whole-set-writes-a-swap ✔"
