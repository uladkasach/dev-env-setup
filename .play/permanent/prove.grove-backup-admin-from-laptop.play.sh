#!/usr/bin/env bash
######################################################################
# .what = the admin forms run from a laptop: the plan stamp and the bucket name come from the dirs a
#   laptop has (a home-dir default), never from the camp grove's /var/lib/grove-backup or /etc/grove
#
# .why the admin tier acts on a grove with no box, from a seat that is no camp grove: it can write
#   neither of those paths and declares the bucket nowhere on the box. the plays that stub
#   `grove_backup_state_dir` and `grove_backup_reach_check` would pass over a path the human on the
#   laptop cannot run. this play swaps neither: the real path lookup runs, against a temp HOME
#
# .the case
#   a temp HOME with an empty dir and no override: the forest read refuses, and names the file to write
#   the bucket's name written there: the plan stamps its day under the temp HOME, the apply follows it,
#   the proof puts its receipt, and the forest read says ✓ for the grove
#
# guarantee:
#   - no aws: the credential probe, the list, the versions, the tags, and the receipt are local files
#   - the box's own paths are never written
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

echo "🌲 prove.grove-backup-admin-from-laptop"

ROOT="$(mktemp -d)"
trap 'rm -rf "$ROOT"' EXIT
# the laptop: a home dir, and no override of any path
mkdir -p "$ROOT/home"
export HOME="$ROOT/home"
unset XDG_DATA_HOME GROVE_BACKUP_ADMIN_DIR GROVE_BACKUP_AGENT_DIR GROVE_BACKUP_BUCKET_FILE
LAPTOP="$ROOT/home/.local/share/grove-backup"

# the one aws seam: the credential probe, and the bucket the s3 seams were asked for
SEEN_BUCKET="$ROOT/seen.bucket"
grove_backup_s3_whoami() { return 0; }

LIST="$ROOT/list.tsv"; VERS="$ROOT/versions.tsv"; TAGS="$ROOT/tags.tsv"; VTAGS="$ROOT/vtags.tsv"; CALLS="$ROOT/calls.log"
grove_backup_s3_list_grove() { echo "$GROVE_BACKUP_BUCKET" >"$SEEN_BUCKET"; awk -F'\t' -v p="grove=$1/" 'index($1, p) == 1' "$LIST" >"$2"; }
grove_backup_s3_versions_get() { awk -F'\t' -v p="$1" 'index($1, p) == 1' "$VERS" >"$2"; }
grove_backup_tag_get() { awk -F'\t' -v k="$1" '$1 == k { print $2 }' "$TAGS" | tail -n 1 >"$2"; }
grove_backup_tag_set() { echo "set $1 $2" >>"$CALLS"; printf '%s\t%s\n' "$1" "$2" >>"$TAGS"; }
grove_backup_s3_version_tag_get() { awk -F'\t' -v k="$1" -v v="$2" '$1 == k && $2 == v { print $3 }' "$VTAGS" | tail -n 1 >"$3"; }
grove_backup_s3_version_tag_set() { echo "vset $1 $2 $3" >>"$CALLS"; printf '%s\t%s\t%s\n' "$1" "$2" "$3" >>"$VTAGS"; }
grove_backup_s3_head() { printf 'abc123\tSTANDARD\tNone\n' >"$2"; }
grove_backup_s3_put() { echo "put $2" >>"$CALLS"; cp "$1" "$ROOT/rcp.z"; printf '%s\t2026-12-18T08:00:00Z\tSTANDARD\n' "$2" >>"$LIST"; }
grove_backup_s3_get() { local s="${1#grove=}"; s="${s%%/*}"; [[ -f "$ROOT/rcp.$s" ]] || return 6; cp "$ROOT/rcp.$s" "$2"; }
grove_backup_s3_prefixes() { echo "grove=z/" >"$1"; }
# the restore's act only: the proof's own laid-aside composition runs
grove_backup_migration_restore_run() { return 0; }

old="grove=z/user=u/clone=a"
bnd="grove=z/bound=inside/user=u/clone=b"
printf '%s\t%s\tSTANDARD\n' \
  "$old/date=2026-10-01.tar.gz" 2026-10-01T08:00:00Z "$old/date=2026-10-02.tar.gz" 2026-10-02T08:00:00Z \
  "$bnd/date=2026-11-01.tar.gz" 2026-11-01T08:00:00Z "$bnd/date=2026-11-02.tar.gz" 2026-11-02T08:00:00Z >"$LIST"
{
  printf '%s\tv1\tversion\ttrue\t2026-10-02T08:00:00Z\t10\tSTANDARD\n' "$old/date=2026-10-02.tar.gz"
  printf '%s\tv2\tversion\ttrue\t2026-11-02T08:00:00Z\t10\tSTANDARD\n' "$bnd/date=2026-11-02.tar.gz"
} >"$VERS"
: >"$TAGS"; : >"$VTAGS"; : >"$CALLS"

