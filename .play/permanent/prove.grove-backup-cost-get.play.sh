#!/usr/bin/env bash
######################################################################
# .what = `rhx git.tree.backup.cost.get` names what each pass cost, and which dirs moved
#
# .why  a count read as health for weeks while each pass moved ~11 GB. the cost read is the
#   audit a traveler runs to see bytes, not counts; a wrong read sends them to the wrong dir
#
# .the case
#   a fixture pass log of three passes, the last with two heavy units; a seat with one clone
#   whose src/ and .agent/.actors moved after a stamp. the read must:
#   - decline off a camp grove, and say none recorded where no log stands
#   - list each pass with its verdict, bytes, and time; the total; the heaviest units
#   - with --why, name the dirs that moved, heaviest first, and mark the conversation dir
#   - refuse a bad --last, a --since with no --why, and a --why with no pass to measure from
######################################################################
set -u

HERE="$(cd "$(dirname "${BASH_SOURCE[0]}")/../.." && pwd)"
SKILL="$HERE/.agent/repo=.this/role=any/skills/git.tree.backup.cost.get.sh"

fixture="$(mktemp -d)"
trap 'rm -rf "$fixture"' EXIT
ME="$(id -un)"

failed=0
pass() { echo "   • $1 ✔"; }
fail() { echo "   💥 MalfunctionError: $1" >&2; failed=1; }
claim() { local label="$1"; shift; if "$@"; then pass "$label"; else fail "$label"; fi; }
has() { grep -qF -- "$2" "$1"; }
lacks() { ! grep -qF -- "$2" "$1"; }

echo "🌲 prove.grove-backup-cost-get"

# shellcheck source=/dev/null
source "$SKILL"

REC="$fixture/rec"
mkdir -p "$REC"
grove_backup_state_dir() { printf '%s' "$REC"; }
grove_backup_seat_home() { printf '%s' "$fixture/seat/$ME"; }
# the host's own timer never decides a claim: no box here is enrolled
systemctl() { return 1; }

# run the read in a subshell: a refusal exits, and must not end the play
read_cost() { local out="$1"; shift; ( cost_main "$@" ) >"$out" 2>&1; }

# off a camp grove: a decline, never a read
GROVE_ENV_SERVER=local@unix read_cost "$fixture/off.out"; rc=$?
claim "off camp · exits 0" test "$rc" -eq 0
claim "off camp · declines with 🌙 and names the server" has "$fixture/off.out" "🌙 not on this box: the grove backup runs on camp groves (cloud@*); this is local@unix"

export GROVE_ENV_SERVER=cloud@aws.ec2

# no pass log yet: a 🌙, never a failure
read_cost "$fixture/none.out"; rc=$?
claim "no log · exits 0" test "$rc" -eq 0
claim "no log · says none recorded" has "$fixture/none.out" "passes: 🌙 none recorded yet"
read_cost "$fixture/why-none.out" --why; rc=$?
claim "no log · --why has no moment to measure from, exits 2" test "$rc" -eq 2
claim "no log · --why names the --since fix" has "$fixture/why-none.out" "rhx git.tree.backup.cost.get --why --since <iso time>"

# three passes; the last heavy
{
  printf '%s\n' '{"began":"2026-12-02T06:00Z","at":"2026-12-02T06:01Z","secs":42,"verdict":"ok","put":3,"skipped":160,"bytes":2048,"failed":0,"heaviest":[]}'
  printf '%s\n' '{"began":"2026-12-02T09:00Z","at":"2026-12-02T09:01Z","secs":75,"verdict":"failed","put":1,"skipped":162,"bytes":1024,"failed":1,"heaviest":[]}'
  printf '%s\n' '{"began":"2026-12-02T12:00Z","at":"2026-12-02T12:20Z","secs":1200,"verdict":"ok","put":2,"skipped":161,"bytes":3145728,"failed":0,"heaviest":[{"unit":"user='"$ME"'/org=acme/repo=widget/tree=widget.feat-x","bytes":3000000},{"unit":"user='"$ME"'/home=.claude","bytes":145728}]}'
} >"$REC/passes.jsonl"

