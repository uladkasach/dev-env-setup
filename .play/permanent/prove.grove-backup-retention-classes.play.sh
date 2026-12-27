#!/usr/bin/env bash
######################################################################
# .what = each retention transformer, over a caselist: dates and words in, one word out
#
# .why the class of a snapshot decides what the bucket expires, so each rule is claimed at
#   its boundary: the iso week edge, the month edge, the year edge, the newest, an archived
#   snapshot, and a day that reads as no date [i001, i002, i003, i007]
#
# guarantee:
#   - READ-ONLY, no aws, no clock: every transformer is pure
######################################################################

set -u

HERE="$(cd "$(dirname "${BASH_SOURCE[0]}")/../.." && pwd)"
# shellcheck source=/dev/null
source "$HERE/src/grove.provision/5.devtools/5.27.backup/grove.backup.sh"

failed=0
claim() { # <name> <got> <want>
  if [[ "$2" == "$3" ]]; then echo "   • $1 ✔"; else echo "   💥 MalfunctionError: $1 · got '$2', want '$3'" >&2; failed=1; fi
}

echo "🌲 prove.grove-backup-retention-classes"

echo "   class_get · put day, successor day, storage class → class [i002, i003]"
# put|successor|storage|want|case   (a pipe, since a tab run would fold an empty successor)
while IFS='|' read -r put succ storage want name; do
  got="$(grove_backup_retention_class_get "$put" "$succ" "$storage")"
  claim "$name" "$got" "$want"
done <<'CASES'
2026-12-14|2026-12-15|STANDARD|day|a successor the next day of the same week
2026-12-14|2026-12-14|STANDARD|day|a successor the same day
2026-12-13|2026-12-14|STANDARD|week|a sunday and its monday cross the iso week
2026-12-07|2026-12-14|STANDARD|week|a successor a week on, the same month
2026-12-30|2027-01-02|STANDARD|month|a successor in the next month
2026-12-31|2027-01-01|STANDARD|month|a successor across the year edge
2026-12-28|2027-01-01|STANDARD|month|one iso week, two months: the month wins
2026-12-14||STANDARD|keep|no successor is the newest [i001]
2026-12-14||DEEP_ARCHIVE|keep|the newest stays keep, archived or not [i001]
2026-12-14|2026-12-15|DEEP_ARCHIVE|month|an archived snapshot with a successor is month [i003]
2026-12-14|2026-12-15|GLACIER_IR|day|an infrequent tier is no archive
CASES

grove_backup_retention_class_get "not-a-day" "2026-12-15" STANDARD >/dev/null; claim "a put that reads as no date is unclassed" "$?" 2
grove_backup_retention_class_get "2026-12-14" "2026-13-45" STANDARD >/dev/null; claim "a successor that reads as no date is unclassed" "$?" 2
grove_backup_retention_class_get "" "2026-12-15" STANDARD >/dev/null; claim "an empty put day is unclassed" "$?" 2

echo "   tag_value_get · class and kind → tag value (S20)"
claim "files day"    "$(grove_backup_retention_tag_value_get day files)" day
claim "files week"   "$(grove_backup_retention_tag_value_get week files)" week
claim "chain day"    "$(grove_backup_retention_tag_value_get day chain)" day.chain
claim "chain week"   "$(grove_backup_retention_tag_value_get week chain)" week.chain
claim "chain month"  "$(grove_backup_retention_tag_value_get month chain)" month
claim "chain keep"   "$(grove_backup_retention_tag_value_get keep chain)" keep

echo "   windows · the class table (S20, F40)"
claim "day is 7"         "${GROVE_BACKUP_CLASS_WINDOW_DAYS[day]}" 7
claim "week is 31"       "${GROVE_BACKUP_CLASS_WINDOW_DAYS[week]}" 31
claim "day.chain is 28"  "${GROVE_BACKUP_CLASS_WINDOW_DAYS[day.chain]}" 28
claim "week.chain is 52" "${GROVE_BACKUP_CLASS_WINDOW_DAYS[week.chain]}" 52

