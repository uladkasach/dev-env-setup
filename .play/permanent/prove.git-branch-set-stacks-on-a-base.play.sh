#!/usr/bin/env bash
######################################################################
# .what = `rhx git.branch.set` points a branch at the base it is told, and carries the index
#
# .why  = `--from @main|@this|<ref>` picks the base; a stack of work lands on its parent's head,
#   a fresh branch lands on origin/main, and a bad ref refuses. each reads in its output, so
#   each is snapped, with every sha masked
#
# .the case
#   a temp origin and a clone; main has one commit, `feat-a` has one more; a staged file rides
#   - plan names the base and moves no ref
#   - --from @this stacks on the head of the branch it is on
#   - --from <ref> lands on that ref
#   - --from @main lands on origin/main
#   - a ref that is no commit, a bad name, an unstaged edit: each refuses
######################################################################
set -u

HERE="$(cd "$(dirname "${BASH_SOURCE[0]}")/../.." && pwd)"
SKILL="$HERE/.agent/repo=.this/role=any/skills/git.branch.set.sh"

fixture="$(mktemp -d)"
trap 'rm -rf "$fixture"' EXIT

failed=0
pass() { echo "   • $1 ✔"; }
fail() { echo "   💥 MalfunctionError: $1" >&2; failed=1; }
claim() { local label="$1"; shift; if "$@"; then pass "$label"; else fail "$label"; fi; }
has() { grep -qF -- "$2" "$1"; }

echo "🌲 prove.git-branch-set-stacks-on-a-base"

gx() { git -C "$fixture/clone" -c user.name=t -c user.email=t@example.com "$@"; }

git -c init.defaultBranch=main init -q --bare "$fixture/origin.git"
git -c init.defaultBranch=main clone -q "$fixture/origin.git" "$fixture/clone" 2>/dev/null
printf 'root\n' >"$fixture/clone/root.txt"
gx add root.txt; gx commit -q -m root; gx push -q origin main
gx switch -q -c feat-a
printf 'a\n' >"$fixture/clone/a.txt"
gx add a.txt; gx commit -q -m a
gx switch -q -c feat-b
printf 'carried\n' >"$fixture/clone/carry.txt"
gx add carry.txt

run() { local out="$1"; shift; ( cd "$fixture/clone" && bash "$SKILL" "$@" ) >"$out" 2>&1; }
head_of() { gx rev-parse --short HEAD; }
branch_of() { gx branch --show-current; }

# plan: names the base, moves no ref
before="$(head_of)"
run "$fixture/plan.out" --name feat-c --from @this; rc=$?
claim "plan · exits 0" test "$rc" -eq 0
claim "plan · names the base as HEAD" has "$fixture/plan.out" "onto:   HEAD @"
claim "plan · says to run apply" has "$fixture/plan.out" "run with --mode apply to move the branch"
claim "plan · moves no ref" test "$(branch_of)" = feat-b -a "$(head_of)" = "$before"

# --from @this: stacks on the head, carries the staged file
run "$fixture/this.out" --name feat-c --from @this --mode apply; rc=$?
claim "@this · exits 0" test "$rc" -eq 0
claim "@this · lands on the new branch" test "$(branch_of)" = feat-c
claim "@this · stays on the parent's head" test "$(head_of)" = "$before"
claim "@this · the staged file rides, still staged" bash -c "git -C '$fixture/clone' diff --cached --name-only | grep -qx carry.txt"

# --from <ref>: lands on that ref
run "$fixture/ref.out" --name feat-d --from feat-a --mode apply; rc=$?
claim "ref · exits 0" test "$rc" -eq 0
claim "ref · names the ref as the base" has "$fixture/ref.out" "onto:   feat-a @"
claim "ref · lands on that ref's head" test "$(head_of)" = "$(gx rev-parse --short feat-a)"

# --from @main: lands on origin/main
run "$fixture/main.out" --name feat-e --from @main --mode apply; rc=$?
claim "@main · exits 0" test "$rc" -eq 0
claim "@main · names origin/main as the base" has "$fixture/main.out" "onto:   origin/main @"
claim "@main · lands on origin/main" test "$(head_of)" = "$(gx rev-parse --short origin/main)"

# refusals
run "$fixture/badref.out" --name feat-f --from no-such-ref; rc=$?
claim "a ref that is no commit · exits 2" test "$rc" -eq 2
claim "a ref that is no commit · names the three bases" has "$fixture/badref.out" "is not @main, @this, or a ref"
run "$fixture/badname.out" --name 'bad name'; rc=$?
claim "a bad name · exits 2" test "$rc" -eq 2
claim "a bad name · says it is no branch name" has "$fixture/badname.out" "is not a valid branch name"
printf 'dirty\n' >>"$fixture/clone/root.txt"
run "$fixture/dirty.out" --name feat-g; rc=$?
claim "an unstaged edit · exits 2" test "$rc" -eq 2
claim "an unstaged edit · names the file and the fix" has "$fixture/dirty.out" "stage them (rhx git.stage.add …) or discard them, then retry"

# every stdout a human reads, snapped; each sha is masked
mask() { sed -E 's/[0-9a-f]{7,40}/<sha>/g' "$1"; }
transcript=""
for name in plan this ref main badref badname dirty; do
  transcript+="# $name"$'\n'"$(mask "$fixture/$name.out")"$'\n\n'
done
# shellcheck source=/dev/null
source "$HERE/.play/permanent/play.snap.operations.sh"
play_snap_verify dir="$HERE/.play/permanent/prove.git-branch-set-stacks-on-a-base.snap" name=transcript actual="$transcript" \
  || failed=1

if [[ "$failed" -ne 0 ]]; then
  sed 's/^/      │ /' "$fixture"/*.out >&2
  echo "💥 MalfunctionError: a claim failed" >&2
  exit 1
fi
echo "🌲 prove.git-branch-set-stacks-on-a-base ✔"
