#!/usr/bin/env bash
######################################################################
# .what = the label step over a local bucket: each snapshot carries the class its dates earn
#
# .why the step is the one place a tag is made, so it is claimed end to end: the prior newest is
#   labeled by the put that follows it, the newest keeps `keep` [i001], a re-run sends no tag
#   call, a denied grant costs one denied call, and a tree and its conversation are labeled apart
#
# guarantee:
#   - READ-ONLY on the box: the s3 list, the tag reads, and the tag writes are swapped for local files
######################################################################

set -u

HERE="$(cd "$(dirname "${BASH_SOURCE[0]}")/../.." && pwd)"
# shellcheck source=/dev/null
source "$HERE/src/grove.provision/5.devtools/5.27.backup/grove.backup.sh"

failed=0
claim() { # <name> <got> <want>
  if [[ "$2" == "$3" ]]; then echo "   • $1 ✔"; else echo "   💥 MalfunctionError: $1 · got '$2', want '$3'" >&2; failed=1; fi
}

echo "🌲 prove.grove-backup-step-labels"

ROOT="$(mktemp -d)"
GROVE_BACKUP_GROVE=g
GROVE_BACKUP_BUCKET=bkt
grove_backup_state_dir() { printf '%s/state' "$ROOT"; }
mkdir -p "$ROOT/state"
echo 2026-12-01 >"$ROOT/state/since.txt"

LIST="$ROOT/list.tsv"      # the bucket: key, lastmod, class
TAGS="$ROOT/tags.tsv"      # key, ttl
CALLS="$ROOT/calls.log"    # one line per tag call
DENY=0
grove_backup_s3_list() { cp "$LIST" "$2"; }
grove_backup_tag_get() {
  echo "get" >>"$CALLS"
  [[ "$DENY" -eq 1 ]] && return 3
  awk -F'\t' -v k="$1" '$1 == k { print $2 }' "$TAGS" | tail -n 1 >"$2"
  return 0
}
grove_backup_tag_set() { echo "set $1 $2" >>"$CALLS"; printf '%s\t%s\n' "$1" "$2" >>"$TAGS"; }

b="grove=g/bound=inside"
printf '%s\t%s\tSTANDARD\n' \
  "$b/user=u/clone=r/date=2026-12-10.tar.gz" 2026-12-10T08:00:00Z \
  "$b/user=u/clone=r/date=2026-12-11.tar.gz" 2026-12-11T08:00:00Z \
  "$b/user=u/clone=r/date=2026-12-14.tar.gz" 2026-12-14T08:00:00Z >"$LIST"
: >"$TAGS"; : >"$CALLS"

echo "   a files subject · three snapshots"
grove_backup_retention_subject_converge user=u/clone=r
tag_of() { awk -F'\t' -v k="$b/user=u/clone=r/date=$1.tar.gz" '$1 == k { print $2 }' "$TAGS" | tail -n 1; }
claim "a successor in the same week → day"        "$(tag_of 2026-12-10)" day
claim "a successor in a later week → week"        "$(tag_of 2026-12-11)" week
claim "the newest keeps, never expires [i001]"    "$(tag_of 2026-12-14)" keep

echo "   a re-run is quiet"
# the pass closes the drift day once its subjects all converged: the next pass reads only what moved
grove_backup_retention_drift_day_set
: >"$CALLS"
grove_backup_retention_subject_converge user=u/clone=r
claim "no tag call goes out" "$(wc -l <"$CALLS" | tr -d ' ')" 0

echo "   one put labels the prior newest in the same step"
printf '%s\t%s\tSTANDARD\n' "$b/user=u/clone=r/date=2026-12-15.tar.gz" 2026-12-15T08:00:00Z >>"$LIST"
: >"$CALLS"
grove_backup_retention_subject_converge user=u/clone=r
claim "the prior newest is now a class"  "$(tag_of 2026-12-14)" day
claim "the new newest keeps"             "$(tag_of 2026-12-15)" keep