echo "   snapshot_is_legacy · known tag, lastmod, marker day [i007]"
is_legacy() { grove_backup_snapshot_is_legacy "$@" && echo yes || echo no; }
claim "untagged, put before the marker"   "$(is_legacy '' 2026-12-10T08:00:00Z 2026-12-15)" yes
claim "untagged, put the marker day"      "$(is_legacy '' 2026-12-15T08:00:00Z 2026-12-15)" no
claim "untagged, put after the marker"    "$(is_legacy '' 2026-12-16T08:00:00Z 2026-12-15)" no
claim "tagged, put before the marker"     "$(is_legacy day 2026-12-10T08:00:00Z 2026-12-15)" no
claim "untagged, no marker yet"           "$(is_legacy '' 2026-12-10T08:00:00Z '')" yes

echo "   tag_write_decision_get · bucket tag, planned tag (F36)"
decide() { grove_backup_retention_tag_write_decision_get "$@"; }
claim "the bucket has no tag"          "$(decide '' day)" write
claim "the bucket agrees"              "$(decide day day)" skip
claim "a stray day on a month"         "$(decide day month)" write
claim "a migrate stands"               "$(decide migrate day)" adopt
claim "a migrate beside a keep"        "$(decide migrate keep)" adopt
claim "a frozen the plan classes"      "$(decide frozen month)" write

echo "   run_verdict_get · failed, fault, clock, declined, days, landed → exit, glyph, causes (F45)"
verdict() { grove_backup_run_verdict_get "$@" | tr '\t' '|'; }
claim "all quiet"                         "$(verdict 0 0 0 0 0 1)" '0|✓|'
claim "a decline inside its window"       "$(verdict 0 0 0 1 3 1)" '0|🌙|decline'
claim "a decline, no tag ever landed"     "$(verdict 0 0 0 1 40 0)" '0|🌙|decline'
claim "a decline at 7 days"               "$(verdict 0 0 0 1 7 1)" '0|🌙|decline'
claim "a decline past 7 days"             "$(verdict 0 0 0 1 8 1)" '2|✋|decline'
claim "the clock is off"                  "$(verdict 0 0 1 0 0 1)" '2|✋|clock'
claim "the clock off and an aged decline" "$(verdict 0 0 1 1 9 1)" '2|✋|clock,decline'
claim "a tag fault"                       "$(verdict 0 1 0 0 0 1)" '1|💥|fault'
claim "a backup failed"                   "$(verdict 1 0 0 0 0 1)" '1|💥|backup'
claim "a fault beats a clock"             "$(verdict 0 1 1 0 0 1)" '1|💥|fault'
claim "a failed backup beats a decline"   "$(verdict 1 0 0 1 9 1)" '1|💥|backup'

echo "   put_date_get · the earlier of the key day and the lastmod day (F31)"
k="grove=g/bound=inside/user=u/clone=r/date=2026-12-15.tar.gz"
claim "the clock is true"             "$(grove_backup_put_date_get "$k" 2026-12-15T09:00:00Z)" 2026-12-15
claim "the clock ran ahead"           "$(grove_backup_put_date_get "$k" 2026-12-12T09:00:00Z)" 2026-12-12
claim "a recover copy, lastmod later" "$(grove_backup_put_date_get "$k" 2026-12-20T09:00:00Z)" 2026-12-15
ck="grove=g/bound=inside/user=u/home=.claude/chain=2026-12-15T0800Z/seg=0001.tar.gz"
claim "a chain reads its stamp day"   "$(grove_backup_put_date_get "$ck" 2026-12-20T09:00:00Z)" 2026-12-15

echo "   units_latest · a recovered old day never outranks the real newest [i001]"
nk="grove=g/bound=inside/user=u/clone=r/date=2026-12-18.tar.gz"
ok="grove=g/bound=inside/user=u/clone=r/date=2026-11-28.tar.gz"
newest="$(printf '%s\t%s\tSTANDARD\n' "$nk" 2026-12-18T09:00:00Z "$ok" 2026-12-20T09:00:00Z | grove_backup_units_latest | cut -f2)"
claim "a recover copy, lastmod later, ranks below the real newest" "$newest" "$nk"

