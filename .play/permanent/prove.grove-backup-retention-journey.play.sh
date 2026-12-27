#!/usr/bin/env bash
######################################################################
# .what = the retention journey of one grove, end to end on one fake bucket: legacy snapshots stay the
#   migrate's, a pass labels the newest, the migrate lets the legacy go, the proof and the forest read
#   say ✓, and a later put stales the receipt until the next proof
#
# .why each piece has its own clamp; this one proves they compose on one timeline, so a label a pass
#   wrote and a tag the migrate wrote never undo each other [i001, i003]
#
# guarantee:
#   - no aws: the list, the versions, each tag seam, and the receipt are local files
######################################################################
set -u

HERE="$(cd "$(dirname "${BASH_SOURCE[0]}")/../.." && pwd)"
# shellcheck source=/dev/null
source "$HERE/.agent/repo=.this/role=any/skills/git.forest.backup.migration.get.sh"
# shellcheck source=/dev/null
source "$HERE/.agent/repo=.this/role=any/skills/git.grove.backup.migration.verify.sh"

failed=0
claim() { # <name> <got> <want>
  if [[ "$2" == "$3" ]]; then echo "   • $1 ✔"; else echo "   💥 MalfunctionError: $1 · got '$2', want '$3'" >&2; failed=1; fi
}

echo "🌲 prove.grove-backup-retention-journey"

ROOT="$(mktemp -d)"
trap 'rm -rf "$ROOT"' EXIT
GROVE_BACKUP_GROVE=g
GROVE_BACKUP_BUCKET=bkt
mkdir -p "$ROOT/recs"
echo 2026-12-01 >"$ROOT/recs/since.txt"

grove_backup_reach_check() { GROVE_BACKUP_GROVE=g; GROVE_BACKUP_BUCKET=bkt; return 0; }
grove_backup_state_dir() { printf '%s/recs' "$ROOT"; }

LIST="$ROOT/list.tsv"; VERS="$ROOT/versions.tsv"; TAGS="$ROOT/tags.tsv"; VTAGS="$ROOT/vtags.tsv"; CALLS="$ROOT/calls.log"
grove_backup_s3_list() { cp "$LIST" "$2"; }
grove_backup_s3_list_grove() { awk -F'\t' -v p="grove=$1/" 'index($1, p) == 1' "$LIST" >"$2"; }
grove_backup_s3_versions_get() { cp "$VERS" "$2"; }
grove_backup_tag_get() { awk -F'\t' -v k="$1" '$1 == k { print $2 }' "$TAGS" | tail -n 1 >"$2"; }
grove_backup_tag_set() { echo "set $1 $2" >>"$CALLS"; printf '%s\t%s\n' "$1" "$2" >>"$TAGS"; }
grove_backup_s3_version_tag_get() { awk -F'\t' -v k="$1" -v v="$2" '$1 == k && $2 == v { print $3 }' "$VTAGS" | tail -n 1 >"$3"; }
grove_backup_s3_version_tag_set() { echo "vset $1 $2 $3" >>"$CALLS"; printf '%s\t%s\t%s\n' "$1" "$2" "$3" >>"$VTAGS"; }
grove_backup_s3_head() { printf 'abc123\tSTANDARD\tNone\n' >"$2"; }
grove_backup_s3_put() { echo "put $2" >>"$CALLS"; cp "$1" "$ROOT/rcp.g"; }
grove_backup_s3_get() { [[ -f "$ROOT/rcp.g" ]] || return 6; cp "$ROOT/rcp.g" "$2"; }
grove_backup_s3_prefixes() { echo "grove=g/" >"$1"; }
grove_backup_migration_aside_check() { printf 'ok\ttree o/r/t\nok\tchain .claude\n'; }

b="grove=g/bound=inside/user=u/clone=a"
tag_of() { awk -F'\t' -v k="$b/date=$1.tar.gz" '$1 == k { print $2 }' "$TAGS" | tail -n 1; }
# one put on <day>: the object and its current version
put() {
  printf '%s\t%sT08:00:00Z\tSTANDARD\n' "$b/date=$1.tar.gz" "$1" >>"$LIST"
  printf '%s\tv-%s\tversion\ttrue\t%sT08:00:00Z\t10\tSTANDARD\n' "$b/date=$1.tar.gz" "$1" "$1" >>"$VERS"
}
migrate() { ( migrate_main --mode apply ) >"$ROOT/out" 2>&1; }
prove() { ( prove_main ) >"$ROOT/out" 2>&1; }
forest() { ( forest_main ) >"$ROOT/out" 2>&1; }
# the text a human reads, per stage: the temp root masked, every other byte read
# shellcheck source=/dev/null
source "$HERE/.play/permanent/play.snap.operations.sh"
snapdir="$HERE/.play/permanent/prove.grove-backup-retention-journey.snap"
snap() { play_snap_verify dir="$snapdir" name="$1" actual="$(sed -e "s|$ROOT|<root>|g" -e 's|proven [0-9][0-9-]*T[0-9:]*Z|proven <when>|' -e "s|$HERE|<checkout>|g" "$ROOT/out")" || failed=1; }

