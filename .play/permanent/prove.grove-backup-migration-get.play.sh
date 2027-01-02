#!/usr/bin/env bash
######################################################################
# .what = `git.forest.backup.migration.get` reads each grove's receipt into one table: ✓ only on four
#   zeros and a bound that has not moved past 1%, and the one line infra's gate reads follows
#
# .why a gate that reads ✓ on a grove with a count above zero, or on a receipt the bound has outgrown,
#   turns infra's rules on over snapshots a keeper still needs
#
# guarantee:
#   - no aws: the grove prefixes, each receipt, and each list are local files
######################################################################
set -u
# one answer names the bucket's file, which an admin's own box has elsewhere: pinned, so each box reads the same
export GROVE_BACKUP_BUCKET_FILE=/etc/grove/backup.bucket

HERE="$(cd "$(dirname "${BASH_SOURCE[0]}")/../.." && pwd)"
# shellcheck source=/dev/null
source "$HERE/.agent/repo=.this/role=any/skills/git.forest.backup.migration.get.sh"

failed=0
claim() { # <name> <got> <want>
  if [[ "$2" == "$3" ]]; then echo "   • $1 ✔"; else echo "   💥 MalfunctionError: $1 · got '$2', want '$3'" >&2; failed=1; fi
}

echo "🌲 prove.grove-backup-migration-get"

ROOT="$(mktemp -d)"
trap 'rm -rf "$ROOT"' EXIT

grove_backup_reach_check() { GROVE_BACKUP_GROVE=admin; GROVE_BACKUP_BUCKET=bkt; return 0; }
GROVES="alpha beta gamma"
grove_backup_s3_prefixes() { for s in $GROVES; do echo "grove=$s/"; done >"$1"; }
grove_backup_s3_list_grove() { cp "$ROOT/list.$1" "$2"; }
grove_backup_s3_get() { local s="${1#grove=}"; s="${s%%/*}"; [[ -f "$ROOT/rcp.$s" ]] || return 6; cp "$ROOT/rcp.$s" "$2"; }
run() { ( forest_main "$@" ) >"$ROOT/out" 2>&1; }

# a list of <n> snapshots in a grove's bound
list_make() { local s="$1" n="$2" i; : >"$ROOT/list.$s"; for ((i = 1; i <= n; i++)); do printf 'grove=%s/bound=inside/user=u/clone=c%s/date=2026-12-0%s.tar.gz\t2026-12-0%sT08:00:00Z\tSTANDARD\n' "$s" "$i" "$((i % 9))" "$((i % 9))" >>"$ROOT/list.$s"; done; }
# a receipt: <slug> <legacy> <bound objects>
rcp_make() { jq -nc --argjson l "$2" --argjson o "$3" '{stamp: "2026-12-18T08:00:00Z", counts: {legacy_without_migrate: $l, old_versions_without_migrate: 0, keepers_in_old_lane: 0, keepers_bad_head: 0}, bound_objects: $o}' >"$ROOT/rcp.$1"; }

echo "   three groves: one proven, one with a count, one with no receipt"
list_make alpha 50; list_make beta 50; list_make gamma 50
rcp_make alpha 0 50; rcp_make beta 3 50; rm -f "$ROOT/rcp.gamma"
run; rc=$?
claim "mixed · exits 2" "$rc" 2
claim "mixed · the proven grove reads ✓" "$(grep -c '✓ alpha' "$ROOT/out")" 1
claim "mixed · a count above zero reads ✗, and names it" "$(grep -c '✗ beta · a count above zero: legacy_without_migrate 3' "$ROOT/out")" 1
claim "mixed · no receipt reads ✗" "$(grep -c '✗ gamma · no receipt' "$ROOT/out")" 1
claim "mixed · no receipt names both fixes" "$(grep -c 'no box: rhx git.forest.backup.migrate --grove gamma' "$ROOT/out")" 1
claim "mixed · the gate line says not ready" "$(grep -c "✋ not ready: infra's rules must stay off until every grove is ✓ (2 of 3 not proven)" "$ROOT/out")" 1
snap_mixed="$(cat "$ROOT/out")"

echo "   all three proven"
rcp_make beta 0 50; rcp_make gamma 0 50
run; rc=$?
claim "proven · exits 0" "$rc" 0
claim "proven · the gate line says ready" "$(grep -c '✓ ready: every grove proven (3 groves)' "$ROOT/out")" 1
snap_proven="$(cat "$ROOT/out")"

echo "   a bound that moved past 1% since the proof"
list_make beta 60
run; rc=$?
claim "stale · exits 2" "$rc" 2
claim "stale · reads ✗, with the two counts" "$(grep -c '✗ beta · a stale receipt: 50 objects then, 60 now' "$ROOT/out")" 1
snap_stale="$(cat "$ROOT/out")"
list_make beta 50

echo "   a receipt is no snapshot"
printf 'grove=alpha/bound=inside/.proof/migration.json\t2026-12-18T08:00:00Z\tSTANDARD\n' >>"$ROOT/list.alpha"
run; rc=$?
claim "dot prefix · the object count never takes the receipt" "$rc" 0

