#!/usr/bin/env bash
######################################################################
# .what = `git.grove.backup.backfill` labels every subject in the bound, now, and only once
#
# .why a pass labels the subject it put; the backfill labels all, so the bill falls at once.
#   plan must act on naught, apply must label each subject, a rerun must label
#   none, a legacy snapshot must stay the migrate's, and a pass in flight must refuse it
#
# guarantee:
#   - no aws: the list and the tag seams are local files
######################################################################
set -u

HERE="$(cd "$(dirname "${BASH_SOURCE[0]}")/../.." && pwd)"
# shellcheck source=/dev/null
source "$HERE/.agent/repo=.this/role=any/skills/git.grove.backup.backfill.sh"

failed=0
claim() { # <name> <got> <want>
  if [[ "$2" == "$3" ]]; then echo "   • $1 ✔"; else echo "   💥 MalfunctionError: $1 · got '$2', want '$3'" >&2; failed=1; fi
}

echo "🌲 prove.grove-backup-backfill"

ROOT="$(mktemp -d)"
trap 'rm -rf "$ROOT"' EXIT
mkdir -p "$ROOT/recs"
echo 2026-12-01 >"$ROOT/recs/since.txt"

REACH=ok                      # what the reach seam answers: ok · bucket (a bucket name undeclared)
grove_backup_reach_check() {
  GROVE_BACKUP_GROVE=g; GROVE_BACKUP_BUCKET=bkt
  [[ "$REACH" == ok ]] && return 0
  GROVE_BACKUP_CAUSE="bucket name undeclared"
  GROVE_BACKUP_FIX="owed by ahbode/infrastructure: the bucket name, declared on the box at /etc/grove/backup.bucket (owed item 1)"
  return 2
}
grove_backup_state_dir() { printf '%s/recs' "$ROOT"; }

LIST="$ROOT/list.tsv"
TAGS="$ROOT/tags.tsv"
CALLS="$ROOT/calls.log"
DENY=0
LIST_FAULT=0
grove_backup_s3_list() {
  [[ "$LIST_FAULT" -eq 1 ]] && { GROVE_BACKUP_AWS_ERR="the endpoint timed out"; return 5; }
  cp "$LIST" "$2"
}
grove_backup_tag_get() {
  echo get >>"$CALLS"
  [[ "$DENY" -eq 1 ]] && return 3
  [[ "$DENY" -eq 2 ]] && { GROVE_BACKUP_AWS_ERR="the endpoint reset the connection"; return 5; }
  awk -F'\t' -v k="$1" '$1 == k { print $2 }' "$TAGS" | tail -n 1 >"$2"
}
# the write the skill's own counter wraps: a stub of the counter itself would let a plan write
backfill_orig_grove_backup_tag_set() { echo "set $1 $2" >>"$CALLS"; printf '%s\t%s\n' "$1" "$2" >>"$TAGS"; }

b="grove=g/bound=inside"
c="$b/user=u/home=.claude"
printf '%s\t%s\tSTANDARD\n' \
  "$b/user=u/clone=r/date=2026-12-10.tar.gz" 2026-12-10T08:00:00Z \
  "$b/user=u/clone=r/date=2026-12-11.tar.gz" 2026-12-11T08:00:00Z \
  "$b/user=u/clone=r/date=2026-12-14.tar.gz" 2026-12-14T08:00:00Z \
  "$b/user=u/clone=old/date=2026-11-01.tar.gz" 2026-11-01T08:00:00Z \
  "$b/user=u/clone=old/date=2026-11-02.tar.gz" 2026-11-02T08:00:00Z \
  "$c/date=2026-12-10.tar.gz" 2026-12-10T08:00:00Z \
  "$c/date=2026-12-11.tar.gz" 2026-12-11T08:00:00Z >"$LIST"
: >"$TAGS"; : >"$CALLS"

run() { ( backfill_main "$@" ) >"$ROOT/out" 2>&1; }
sets() { grep -c '^set' "$CALLS"; }
# the text a human reads, per variant: the temp root masked, every other byte read
# shellcheck source=/dev/null
source "$HERE/.play/permanent/play.snap.operations.sh"
snapdir="$HERE/.play/permanent/prove.grove-backup-backfill.snap"
snap() { play_snap_verify dir="$snapdir" name="$1" actual="$(sed -e "s|$ROOT|<root>|g" -e "s|$HERE|<checkout>|g" -e "s|$HOME|<home>|g" "$ROOT/out")" || failed=1; }

echo "   plan acts on naught"
run; rc=$?
claim "plan · exits 0" "$rc" 0
snap plan
claim "plan · names the subjects" "$(grep -c 'subjects: 3' "$ROOT/out")" 1
claim "plan · names what it would label" "$(grep -c 'would label 5 snapshots over 2 subjects' "$ROOT/out")" 1
claim "plan · writes no tag" "$(sets)" 0
claim "plan · leaves no record behind" "$(ls "$ROOT/recs/tags" 2>/dev/null | wc -l | tr -d ' ')" 0