echo "   snapshot_classes_get · the class derivation marks the restore's own newest keep [i001]"
tb="grove=g/bound=inside/user=u/clone=r"
# a tie on put day: a key dated ahead (put 12-12 by its lastmod) and a recover copy (put 12-12 by its key)
tie="$(printf '%s\t%s\tSTANDARD\n' "$tb/date=2026-12-15.tar.gz" 2026-12-12T09:00:00Z "$tb/date=2026-12-12.tar.gz" 2026-12-14T09:00:00Z)"
tie_newest_key="$(grove_backup_units_latest <<<"$tie" | cut -f2)"
tie_snaps="$(mktemp)"; grove_backup_retention_snapshots_get user=u/clone=r <<<"$tie" >"$tie_snaps"
tie_keep="$(grove_backup_retention_snapshot_classes_get "$tie_snaps" | awk -F'\t' '$3 == "keep" { print $1 }')"
claim "the restore's newest, on a put-day tie" "$tb/date=$tie_keep.tar.gz" "$tie_newest_key"
# two chains on one day: the later stamp is the newest, whatever the lastmod order
cb="grove=g/bound=inside/user=u/home=.claude"
chains="$(printf '%s\t%s\tSTANDARD\n' "$cb/chain=2026-12-15T0900Z/seg=0000.tar.gz" 2026-12-15T09:00:00Z "$cb/chain=2026-12-15T0800Z/seg=0000.tar.gz" 2026-12-15T10:00:00Z)"
chain_index="$(mktemp)"; printf '%s\n' "$chains" >"$chain_index"
chain_newest="$(grove_backup_chain_segs "$chain_index" user=u/home=.claude | head -n 1 | cut -f1)"
chain_snaps="$(mktemp)";grove_backup_retention_snapshots_get user=u/home=.claude <<<"$chains" >"$chain_snaps"
chain_keep="$(grove_backup_retention_snapshot_classes_get "$chain_snaps" | awk -F'\t' '$3 == "keep" { print $1 }')"
claim "the restore's newest chain, on a same-day pair" "$chain_keep" "$chain_newest"
rm -f "$tie_snaps" "$chain_snaps" "$chain_index"

echo "   key_is_snapshot · a dot prefix is a record, never a snapshot (F44)"
is_snap() { grove_backup_key_is_snapshot "$1" && echo yes || echo no; }
claim "a tree snapshot"      "$(is_snap "$k")" yes
claim "a chain segment"      "$(is_snap "$ck")" yes
claim "the proof receipt"    "$(is_snap 'grove=g/bound=inside/.proof/migration.json')" no

echo "   latest_object_time · the date of a grove's latest backup, never its proof receipt (F44)"
lot_list="$(mktemp)"
printf '%s\t%s\tSTANDARD\n' "$k" 2026-12-15T09:00:00Z 'grove=g/bound=inside/.proof/migration.json' 2026-12-19T09:00:00Z >"$lot_list"
claim "a receipt newer than every snapshot sets no date" "$(grove_backup_latest_object_time "$lot_list")" 2026-12-15T09:00Z
printf '%s\t%s\tSTANDARD\n' 'grove=g/bound=inside/.proof/migration.json' 2026-12-19T09:00:00Z >"$lot_list"
claim "a list of a receipt alone names no date" "$(grove_backup_latest_object_time "$lot_list")" ""
rm -f "$lot_list"

echo "   snapshot_keys_get · the objects of one snapshot, in write order"
bound="grove=g/bound=inside"
list="$(printf '%s\t2026-12-15T08:00:00Z\tSTANDARD\n' \
  "$bound/user=u/clone=r/date=2026-12-14.tar.gz" "$bound/user=u/clone=r/date=2026-12-15.tar.gz" \
  "$bound/user=u/home=.claude/chain=2026-12-15T0800Z/seg=0000.tar.gz" \
  "$bound/user=u/home=.claude/chain=2026-12-15T0800Z/seg=0001.tar.gz" \
  "$bound/user=u/home=.claude/chain=2026-12-15T0800Z/seg=0002.tar.gz" \
  "$bound/user=u/home=.claude/chain=2026-12-16T0800Z/seg=0001.tar.gz" \
  "$bound/user=u/home=.claude/chain=2026-12-17T0800Z/seg=0000.tar.gz" \
  "$bound/user=u/home=.claude/chain=2026-12-17T0800Z/seg=0002.tar.gz")"