: >"$LIST"; : >"$VERS"; : >"$TAGS"; : >"$VTAGS"; : >"$CALLS"
put 2026-11-01; put 2026-11-02; put 2026-11-03
# an old version under a legacy key, overwritten once
printf '%s\tv-old\tversion\tfalse\t2026-10-30T08:00:00Z\t10\tSTANDARD\n' "$b/date=2026-11-01.tar.gz" >>"$VERS"

echo "   before the first label: legacy is the migrate's alone"
grove_backup_retention_subject_converge user=u/clone=a files
claim "a pass over legacy writes no tag" "$(grep -c '^set' "$CALLS")" 0

echo "   the first pass since the marker labels its own put"
put 2026-12-05
grove_backup_retention_subject_converge user=u/clone=a files
claim "the new newest keeps, never expires [i001]" "$(tag_of 2026-12-05)" keep
claim "a legacy snapshot is left untouched" "$(tag_of 2026-11-03)" ""

echo "   the grove is not proven before the migrate"
prove; rc=$?
claim "proof · exits 2" "$rc" 2
snap prove.unmigrated
claim "proof · three legacy snapshots without migrate" "$(jq -r .counts.legacy_without_migrate "$ROOT/rcp.g")" 3
forest; rc=$?
claim "forest read · not ready, exits 2" "$rc" 2
snap forest.unmigrated
claim "forest read · names the count" "$(grep -c '✗ g · a count above zero' "$ROOT/out")" 1

echo "   the migrate lets the legacy go, and leaves the pass's keeper alone"
migrate; rc=$?
claim "migrate · exits 0" "$rc" 0
snap migrate
claim "migrate · every legacy snapshot is migrate" "$(tag_of 2026-11-01)$(tag_of 2026-11-02)$(tag_of 2026-11-03)" migratemigratemigrate
claim "migrate · the keeper is never rewritten" "$(grep -c "set $b/date=2026-12-05" "$CALLS")" 1
claim "migrate · the old version is migrate, by its id" "$(grep -c 'vset .* v-old migrate' "$CALLS")" 1
: >"$CALLS"
migrate
claim "a migrate rerun writes no tag" "$(grep -c '^v\?set' "$CALLS")" 0

echo "   the proof and the forest read say ✓"
prove; rc=$?
claim "proof · exits 0" "$rc" 0
snap prove.proven
forest; rc=$?
claim "forest read · ready, exits 0" "$rc" 0
snap forest.ready
claim "forest read · the gate line" "$(grep -c '✓ ready: every grove proven' "$ROOT/out")" 1

echo "   a later pass labels the prior newest, and a migrated tag is never undone"
: >"$CALLS"
put 2026-12-06
grove_backup_retention_subject_converge user=u/clone=a files
claim "the prior newest becomes a class of its dates" "$(tag_of 2026-12-05)" day
claim "the new newest keeps" "$(tag_of 2026-12-06)" keep
claim "no migrate tag is rewritten" "$(grep -c "set .*2026-11-0" "$CALLS")" 0

echo "   the bound moved since the proof: the receipt reads stale until the next proof"
put 2026-12-07; put 2026-12-08
forest; rc=$?
claim "stale · not ready, exits 2" "$rc" 2
snap forest.stale
claim "stale · names the receipt" "$(grep -c 'a stale receipt' "$ROOT/out")" 1
grove_backup_retention_subject_converge user=u/clone=a files
prove; rc=$?
claim "re-proof · exits 0" "$rc" 0
forest; rc=$?
claim "re-proof · the forest read is ready again" "$rc" 0
snap forest.reproven

[[ "$failed" -ne 0 ]] && { sed 's/^/      │ /' "$ROOT/out" >&2; echo "💥 MalfunctionError: a claim failed" >&2; exit 1; }
echo "🌲 all claims passed ✔"