echo "   apply labels each subject"
run --mode apply; rc=$?
claim "apply · exits 0" "$rc" 0
snap apply
claim "apply · names the labels" "$(grep -c 'labeled 5 snapshots over 2 subjects' "$ROOT/out")" 1
claim "apply · the files subject: its middle day is a week" "$(awk -F'\t' -v k="$b/user=u/clone=r/date=2026-12-11.tar.gz" '$1 == k { print $2 }' "$TAGS")" week
claim "apply · the files subject: the newest keeps" "$(awk -F'\t' -v k="$b/user=u/clone=r/date=2026-12-14.tar.gz" '$1 == k { print $2 }' "$TAGS")" keep
claim "apply · the conversation subject: its older day is a class, its newest keeps" "$(grep '^set' "$CALLS" | grep 'home=.claude' | sed 's|.*/date=||; s|\.tar\.gz||' | sort | paste -sd,)" "2026-12-10 day,2026-12-11 keep"
claim "apply · a legacy snapshot is the migrate's: no write" "$(grep -c 'clone=old' "$TAGS")" 0

echo "   a rerun labels none"
: >"$CALLS"
run --mode apply; rc=$?
claim "rerun · exits 0" "$rc" 0
snap rerun
claim "rerun · labeled 0 snapshots" "$(grep -c 'labeled 0 snapshots' "$ROOT/out")" 1
claim "rerun · sends no tag call" "$(wc -l <"$CALLS" | tr -d ' ')" 0

echo "   a pass in flight refuses the apply"
exec 8>"$ROOT/recs/run.lock"
flock -n 8
run --mode apply; rc=$?
claim "lock · exits 2" "$rc" 2
snap refuse.lock
claim "lock · names the pass" "$(grep -c 'a pass is active on this box' "$ROOT/out")" 1
exec 8>&-

echo "   a denied grant stops the run, loud"
: >"$TAGS"; rm -rf "$ROOT/recs/tags"; : >"$CALLS"; DENY=1
run --mode apply; rc=$?
claim "denied · exits 2" "$rc" 2
snap refuse.denied-grant
claim "denied · names the grant" "$(grep -c 's3:PutObjectTagging' "$ROOT/out")" 1
claim "denied · costs one call" "$(wc -l <"$CALLS" | tr -d ' ')" 1

echo "   a tag call that faults is a malfunction, never the decline and never a ✓"
: >"$TAGS"; rm -rf "$ROOT/recs/tags"; : >"$CALLS"; DENY=2
run --mode apply; rc=$?
claim "fault · exits 1, not the decline's 2" "$rc" 1
snap fault.tag-call
claim "fault · names the cause" "$(grep -c 'a tag call faulted: the endpoint reset the connection' "$ROOT/out")" 1
claim "fault · names the rerun" "$(grep -c 'rerun, which labels only what is left' "$ROOT/out")" 1
claim "fault · prints no ✓ line of labels" "$(grep -c '^   └─ labeled' "$ROOT/out")" 0
DENY=0

echo "   a list that gives no answer is a malfunction, never an empty plan"
: >"$CALLS"; LIST_FAULT=1
run --mode apply; rc=$?
LIST_FAULT=0
claim "list fault · exits 1" "$rc" 1
snap fault.list
claim "list fault · names the cause" "$(grep -c "could not list this grove's bound" "$ROOT/out")" 1
claim "list fault · makes no tag call" "$(wc -l <"$CALLS" | tr -d ' ')" 0

echo "   a long run says how far it has come, on stderr"
: >"$TAGS"; rm -rf "$ROOT/recs/tags"; : >"$CALLS"
BACKFILL_PROGRESS_EVERY=2
run --mode apply; rc=$?
BACKFILL_PROGRESS_EVERY=500
claim "progress · exits 0" "$rc" 0
snap progress
claim "progress · names how many subjects are done of the whole" "$(grep -c '… 2 of 3 subjects' "$ROOT/out")" 1

echo "   a grove whose backup is not reachable"
REACH=bucket
: >"$CALLS"
run --mode apply; rc=$?
claim "unreachable · exits 2" "$rc" 2
snap refuse.reach
claim "unreachable · names the cause and the fix" "$(grep -c 'bucket name undeclared' "$ROOT/out")" 1
claim "unreachable · makes no tag call" "$(wc -l <"$CALLS" | tr -d ' ')" 0
REACH=ok

echo "   a grove with no snapshot to label"
cp "$LIST" "$ROOT/list.keep"; : >"$LIST"
run; rc=$?
claim "none owed · plan exits 0" "$rc" 0
snap plan.none
claim "none owed · plan says 0 snapshots over 0 subjects" "$(grep -c 'would label 0 snapshots over 0 subjects' "$ROOT/out")" 1
claim "none owed · plan offers no apply" "$(grep -c 'write them' "$ROOT/out")" 0
cp "$ROOT/list.keep" "$LIST"

echo "   refusals"
DENY=0
run --mode drop; rc=$?
claim "a bad mode · exits 2" "$rc" 2
snap refuse.bad-mode
run --nope; rc=$?
claim "an unknown flag · exits 2" "$rc" 2
snap refuse.unknown-flag

[[ "$failed" -ne 0 ]] && { sed 's/^/      │ /' "$ROOT/out" >&2; echo "💥 MalfunctionError: a claim failed" >&2; exit 1; }
echo "🌲 all claims passed ✔"
