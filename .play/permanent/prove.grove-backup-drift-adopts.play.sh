#!/usr/bin/env bash
######################################################################
# .what = the daily drift read: the bucket's tag wins over the record, and the record never outgrows the bucket
#
# .why a tag set out of band, a snapshot the lifecycle expired, or a record gone stale must each
#   converge with no human. a `migrate` set by hand is adopted and never rewritten; a stray class is
#   corrected by the dates; a recorded snapshot the bucket lost is retired; the rules read writes
#   only an answer it got
#
# guarantee:
#   - no aws: the list, the tag seams, and the lifecycle read are local files
######################################################################
set -u

HERE="$(cd "$(dirname "${BASH_SOURCE[0]}")/../.." && pwd)"
# shellcheck source=/dev/null
source "$HERE/src/grove.provision/5.devtools/5.27.backup/grove.backup.sh"

failed=0
claim() { # <name> <got> <want>
  if [[ "$2" == "$3" ]]; then echo "   • $1 ✔"; else echo "   💥 MalfunctionError: $1 · got '$2', want '$3'" >&2; failed=1; fi
}

echo "🌲 prove.grove-backup-drift-adopts"

ROOT="$(mktemp -d)"
trap 'rm -rf "$ROOT"' EXIT
GROVE_BACKUP_GROVE=g
GROVE_BACKUP_BUCKET=bkt
grove_backup_state_dir() { printf '%s/recs' "$ROOT"; }
mkdir -p "$ROOT/recs"
echo 2026-11-01 >"$ROOT/recs/since.txt"

LIST="$ROOT/list.tsv"
TAGS="$ROOT/tags.tsv"
CALLS="$ROOT/calls.log"
grove_backup_s3_list() { cp "$LIST" "$2"; }
grove_backup_tag_get() {
  echo get >>"$CALLS"
  awk -F'\t' -v k="$1" '$1 == k { print $2 }' "$TAGS" | tail -n 1 >"$2"
}
grove_backup_tag_set() { echo "set $1 $2" >>"$CALLS"; printf '%s\t%s\n' "$1" "$2" >>"$TAGS"; }

b="grove=g/bound=inside/user=u/clone=r"
key() { printf '%s/date=%s.tar.gz' "$b" "$1"; }
bucket_tag() { awk -F'\t' -v k="$(key "$1")" '$1 == k { print $2 }' "$TAGS" | tail -n 1; }
printf '%s\t%s\tSTANDARD\n' \
  "$(key 2026-12-01)" 2026-12-01T08:00:00Z \
  "$(key 2026-12-02)" 2026-12-02T08:00:00Z \
  "$(key 2026-12-10)" 2026-12-10T08:00:00Z \
  "$(key 2026-12-14)" 2026-12-14T08:00:00Z >"$LIST"
: >"$TAGS"; : >"$CALLS"
GROVE_BACKUP_RET_LABELED=0 GROVE_BACKUP_RET_CORRECTED=0 GROVE_BACKUP_RET_ADOPTED=0 GROVE_BACKUP_RET_RETIRED=0
S=user=u/clone=r

echo "   the first read labels, and closes the drift day"
grove_backup_retention_subject_converge "$S" files
claim "labeled four snapshots" "$GROVE_BACKUP_RET_LABELED" 4
claim "the first read of a day is a drift read" "$(grove_backup_retention_drift_day_get)" ""
grove_backup_retention_drift_day_set
claim "the drift day names today" "$(grove_backup_retention_drift_day_get)" "$(date -u +%F)"

echo "   a drift day not due reads naught"
: >"$CALLS"
grove_backup_retention_subject_converge "$S" files
claim "a quiet pass sends no tag call" "$(wc -l <"$CALLS" | tr -d ' ')" 0

