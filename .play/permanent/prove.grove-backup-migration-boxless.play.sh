#!/usr/bin/env bash
######################################################################
# .what = a grove with no box is let go from the admin tier: the plan first, then the tags over its whole
#   prefix, then the proof and the forest read say ✓ like any other grove
#
# .why with no pass and no grant of its own, this grove would stay in the bucket forever and keep infra's
#   rules off for every other; the admin form let it go without a keeper's neighbor labeled a keeper
#
# guarantee:
#   - no aws: the list, the versions, and each tag seam are local files
######################################################################
set -u

HERE="$(cd "$(dirname "${BASH_SOURCE[0]}")/../.." && pwd)"
# shellcheck source=/dev/null
source "$HERE/.agent/repo=.this/role=any/skills/git.forest.backup.migration.get.sh"
# shellcheck source=/dev/null
source "$HERE/.agent/repo=.this/role=any/skills/git.grove.backup.migration.verify.sh"
# shellcheck source=/dev/null
source "$HERE/.agent/repo=.this/role=any/skills/git.forest.backup.migrate.sh"

failed=0
claim() { # <name> <got> <want>
  if [[ "$2" == "$3" ]]; then echo "   • $1 ✔"; else echo "   💥 MalfunctionError: $1 · got '$2', want '$3'" >&2; failed=1; fi
}

echo "🌲 prove.grove-backup-migration-boxless"

ROOT="$(mktemp -d)"
trap 'rm -rf "$ROOT"' EXIT
mkdir -p "$ROOT/recs"

grove_backup_reach_check() { GROVE_BACKUP_GROVE=admin; GROVE_BACKUP_BUCKET=bkt; return 0; }
grove_backup_state_dir() { printf '%s/recs' "$ROOT"; }

LIST="$ROOT/list.tsv"; VERS="$ROOT/versions.tsv"; TAGS="$ROOT/tags.tsv"; VTAGS="$ROOT/vtags.tsv"; CALLS="$ROOT/calls.log"
DENY=0
LIST_FAULT=0 VERS_FAULT=0
grove_backup_s3_list_grove() {
  [[ "$LIST_FAULT" -eq 1 ]] && { GROVE_BACKUP_AWS_ERR="the endpoint timed out"; return 5; }
  awk -F'\t' -v p="grove=$1/" 'index($1, p) == 1' "$LIST" >"$2"
}
grove_backup_s3_list() { awk -F'\t' -v p="$1" 'index($1, p) == 1' "$LIST" >"$2"; }
grove_backup_s3_versions_get() {
  [[ "$VERS_FAULT" -eq 1 ]] && { GROVE_BACKUP_AWS_ERR="the endpoint timed out"; return 5; }
  awk -F'\t' -v p="$1" 'index($1, p) == 1' "$VERS" >"$2"
}
grove_backup_tag_get() { awk -F'\t' -v k="$1" '$1 == k { print $2 }' "$TAGS" | tail -n 1 >"$2"; }
grove_backup_tag_set() { [[ "$DENY" -eq 1 ]] && return 3; [[ "$DENY" -eq 2 ]] && { GROVE_BACKUP_AWS_ERR="no answer from aws in 60s"; return 5; }; echo "set $1 $2" >>"$CALLS"; printf '%s\t%s\n' "$1" "$2" >>"$TAGS"; }
grove_backup_s3_version_tag_get() { awk -F'\t' -v k="$1" -v v="$2" '$1 == k && $2 == v { print $3 }' "$VTAGS" | tail -n 1 >"$3"; }
grove_backup_s3_version_tag_set() { echo "vset $1 $2 $3" >>"$CALLS"; printf '%s\t%s\t%s\n' "$1" "$2" "$3" >>"$VTAGS"; }
grove_backup_s3_head() { printf 'abc123\tSTANDARD\tNone\n' >"$2"; }
grove_backup_s3_put() { echo "put $2" >>"$CALLS"; cp "$1" "$ROOT/rcp.z"; printf '%s\t2026-12-18T08:00:00Z\tSTANDARD\n' "$2" >>"$LIST"; }
grove_backup_s3_get() { local s="${1#grove=}"; s="${s%%/*}"; [[ -f "$ROOT/rcp.$s" ]] || return 6; cp "$ROOT/rcp.$s" "$2"; }
grove_backup_s3_prefixes() { echo "grove=z/" >"$1"; }
grove_backup_migration_aside_check() { printf 'ok\ttree o/r/t\nok\tchain .claude\n'; }