read_cost "$fixture/passes.out"; rc=$?
claim "passes · exits 0" test "$rc" -eq 0
# a camp seat whose shell lacks the env tag (a `zsh -ic` read over a duct): its own pass log
#   says it runs the backup, so it reads, never declines
( unset GROVE_ENV_SERVER; read_cost "$fixture/untagged.out" ); rc=$?
claim "untagged · a box with a pass log reads its passes with no env tag" \
  test "$rc" -eq 0 -a "$(grep -c '🌙 not on this box' "$fixture/untagged.out")" -eq 0
claim "untagged · and lists them" has "$fixture/untagged.out" "passes (the last 3 of 3 kept)"
claim "passes · names how many of how many" has "$fixture/passes.out" "passes (the last 3 of 3 kept)"
claim "passes · a lean pass reads in seconds" has "$fixture/passes.out" "2026-12-02T06:01Z · ✓ · 3 put · 160 skipped"
claim "passes · a lean pass's time reads in seconds" has "$fixture/passes.out" "· 42s"
claim "passes · a failed pass reads ✗" has "$fixture/passes.out" "2026-12-02T09:01Z · ✗ · 1 put"
claim "passes · the last pass closes the list" has "$fixture/passes.out" "└─ 2026-12-02T12:20Z · ✓ · 2 put"
claim "passes · the heaviest unit is named, its seat dropped" has "$fixture/passes.out" "org=acme/repo=widget/tree=widget.feat-x"
claim "passes · no seat in the heaviest list" lacks "$fixture/passes.out" "user=$ME/"
claim "passes · the conversations are named" has "$fixture/passes.out" "home=.claude"
read_cost "$fixture/last1.out" --last 1
claim "--last 1 · lists one" has "$fixture/last1.out" "passes (the last 1 of 3 kept)"
claim "--last 1 · drops the older passes" lacks "$fixture/last1.out" "2026-12-02T06:01Z"

# a pass that put subjects, from an agent that kept no sizes: named as such, never "(no subject put)"
cp "$REC/passes.jsonl" "$REC/passes.full"
head -n 1 "$REC/passes.full" >"$REC/passes.jsonl"
read_cost "$fixture/nosizes.out"
claim "no sizes · a pass that put 3 never reads as one that put none" lacks "$fixture/nosizes.out" "(no subject put)"
claim "no sizes · it names that its agent kept no sizes" has "$fixture/nosizes.out" "(this pass kept no per-subject sizes: its agent predates them; the next pass names them)"
# a quiet pass, put 0: none to name, and it says so
printf '%s\n' '{"began":"2026-12-02T15:00Z","at":"2026-12-02T15:01Z","secs":9,"verdict":"ok","put":0,"skipped":163,"bytes":0,"failed":0,"heaviest":[]}' >"$REC/passes.jsonl"
read_cost "$fixture/quiet.out"
claim "quiet · a pass that put none reads (no subject put)" has "$fixture/quiet.out" "(no subject put)"
cp "$REC/passes.full" "$REC/passes.jsonl"

# refusals
read_cost "$fixture/bad-last.out" --last 0; rc=$?
claim "--last 0 · exits 2" test "$rc" -eq 2
read_cost "$fixture/bad-since.out" --since 2026-12-02T09:00Z; rc=$?
claim "--since with no --why · exits 2" test "$rc" -eq 2
claim "--since with no --why · names the fix" has "$fixture/bad-since.out" "add --why, or drop --since"
read_cost "$fixture/bad-arg.out" --bogus; rc=$?
claim "an unknown arg · exits 2" test "$rc" -eq 2
read_cost "$fixture/bad-why-since.out" --why --since not-a-time; rc=$?
claim "--why --since a bad time · exits 2" test "$rc" -eq 2
claim "--why --since a bad time · names the time and the fix" has "$fixture/bad-why-since.out" "--since 'not-a-time' is no time"
read_cost "$fixture/bad-last-high.out" --last 65; rc=$?
claim "--last past the passes kept · exits 2" test "$rc" -eq 2
read_cost "$fixture/bad-last-word.out" --last abc; rc=$?
claim "--last a word · exits 2" test "$rc" -eq 2