echo "   a tag set out of band: adopted or corrected, on the next drift day"
printf '%s\t%s\n' "$(key 2026-12-02)" day >>"$TAGS"            # a stray: its successor is in a later week, so its dates say `week`
printf '%s\t%s\n' "$(key 2026-12-10)" day >>"$TAGS"            # a stray: the same
printf '%s\t%s\n' "$(key 2026-12-01)" migrate >>"$TAGS"        # a hand `migrate` over a `day`
echo 2026-01-01 >"$ROOT/recs/tags/drift-day.txt"
GROVE_BACKUP_RET_CORRECTED=0 GROVE_BACKUP_RET_ADOPTED=0 GROVE_BACKUP_RET_LABELED=0; : >"$CALLS"
grove_backup_retention_subject_converge "$S" files
claim "the stray class is corrected by its dates" "$(bucket_tag 2026-12-10)" week
claim "each stray is counted corrected" "$GROVE_BACKUP_RET_CORRECTED" 2
claim "the hand migrate is adopted, never overwritten" "$(bucket_tag 2026-12-01)" migrate
claim "one adopted" "$GROVE_BACKUP_RET_ADOPTED" 1
claim "no snapshot was labeled afresh" "$GROVE_BACKUP_RET_LABELED" 0
grove_backup_retention_drift_day_set
: >"$CALLS"
echo 2026-01-01 >"$ROOT/recs/tags/drift-day.txt"
grove_backup_retention_subject_converge "$S" files
claim "a migrate stays migrate on the next drift read" "$(bucket_tag 2026-12-01)" migrate
claim "the adopted migrate is written by no pass" "$(grep -c 'set .*2026-12-01' "$CALLS")" 0

echo "   a tag removed out of band is set again"
printf '%s\t%s\n' "$(key 2026-12-02)" "" >>"$TAGS"
echo 2026-01-01 >"$ROOT/recs/tags/drift-day.txt"; : >"$CALLS"
grove_backup_retention_subject_converge "$S" files
claim "the bare snapshot is labeled again" "$(bucket_tag 2026-12-02)" week

echo "   a recorded snapshot the bucket lost is retired"
grep -v "2026-12-02" "$LIST" >"$LIST.next" && mv "$LIST.next" "$LIST"
echo 2026-01-01 >"$ROOT/recs/tags/drift-day.txt"
GROVE_BACKUP_RET_RETIRED=0
grove_backup_retention_subject_converge "$S" files
claim "one retired" "$GROVE_BACKUP_RET_RETIRED" 1
claim "its record line is gone" "$(grep -c '2026-12-02' "$ROOT/recs/tags/$(grove_backup_mark_id "$S").tsv")" 0

echo "   a faulted list retires none"
grove_backup_s3_list() { return 5; }
echo 2026-01-01 >"$ROOT/recs/tags/drift-day.txt"; GROVE_BACKUP_RET_RETIRED=0; GROVE_BACKUP_TAG_FAULT=0
grove_backup_retention_subject_converge "$S" files
claim "the fault is flagged" "$GROVE_BACKUP_TAG_FAULT" 1
claim "no record line retired" "$GROVE_BACKUP_RET_RETIRED" 0
grove_backup_s3_list() { cp "$LIST" "$2"; }

echo "   the rules read writes only an answer"
rm -f "$ROOT/recs/tags/rules-on.txt" "$ROOT/recs/tags/drift-day.txt"
grove_backup_s3_lifecycle_get() { printf 'ttl-day\tttl-week\n' >"$1"; return 0; }
grove_backup_retention_rules_on_converge
claim "rules on, from a read that answered" "$GROVE_BACKUP_RULES_ON" true
claim "the answer is kept in its file" "$(cat "$ROOT/recs/tags/rules-on.txt")" true
rm -f "$ROOT/recs/tags/drift-day.txt"
grove_backup_s3_lifecycle_get() { printf 'None\n' >"$1"; return 0; }
grove_backup_retention_rules_on_converge
claim "no enabled rule reads false" "$GROVE_BACKUP_RULES_ON" false
rm -f "$ROOT/recs/tags/drift-day.txt"
grove_backup_s3_lifecycle_get() { return 3; }
grove_backup_retention_rules_on_converge
claim "a denied read never writes false: the last answer stands" "$GROVE_BACKUP_RULES_ON" false
claim "and the file keeps it" "$(cat "$ROOT/recs/tags/rules-on.txt")" false
rm -f "$ROOT/recs/tags/rules-on.txt" "$ROOT/recs/tags/drift-day.txt"
grove_backup_retention_rules_on_converge
claim "no answer ever is null, never off" "$GROVE_BACKUP_RULES_ON" null