echo "   a legacy snapshot is the migrate's alone"
printf '%s\t%s\tSTANDARD\n' "$b/user=u/clone=old/date=2026-11-01.tar.gz" 2026-11-01T08:00:00Z \
  "$b/user=u/clone=old/date=2026-11-02.tar.gz" 2026-11-02T08:00:00Z >>"$LIST"
: >"$CALLS"
grove_backup_retention_subject_converge user=u/clone=old
claim "an untagged snapshot put before the marker gets no write" "$(grep -c '^set' "$CALLS")" 0

echo "   a tree and its conversation are labeled apart, each by its own days"
t="$b/user=u/org=o/repo=r/tree=t"
printf '%s\t%s\tSTANDARD\n' \
  "$t/date=2026-12-10.tar.gz" 2026-12-10T08:00:00Z \
  "$t/actors/date=2026-12-10.tar.gz" 2026-12-10T08:30:00Z "$t/actors/date=2026-12-11.tar.gz" 2026-12-11T08:00:00Z >>"$LIST"
: >"$CALLS"
grove_backup_retention_subject_converge user=u/org=o/repo=r/tree=t
claim "the tree's one snapshot keeps, its conversation newer or not" "$(grep '^set' "$CALLS")" "set $t/date=2026-12-10.tar.gz keep"
: >"$CALLS"
grove_backup_retention_subject_converge user=u/org=o/repo=r/tree=t/actors
claim "the conversation's older day is a class, its newest keeps" \
  "$(grep '^set' "$CALLS" | sed 's|.*/date=||; s|\.tar\.gz||' | paste -sd,)" "2026-12-10 day,2026-12-11 keep"

echo "   a snapshot an earlier agent left as a chain is never labeled: the backfill lets it go"
printf '%s\t%s\tSTANDARD\n' "$b/user=u/home=.claude/chain=2026-12-10T0800Z/seg=0000.tar.gz" 2026-12-10T08:00:00Z >>"$LIST"
: >"$CALLS"
grove_backup_retention_subject_converge user=u/home=.claude
claim "a chain segment gets no tag call" "$(wc -l <"$CALLS" | tr -d ' ')" 0

echo "   a denied grant costs one denied call, and flags the pass"
printf '%s\t%s\tSTANDARD\n' "$b/user=u/clone=d/date=2026-12-10.tar.gz" 2026-12-10T08:00:00Z \
  "$b/user=u/clone=d/date=2026-12-11.tar.gz" 2026-12-11T08:00:00Z >>"$LIST"
DENY=1; GROVE_BACKUP_TAG_DECLINED=0; : >"$CALLS"
grove_backup_retention_subject_converge user=u/clone=d
claim "one call went out"          "$(wc -l <"$CALLS" | tr -d ' ')" 1
claim "the pass is flagged denied" "$GROVE_BACKUP_TAG_DECLINED" 1
: >"$CALLS"
grove_backup_retention_subject_converge user=u/clone=d
claim "a later subject sends none" "$(wc -l <"$CALLS" | tr -d ' ')" 0

echo "   a box clock a day off flags the pass"
today="$(date -u +%F)"
printf '%s\t%s\tSTANDARD\n' "$b/user=u/clone=k/date=$today.tar.gz" "$(date -u -d 'yesterday 12:00' +%FT%TZ)" >"$LIST"
GROVE_BACKUP_TAG_DECLINED=0; GROVE_BACKUP_CLOCK_OFF=0; DENY=0; : >"$CALLS"
grove_backup_retention_subject_converge user=u/clone=k
claim "a key day apart from its lastmod day names the clock" "$GROVE_BACKUP_CLOCK_OFF" 1
printf '%s\t%s\tSTANDARD\n' "$b/user=u/clone=k/date=$today.tar.gz" "$(date -u +%FT12:00:00Z)" >"$LIST"
GROVE_BACKUP_CLOCK_OFF=0
grove_backup_retention_subject_converge user=u/clone=k
claim "a true clock raises no flag" "$GROVE_BACKUP_CLOCK_OFF" 0

rm -rf "$ROOT"
[[ "$failed" -ne 0 ]] && exit 1
echo "🌲 all claims passed ✔"
exit 0
