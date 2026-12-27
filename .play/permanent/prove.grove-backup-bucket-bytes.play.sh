#!/usr/bin/env bash
######################################################################
# .what = `git.tree.backup.cost.get --bucket` counts current, noncurrent, and past-window bytes
#
# .why the leak monitor: a noncurrent version no tagged class leaves behind is invisible to a tag read,
#   so the count reads each version's successor's age, a delete marker included, and a version
#   whose successor is fresh is never named
#
# guarantee:
#   - READ-ONLY, no aws: the version list is a local fixture, dated against now
######################################################################

set -u

HERE="$(cd "$(dirname "${BASH_SOURCE[0]}")/../.." && pwd)"
# shellcheck source=/dev/null
source "$HERE/.agent/repo=.this/role=any/skills/git.tree.backup.cost.get.sh"

failed=0
claim() { # <name> <got> <want>
  if [[ "$2" == "$3" ]]; then echo "   • $1 ✔"; else echo "   💥 MalfunctionError: $1 · got '$2', want '$3'" >&2; failed=1; fi
}

echo "🌲 prove.grove-backup-bucket-bytes"

at() { date -u -d "$1 days ago" +%FT%T+00:00; }
fixture="$(mktemp)"
jq -n --arg d1 "$(at 1)" --arg d40 "$(at 40)" --arg d60 "$(at 60)" --arg d90 "$(at 90)" '{
  V: [
    { k: "a", s: 100, l: true,  t: $d1 },
    { k: "a", s: 50,  l: false, t: $d60 },
    { k: "b", s: 10,  l: true,  t: $d40 },
    { k: "b", s: 70,  l: false, t: $d90 },
    { k: "c", s: 30,  l: false, t: $d90 }
  ],
  D: [ { k: "c", t: $d40 } ]
}' >"$fixture"

now="$(date -u +%s)"
IFS=$'\t' read -r cur non past <<<"$(cost_bytes_get "$fixture" "$now" 31)"
claim "current bytes: each latest version"                          "$cur" 110
claim "noncurrent bytes: each old version"                          "$non" 150
claim "past window: b's 70 (successor 40 days old) + c's 30 (a marker 40 days old), never a's 50 (successor 1 day old)" "$past" 100

IFS=$'\t' read -r _ _ past <<<"$(cost_bytes_get "$fixture" "$now" 365)"
claim "a wide window names none"                                    "$past" 0

# the render a human reads: a leak above zero names its cause; a clean bound names none
# shellcheck source=/dev/null
source "$HERE/.play/permanent/play.snap.operations.sh"
snapdir="$HERE/.play/permanent/prove.grove-backup-bucket-bytes.snap"
cost_versions_get() { cp "$fixture" "$1"; }
render="$(mktemp)"
cost_bucket >"$render" 2>&1
claim "the render names the cause above zero" "$(grep -c "above zero names an untagged version, or infra's rules not yet on" "$render")" 1
play_snap_verify dir="$snapdir" name=bucket.leak actual="$(cat "$render")" || failed=1
jq -n --arg d1 "$(at 1)" '{ V: [ { k: "a", s: 100, l: true, t: $d1 } ], D: [] }' >"$fixture"
cost_bucket >"$render" 2>&1
claim "a clean bound names no leak" "$(grep -c 'above zero' "$render")" 0
play_snap_verify dir="$snapdir" name=bucket.clean actual="$(cat "$render")" || failed=1
rm -f "$render"
jq -n --arg d1 "$(at 1)" --arg d40 "$(at 40)" --arg d60 "$(at 60)" --arg d90 "$(at 90)" '{
  V: [
    { k: "a", s: 100, l: true,  t: $d1 },
    { k: "a", s: 50,  l: false, t: $d60 },
    { k: "b", s: 10,  l: true,  t: $d40 },
    { k: "b", s: 70,  l: false, t: $d90 },
    { k: "c", s: 30,  l: false, t: $d90 }
  ],
  D: [ { k: "c", t: $d40 } ]
}' >"$fixture"

echo '{"V": null, "D": null}' >"$fixture"
claim "an empty bound reads zero, never an error" "$(cost_bytes_get "$fixture" "$now" 31)" $'0\t0\t0'

# the failures a human can meet: the version list faults, and the bucket is not reachable
render="$(mktemp)"
cost_versions_get() { GROVE_BACKUP_AWS_ERR="the endpoint timed out"; return 1; }
cost_bucket >"$render" 2>&1; rc=$?
claim "a list that faults · exits 1" "$rc" 1
claim "a list that faults · names the cause" "$(grep -c "could not list the versions of this grove's prefix · the endpoint timed out" "$render")" 1
play_snap_verify dir="$snapdir" name=bucket.list-fault actual="$(cat "$render")" || failed=1
grove_backup_box_runs_backup() { return 0; }
# the flag as a caller meets it: the whole contract stdout, header and three byte lines, through cost_main
grove_backup_reach_check() { GROVE_BACKUP_GROVE=grove-1; GROVE_BACKUP_BUCKET=bkt; return 0; }
cost_versions_get() { cp "$fixture" "$1"; }
jq -n --arg d1 "$(at 1)" --arg d40 "$(at 40)" --arg d90 "$(at 90)" '{
  V: [ { k: "b", s: 10, l: true, t: $d40 }, { k: "b", s: 70, l: false, t: $d90 }, { k: "a", s: 100, l: true, t: $d1 } ],
  D: []
}' >"$fixture"
( cost_main --bucket ) >"$render" 2>&1; rc=$?
claim "--bucket through cost_main · exits 0" "$rc" 0
claim "--bucket through cost_main · the header names the flag" "$(grep -c '^🗄️ git.tree.backup.cost.get --bucket$' "$render")" 1
claim "--bucket through cost_main · reads the three byte lines" "$(grep -c 'current:\|noncurrent:\|noncurrent past' "$render")" 3
play_snap_verify dir="$snapdir" name=bucket.flag actual="$(cat "$render")" || failed=1
grove_backup_reach_check() {
  GROVE_BACKUP_CAUSE="bucket name undeclared"
  GROVE_BACKUP_FIX="owed by ahbode/infrastructure: the bucket name, declared on the box at /etc/grove/backup.bucket (owed item 1)"
  return 2
}
( cost_main --bucket ) >"$render" 2>&1; rc=$?
claim "an unreachable bucket · exits 2" "$rc" 2
claim "an unreachable bucket · names the cause and the fix" "$(grep -c 'bucket name undeclared' "$render")" 1
claim "an unreachable bucket · reads no version" "$(grep -c 'current:' "$render")" 0
play_snap_verify dir="$snapdir" name=bucket.unreachable actual="$(cat "$render")" || failed=1
rm -f "$render"

rm -f "$fixture"
[[ "$failed" -ne 0 ]] && exit 1
echo "🌲 all claims passed ✔"
exit 0