echo "   get names the rules beside the label"
retention_line() {
  ( # shellcheck source=/dev/null
    source "$HERE/.agent/repo=.this/role=any/skills/git.tree.backup.get.sh"
    grove_backup_state_dir() { printf '%s/recs' "$ROOT"; }
    get_retention_line )
}
mkdir -p "$ROOT/recs/tags"
printf 'true\n' >"$ROOT/recs/tags/rules-on.txt"
claim "rules on: the line is a bare ✓" "$(retention_line | grep -c 'rules')" 0
printf 'false\n' >"$ROOT/recs/tags/rules-on.txt"
claim "rules off: named, with why" "$(retention_line | grep -c 'rules off')" 1
rm -f "$ROOT/recs/tags/rules-on.txt"
claim "rules never read: unknown, never off" "$(retention_line | grep -c 'rules unknown')" 1

echo "   each retention line a human can read, snapped whole"
# shellcheck source=/dev/null
source "$HERE/.play/permanent/play.snap.operations.sh"
snapdir="$HERE/.play/permanent/prove.grove-backup-drift-adopts.snap"
snap_line() { play_snap_verify dir="$snapdir" name="$1" actual="$(retention_line)" || failed=1; }
printf 'true\n' >"$ROOT/recs/tags/rules-on.txt";  snap_line retention.labeled
printf 'false\n' >"$ROOT/recs/tags/rules-on.txt"; snap_line retention.rules-off
rm -f "$ROOT/recs/tags/rules-on.txt";             snap_line retention.rules-unknown
echo 2026-12-03 >"$ROOT/recs/declined-since.txt"; snap_line retention.declined
rm -f "$ROOT/recs/declined-since.txt" "$ROOT/recs/since.txt"; snap_line retention.not-begun
echo 2026-11-01 >"$ROOT/recs/since.txt"

echo "   the status carries the retention facts"
printf '{"result":"ok","last_ok":"x"}\n' >"$ROOT/recs/status.json"
GROVE_BACKUP_RULES_ON=true GROVE_BACKUP_RET_LABELED=3 GROVE_BACKUP_RET_CORRECTED=2 GROVE_BACKUP_RET_ADOPTED=1 GROVE_BACKUP_RET_RETIRED=4
grove_backup_retention_status_set ""
claim "labeled is in the status" "$(jq -r '.retention.labeled' "$ROOT/recs/status.json")" 3
claim "corrected is in the status" "$(jq -r '.retention.corrected' "$ROOT/recs/status.json")" 2
claim "adopted is in the status" "$(jq -r '.retention.adopted' "$ROOT/recs/status.json")" 1
claim "retired is in the status" "$(jq -r '.retention.retired' "$ROOT/recs/status.json")" 4
claim "rules_on is a boolean" "$(jq -r '.retention.rules_on' "$ROOT/recs/status.json")" true
claim "declined_since is null with no decline" "$(jq -r '.retention.declined_since' "$ROOT/recs/status.json")" null
claim "the prior fields stay" "$(jq -r '.last_ok' "$ROOT/recs/status.json")" x
# the whole object, pinned: its place beside the prior fields, its key set, and its shape, for each variant
status_shape="## no decline · rules on"$'\n'"$(jq -S . "$ROOT/recs/status.json")"$'\n\n'
printf '{"result":"ok","last_ok":"x"}\n' >"$ROOT/recs/status.json"
GROVE_BACKUP_RULES_ON=false
grove_backup_retention_status_set "2026-12-03"
status_shape+="## declined since a day · rules off"$'\n'"$(jq -S . "$ROOT/recs/status.json")"$'\n\n'
printf '{"result":"ok","last_ok":"x"}\n' >"$ROOT/recs/status.json"
GROVE_BACKUP_RULES_ON=null
grove_backup_retention_status_set ""
status_shape+="## rules never read"$'\n'"$(jq -S . "$ROOT/recs/status.json")"
play_snap_verify dir="$snapdir" name=status.retention actual="$status_shape" || failed=1
echo "   a status that cannot be read is named, and left as it was"
printf 'not json\n' >"$ROOT/recs/status.json"
grove_backup_retention_status_set "" 2>"$ROOT/status.err"; rc=$?
claim "an unreadable status · a malfunction, rc 1" "$rc" 1
claim "an unreadable status · names the write that failed" "$(grep -c 'could not write the retention facts into status.json' "$ROOT/status.err")" 1
claim "an unreadable status · the file stays as it was" "$(cat "$ROOT/recs/status.json")" "not json"

[[ "$failed" -ne 0 ]] && exit 1
echo "🌲 all claims passed ✔"