tag_of() { awk -F'\t' -v k="$1" '$1 == k { print $2 }' "$TAGS" | tail -n 1; }
run() { ( forest_migrate_main "$@" ) >"$ROOT/out" 2>&1; }
# snapshot the transcript of the last run, with the scratch root and the clock masked
source "$HERE/.play/permanent/play.snap.operations.sh"
snapdir="$HERE/.play/permanent/prove.grove-backup-migration-boxless.snap"
snap() { play_snap_verify dir="$snapdir" name="$1" actual="$(sed -e "s|$ROOT|<root>|g" -E -e 's/[0-9]{4}-[0-9]{2}-[0-9]{2}T[0-9:]+Z/<stamp>/g' "$ROOT/out")" || failed=1; }

old="grove=z/user=u/clone=a"            # the old lane: a grove with no box never moved into the bound
bnd="grove=z/bound=inside/user=u/clone=b"
reset() {
  printf '%s\t%s\tSTANDARD\n' \
    "$old/date=2026-10-01.tar.gz" 2026-10-01T08:00:00Z "$old/date=2026-10-02.tar.gz" 2026-10-02T08:00:00Z \
    "$bnd/date=2026-11-01.tar.gz" 2026-11-01T08:00:00Z "$bnd/date=2026-11-02.tar.gz" 2026-11-02T08:00:00Z >"$LIST"
  {
    printf '%s\tv1\tversion\ttrue\t2026-10-02T08:00:00Z\t10\tSTANDARD\n' "$old/date=2026-10-02.tar.gz"
    printf '%s\tv2\tversion\ttrue\t2026-11-02T08:00:00Z\t10\tSTANDARD\n' "$bnd/date=2026-11-02.tar.gz"
    printf '%s\tv0\tversion\tfalse\t2026-10-01T08:00:00Z\t10\tSTANDARD\n' "$old/date=2026-10-02.tar.gz"
  } >"$VERS"
  : >"$TAGS"; : >"$VTAGS"; : >"$CALLS"; DENY=0
  rm -rf "$ROOT/recs/forest-plan" "$ROOT/rcp.z"
}

reset
echo "   the plan acts on naught"
run --grove z; rc=$?
claim "plan · exits 0" "$rc" 0
snap plan
claim "plan · names the keepers, one per subject" "$(grep -c 'keepers: 2 ' "$ROOT/out")" 1
claim "plan · names the snapshots to let go, the old lane too" "$(grep -c 'snapshots to let go: 2 ' "$ROOT/out")" 1
claim "plan · names the old version" "$(grep -c 'old versions to let go: 1 ' "$ROOT/out")" 1
claim "plan · writes no tag" "$(grep -c '^v\?set' "$CALLS")" 0

echo "   the apply refuses before a plan the same day"
rm -rf "$ROOT/recs/forest-plan"
run --grove z --mode apply; rc=$?
claim "no plan · exits 2" "$rc" 2
snap refuse.no-plan
claim "no plan · names the plan" "$(grep -c 'follows a plan run today' "$ROOT/out")" 1
claim "no plan · writes no tag" "$(grep -c '^v\?set' "$CALLS")" 0

echo "   the apply tags the whole prefix"
run --grove z >/dev/null
run --grove z --mode apply; rc=$?
claim "apply · exits 0" "$rc" 0
snap apply
claim "apply · each subject's newest is a keeper, in the old lane too" "$(tag_of "$old/date=2026-10-02.tar.gz")$(tag_of "$bnd/date=2026-11-02.tar.gz")" keepkeep
claim "apply · an older snapshot is migrate, in the old lane too" "$(tag_of "$old/date=2026-10-01.tar.gz")$(tag_of "$bnd/date=2026-11-01.tar.gz")" migratemigrate
claim "apply · the old version is migrate, by its id" "$(grep -c "vset $old/date=2026-10-02.tar.gz v0 migrate" "$CALLS")" 1
claim "apply · no keeper is ever migrate" "$(for k in "$old/date=2026-10-02.tar.gz" "$bnd/date=2026-11-02.tar.gz"; do tag_of "$k"; done | grep -c migrate)" 0

echo "   a rerun changes no tag"
: >"$CALLS"
run --grove z >/dev/null
run --grove z --mode apply; rc=$?
claim "rerun · exits 0" "$rc" 0
claim "rerun · writes no tag" "$(wc -l <"$CALLS" | tr -d ' ')" 0

echo "   the proof counts a keeper left in the old lane, through the admin form too"
: >"$CALLS"
( prove_main --grove z ) >"$ROOT/out" 2>&1; rc=$?
claim "old lane · exits 2" "$rc" 2
snap proof-admin.old-lane
claim "old lane · the count names the keeper" "$(grep -c 'keepers in the old lane: 1$' "$ROOT/out")" 1
claim "old lane · the receipt carries the count" "$(jq -r '.counts.keepers_in_old_lane' "$ROOT/rcp.z")" 1