echo "   an unreadable receipt"
printf 'not json' >"$ROOT/rcp.beta"
run; rc=$?
claim "unreadable · exits 2" "$rc" 2
claim "unreadable · reads ✗" "$(grep -c '✗ beta · an unreadable receipt' "$ROOT/out")" 1
snap_unreadable="$(cat "$ROOT/out")"

echo "   a seat that cannot list the bucket"
grove_backup_s3_prefixes() { return 3; }
run; rc=$?
claim "denied list · exits 2" "$rc" 2
claim "denied list · names the admin tier" "$(grep -c "admin tier's" "$ROOT/out")" 1
snap_denied="$(cat "$ROOT/out")"

echo "   a list that faulted"
grove_backup_s3_prefixes() { return 5; }
run; rc=$?
claim "faulted list · exits 1" "$rc" 1
claim "faulted list · names the fault, as a malfunction" "$(grep -c '💥 MalfunctionError: the bucket.s groves could not be listed' "$ROOT/out")" 1
snap_faulted="$(cat "$ROOT/out")"

echo "   a receipt read that faulted"
grove_backup_s3_prefixes() { for s in $GROVES; do echo "grove=$s/"; done >"$1"; }
list_make beta 50; rcp_make beta 0 50
s3_get_orig="$(declare -f grove_backup_s3_get)"
grove_backup_s3_get() { [[ "$1" == grove=beta/* ]] && { GROVE_BACKUP_AWS_ERR="the endpoint reset the connection"; return 5; }; local s="${1#grove=}"; s="${s%%/*}"; [[ -f "$ROOT/rcp.$s" ]] || return 6; cp "$ROOT/rcp.$s" "$2"; }
run; rc=$?
claim "receipt fault · exits 2" "$rc" 2
claim "receipt fault · names the grove and the cause" "$(grep -c '✗ beta · the receipt could not be read: the endpoint reset the connection' "$ROOT/out")" 1
claim "receipt fault · the other groves still read" "$(grep -c '✓ alpha' "$ROOT/out")" 1
snap_receipt_fault="$(cat "$ROOT/out")"
eval "$s3_get_orig"

echo "   a grove whose list faulted"
grove_backup_s3_list_grove() { [[ "$1" == beta ]] && { GROVE_BACKUP_AWS_ERR="the endpoint timed out"; return 1; }; cp "$ROOT/list.$1" "$2"; }
rcp_make beta 0 50
run; rc=$?
claim "list fault · exits 1" "$rc" 1
claim "list fault · names the grove, as a malfunction" "$(grep -c '💥 MalfunctionError: could not list beta' "$ROOT/out")" 1
claim "list fault · names the cause" "$(grep -c 'the endpoint timed out' "$ROOT/out")" 1
snap_list_fault="$(cat "$ROOT/out")"
grove_backup_s3_list_grove() { cp "$ROOT/list.$1" "$2"; }

echo "   a bucket with no grove"
GROVES=""
run; rc=$?
claim "zero groves · exits 2, never ready" "$rc" 2
claim "zero groves · the gate line says not ready, for there is none, and where to look" "$(grep -c -e "✋ not ready: no grove has a backup in this bucket" -e "see that it is the bucket you meant: cat " "$ROOT/out")" 2
claim "zero groves · no grove reads ✓" "$(grep -c '├─ ✓\|└─ ✓' "$ROOT/out")" 0
snap_zero="$(cat "$ROOT/out")"
GROVES="alpha beta gamma"

echo "   an argument the read does not take"
run --nope; rc=$?
claim "unknown argument · exits 2" "$rc" 2
claim "unknown argument · names it, and the help" "$(grep -c "unknown argument '--nope'" "$ROOT/out")" 1
snap_unknown_arg="$(cat "$ROOT/out")"

source "$HERE/.play/permanent/play.snap.operations.sh"
snapdir="$HERE/.play/permanent/prove.grove-backup-migration-get.snap"
play_snap_verify dir="$snapdir" name=forest.mixed  actual="$snap_mixed"  || failed=1
play_snap_verify dir="$snapdir" name=forest.proven actual="$snap_proven" || failed=1
play_snap_verify dir="$snapdir" name=forest.stale actual="$snap_stale" || failed=1
play_snap_verify dir="$snapdir" name=forest.unreadable actual="$snap_unreadable" || failed=1
play_snap_verify dir="$snapdir" name=refuse.list-denied actual="$snap_denied" || failed=1
play_snap_verify dir="$snapdir" name=refuse.list-faulted actual="$snap_faulted" || failed=1
play_snap_verify dir="$snapdir" name=forest.receipt-fault actual="$snap_receipt_fault" || failed=1
play_snap_verify dir="$snapdir" name=refuse.grove-list-fault actual="$snap_list_fault" || failed=1
play_snap_verify dir="$snapdir" name=forest.zero-groves actual="$snap_zero" || failed=1
play_snap_verify dir="$snapdir" name=refuse.unknown-arg actual="$snap_unknown_arg" || failed=1

[[ "$failed" -ne 0 ]] && { sed 's/^/      │ /' "$ROOT/out" >&2; echo "💥 MalfunctionError: a claim failed" >&2; exit 1; }
echo "🌲 all claims passed ✔"