claim "a files day: its one key" \
  "$(grove_backup_snapshot_keys_get user=u/clone=r 2026-12-14 <<<"$list")" "$bound/user=u/clone=r/date=2026-12-14.tar.gz"
claim "a chain: segments, then the base last" \
  "$(grove_backup_snapshot_keys_get user=u/home=.claude 2026-12-15T0800Z <<<"$list" | sed 's|.*/seg=||; s|\.tar\.gz||' | tr '\n' ' ')" "0001 0002 0000 "
grove_backup_snapshot_keys_get user=u/home=.claude 2026-12-16T0800Z <<<"$list" >/dev/null 2>/dev/null; claim "a chain with no base is refused" "$?" 2
grove_backup_snapshot_keys_get user=u/home=.claude 2026-12-17T0800Z <<<"$list" >/dev/null 2>/dev/null; claim "a chain with a gap is refused" "$?" 2
claim "a chain with no base names no key" \
  "$(grove_backup_snapshot_keys_get user=u/home=.claude 2026-12-16T0800Z <<<"$list" 2>/dev/null)" ""

echo "   clock_skew_keys_get · a put whose key day differs from its lastmod day"
puts="$(mktemp)"; printf '%s\n' "$bound/user=u/clone=r/date=2026-12-15.tar.gz" >"$puts"
skew() { printf '%s\t%s\tSTANDARD\n' "$bound/user=u/clone=r/date=2026-12-15.tar.gz" "$1" | grove_backup_clock_skew_keys_get "$puts"; }
claim "a true clock"                      "$(skew 2026-12-15T09:00:00Z)" ""
claim "a clock a day behind"              "$(skew 2026-12-16T09:00:00Z)" "$bound/user=u/clone=r/date=2026-12-15.tar.gz"
claim "a clock a day ahead"               "$(skew 2026-12-14T09:00:00Z)" "$bound/user=u/clone=r/date=2026-12-15.tar.gz"
claim "5 minutes past a utc midnight"     "$(skew 2026-12-16T00:05:00Z)" ""
claim "5 minutes before a utc midnight"   "$(skew 2026-12-14T23:55:00Z)" ""
claim "a key this step did not put"       "$(printf '%s\t%s\tSTANDARD\n' "$bound/user=u/clone=x/date=2026-12-10.tar.gz" 2026-12-16T09:00:00Z | grove_backup_clock_skew_keys_get "$puts")" ""
rm -f "$puts"

echo "   retention_recent_keys_get · the keys whose key day is the day of their own put"
today="$(date -u +%F)"; stamp="${today}T0800Z"; recent_list="$(mktemp)"
printf '%s\t%s\tSTANDARD\n' \
  "$bound/user=u/clone=r/date=$today.tar.gz" "${today}T09:00:00Z" \
  "$bound/user=u/home=.claude/chain=$stamp/seg=0000.tar.gz" "${today}T08:00:00Z" \
  "$bound/user=u/home=.claude/chain=$stamp/seg=0003.tar.gz" "${today}T20:00:00Z" \
  "$bound/user=u/clone=r/date=2020-01-01.tar.gz" "${today}T09:00:00Z" >"$recent_list"
got="$(grove_backup_retention_recent_keys_get "$recent_list")"
claim "a files key put today is read"            "$(grep -c 'date='"$today" <<<"$got")" 1
claim "a chain base at its stamp is read"        "$(grep -c 'seg=0000' <<<"$got")" 1
claim "a later chain segment is never read"      "$(grep -c 'seg=0003' <<<"$got")" 0
claim "an old files key is never read"           "$(grep -c '2020-01-01' <<<"$got")" 0
claim "a chain's later segment names no skew"    "$(printf '%s\t%s\tSTANDARD\n' "$bound/user=u/home=.claude/chain=$stamp/seg=0003.tar.gz" "$(date -u -d "$today +1 day" +%F)T09:00:00Z" | grove_backup_clock_skew_keys_get <(printf '%s\n' "$got"))" ""
rm -f "$recent_list"

[[ "$failed" -ne 0 ]] && exit 1
echo "🌲 all claims passed ✔"
exit 0