# a seat with one clone: src moved a lot, the conversation dir a little, docs not at all
gx() { git -c user.name=t -c user.email=t@example.com -c init.defaultBranch=main "$@"; }
clone="$fixture/seat/$ME/git/acme/widget"
mkdir -p "$clone/src" "$clone/docs" "$clone/.agent/.actors/a"
gx init -q "$clone"
# docs has no file: ctime cannot be backdated, so a file there would read as changed
stamp="$(date -u -d '-1 hour' +%FT%H:%MZ)"
head -c 40000 /dev/zero >"$clone/src/big.bin"
printf 'line\n' >"$clone/.agent/.actors/a/s.jsonl"

read_cost "$fixture/why.out" --why --since "$stamp"; rc=$?
claim "--why · exits 0" test "$rc" -eq 0
claim "--why · names the moment it measured from" has "$fixture/why.out" "since: $stamp"
claim "--why · the heaviest dir leads" bash -c "grep -m1 -F ' · ' '$fixture/why.out' | grep -qF 'org=acme/repo=widget/tree=widget · src'"
claim "--why · the conversation dir is named, and marked as a file of its own" has "$fixture/why.out" ".agent/.actors  (a file of its own: the tree does not repack)"
claim "--why · a dir with no changed file is absent" lacks "$fixture/why.out" "· docs"
claim "--why · the walk ran at idle priority, and says so" has "$fixture/why.out" "walked at idle priority"

# a moment past every file's change: the walk finds naught, and says so in its own branch
future="$(date -u -d '+1 hour' +%FT%H:%MZ)"
read_cost "$fixture/why-quiet.out" --why --since "$future"; rc=$?
claim "--why quiet · exits 0" test "$rc" -eq 0
claim "--why quiet · says naught moved" has "$fixture/why-quiet.out" "(naught moved)"
claim "--why quiet · counts no subject moved" has "$fixture/why-quiet.out" "0 subjects moved"
claim "--why quiet · the header names the moment it was asked from" has "$fixture/why-quiet.out" "git.tree.backup.cost.get --why --since $future"

# with no --since, the last pass's start is the moment
read_cost "$fixture/why-last.out" --why
claim "--why · with no --since, it measures from the last pass's start" has "$fixture/why-last.out" "since: 2026-12-02T12:00Z"

# the work output a traveler meets first, snapped: the pass list, the last-1 list, and the
#   by-dir walk. the run's stamp, its own seat name, and the walk's own time (0s or 1s, by the
#   clock) are masked; every other byte is read
mask() { sed -e "s/$stamp/<stamp>/g" -e "s/$future/<future>/g" -e "s/$ME/<seat>/g" -e "s#$fixture#<fixture>#g" -e 's/walked at idle priority in [0-9]*s/walked at idle priority in <secs>/' "$1"; }
transcript=""
for name in off untagged bad-arg passes last1 why why-quiet why-last none why-none nosizes quiet bad-last bad-since bad-why-since bad-last-high bad-last-word; do
  transcript+="# $name"$'\n'"$(mask "$fixture/$name.out")"$'\n\n'
done
# shellcheck source=/dev/null
source "$HERE/.play/permanent/play.snap.operations.sh"
play_snap_verify dir="$HERE/.play/permanent/prove.grove-backup-cost-get.snap" name=transcript actual="$transcript" \
  || failed=1

if [[ "$failed" -ne 0 ]]; then
  sed 's/^/      │ /' "$fixture"/*.out >&2
  echo "💥 MalfunctionError: a claim failed" >&2
  exit 1
fi