# the text a human reads, the temp root and the clock masked
source "$HERE/.play/permanent/play.snap.operations.sh"
snapdir="$HERE/.play/permanent/prove.grove-backup-admin-from-laptop.snap"
snap() { play_snap_verify dir="$snapdir" name="$1" actual="$(sed -e "s|$ROOT|<root>|g" -E -e 's/[0-9]{4}-[0-9]{2}-[0-9]{2}T[0-9:]+Z/<stamp>/g' "$ROOT/out")" || failed=1; }
run() { ( forest_migrate_main "$@" ) >"$ROOT/out" 2>&1; }

echo "   a laptop with no declaration: the forest read names the file to write"
if [[ -r /etc/grove/backup.bucket ]]; then
  echo "   🌙 this box declares a bucket at /etc/grove/backup.bucket: the undeclared arm is not asked here"
else
  ( forest_main ) >"$ROOT/out" 2>&1; rc=$?
  claim "undeclared · exits 2" "$rc" 2
  snap refuse.undeclared
  claim "undeclared · names the laptop's own file, never the box's path" "$(grep -c "at $ROOT/home/.local/share/grove-backup/backup.bucket" "$ROOT/out")" 1
  claim "undeclared · names no box path" "$(grep -c '/etc/grove' "$ROOT/out")" 0
fi

echo "   the bucket's name written in the laptop's dir"
mkdir -p "$LAPTOP"
printf 'laptop-bucket-1\n' >"$LAPTOP/backup.bucket"

echo "   the plan stamps its day under the laptop's dir"
run --grove z; rc=$?
claim "plan · exits 0" "$rc" 0
snap plan
claim "plan · reads the laptop's bucket" "$(cat "$SEEN_BUCKET")" laptop-bucket-1
claim "plan · the stamp is written under the laptop's dir" "$(cat "$LAPTOP/forest-plan/z.day" 2>/dev/null)" "$(date -u +%Y-%m-%d)"
claim "plan · writes no tag" "$(grep -c '^v\?set' "$CALLS")" 0

echo "   the apply follows the plan, from the laptop"
run --grove z --mode apply; rc=$?
claim "apply · exits 0" "$rc" 0
claim "apply · each keeper is keep, the old lane too" "$(awk -F'\t' '$2 == "keep"' "$TAGS" | wc -l | tr -d ' ')" 2

echo "   the proof counts the keeper the old lane still has, from the laptop"
( prove_main --grove z ) >"$ROOT/out" 2>&1; rc=$?
claim "old lane · exits 2" "$rc" 2
claim "old lane · the count names the keeper" "$(grep -c 'keepers in the old lane: 1$' "$ROOT/out")" 1

echo "   the proof and the forest read, from the laptop, once the old lane is purged"
grep -v "^$old/" "$LIST" >"$ROOT/list.next" && mv "$ROOT/list.next" "$LIST"
grep -v "^$old/" "$VERS" >"$ROOT/vers.next" && mv "$ROOT/vers.next" "$VERS"
: >"$CALLS"
( prove_main --grove z ) >"$ROOT/out" 2>&1; rc=$?
claim "proof · exits 0" "$rc" 0
claim "proof · reads the laptop's bucket" "$(cat "$SEEN_BUCKET")" laptop-bucket-1
claim "proof · the receipt lands at the bound's dot prefix" "$(grep -c '^put grove=z/bound=inside/.proof/migration.json$' "$CALLS")" 1
( forest_main ) >"$ROOT/out" 2>&1; rc=$?
claim "forest read · exits 0" "$rc" 0
claim "forest read · the grove reads ✓" "$(grep -c '✓ z ·' "$ROOT/out")" 1

echo "   a bucket file named by the caller wins"
printf 'named-bucket-9\n' >"$ROOT/named.bucket"
( GROVE_BACKUP_BUCKET_FILE="$ROOT/named.bucket"; forest_main >/dev/null 2>&1; cat "$SEEN_BUCKET" ) >"$ROOT/out" 2>&1
claim "named file · its bucket is the one read" "$(cat "$ROOT/out")" named-bucket-9

[[ "$failed" -ne 0 ]] && { sed 's/^/      │ /' "$ROOT/out" >&2; echo "💥 MalfunctionError: a claim failed" >&2; exit 1; }
echo "🌲 all claims passed ✔"