echo "   the proof reads ✓ through the admin form once the old lane has no keeper, and the forest read agrees"
# the old lane is purged: its objects and versions leave the list
grep -v "^$old/" "$LIST" >"$ROOT/list.next" && mv "$ROOT/list.next" "$LIST"
grep -v "^$old/" "$VERS" >"$ROOT/vers.next" && mv "$ROOT/vers.next" "$VERS"
: >"$CALLS"
( prove_main --grove z ) >"$ROOT/out" 2>&1; rc=$?
claim "proof · exits 0" "$rc" 0
snap proof-admin
claim "proof · the receipt lands at the bound's dot prefix" "$(grep -c '^put grove=z/bound=inside/.proof/migration.json$' "$CALLS")" 1
claim "proof · four counts at zero" "$(jq -r '.counts | [.[]] | add' "$ROOT/rcp.z")" 0
( forest_main ) >"$ROOT/out" 2>&1; rc=$?
claim "forest read · exits 0" "$rc" 0
snap forest-read
claim "forest read · the grove reads ✓" "$(grep -c '✓ z ·' "$ROOT/out")" 1

echo "   a keeper in deep archive makes the proof name the thaw"
claim "thaw · the lay line names the thaw, not a lack of cause" "$(grove_backup_migration_aside_line_get "tree o/r/t" 3 /dev/null /dev/null | grep -c 'in deep archive: a thaw is requested')" 1
claim "thaw · a refused lay still names its cause" "$(printf '✋ ConstraintError: no file\n' >"$ROOT/e"; grove_backup_migration_aside_line_get "tree o/r/t" 2 /dev/null "$ROOT/e" | grep -c 'ConstraintError: no file')" 1

echo "   a denied grant"
reset; DENY=1
run --grove z >/dev/null
run --grove z --mode apply; rc=$?
claim "denied · exits 2" "$rc" 2
snap refuse.denied-grant
claim "denied · names the grant" "$(grep -c 's3:PutObjectTagging' "$ROOT/out")" 1

echo "   a tag call that faults is a malfunction, never the decline"
reset; DENY=2
run --grove z >/dev/null
run --grove z --mode apply; rc=$?
DENY=0
claim "tag fault · exits 1" "$rc" 1
snap fault.tag-call
claim "tag fault · names the cause" "$(grep -c 'a tag call faulted: no answer from aws in 60s' "$ROOT/out")" 1

echo "   a read that gives no answer is a malfunction, never an empty plan"
reset; LIST_FAULT=1
run --grove z; rc=$?
LIST_FAULT=0
claim "list fault · exits 1" "$rc" 1
snap fault.list
claim "list fault · names the grove" "$(grep -c 'could not list z' "$ROOT/out")" 1
reset; VERS_FAULT=1
run --grove z; rc=$?
VERS_FAULT=0
claim "versions fault · exits 1" "$rc" 1
snap fault.versions
claim "versions fault · names the grove" "$(grep -c 'could not read the versions of z' "$ROOT/out")" 1

echo "   a plan stamp that cannot be written is named"
reset
mkdir -p "$ROOT/recs" && : >"$ROOT/recs/forest-plan"
run --grove z; rc=$?
rm -f "$ROOT/recs/forest-plan"
claim "stamp fault · exits 1" "$rc" 1
snap fault.stamp
claim "stamp fault · names the stamp" "$(grep -c 'could not write the plan stamp' "$ROOT/out")" 1

echo "   a keeper tagged otherwise is named, never migrate"
reset
printf '%s\tday\n' "$bnd/date=2026-11-02.tar.gz" >>"$TAGS"
run --grove z >/dev/null
run --grove z --mode apply; rc=$?
claim "conflict · exits 2" "$rc" 2
snap refuse.conflict
claim "conflict · the keeper keeps its tag" "$(tag_of "$bnd/date=2026-11-02.tar.gz")" day

echo "   a grove the bucket lacks, and no grove named"
run --grove nope; rc=$?
claim "absent grove · exits 2" "$rc" 2
snap refuse.absent-grove
run; rc=$?
claim "no --grove · exits 2" "$rc" 2
snap refuse.no-grove

[[ "$failed" -ne 0 ]] && { sed 's/^/      │ /' "$ROOT/out" >&2; echo "💥 MalfunctionError: a claim failed" >&2; exit 1; }
echo "🌲 all claims passed ✔"
