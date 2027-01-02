#!/usr/bin/env bash
######################################################################
# .what = the admin forms and the bucket read reach the bucket through the real seams:
#   - the admin tag scope admits the old lane, for a tag alone, on that grove alone
#   - the reach check for a named grove needs the bucket and no box name
#   - the bucket read takes its grove and bucket from the box's declarations
#
# .why the other plays swap the reach check and the tag seams, so none of them would see an admin
#   form that the real seam refuses or a read that queries an empty bucket
#
# guarantee:
#   - no aws: only the one aws call is swapped, for a record of its arguments
######################################################################
set -u

HERE="$(cd "$(dirname "${BASH_SOURCE[0]}")/../.." && pwd)"
# shellcheck source=/dev/null
source "$HERE/.agent/repo=.this/role=any/skills/git.forest.backup.migrate.sh"
# shellcheck source=/dev/null
source "$HERE/.agent/repo=.this/role=any/skills/git.tree.backup.cost.get.sh"

failed=0
claim() { # <name> <got> <want>
  if [[ "$2" == "$3" ]]; then echo "   • $1 ✔"; else echo "   💥 MalfunctionError: $1 · got '$2', want '$3'" >&2; failed=1; fi
}

echo "🌲 prove.grove-backup-admin-reach"

ROOT="$(mktemp -d)"
trap 'rm -rf "$ROOT"' EXIT
CALLS="$ROOT/calls.log"; : >"$CALLS"
grove_backup_aws() { echo "$*" >>"$CALLS"; return 0; }

GROVE_BACKUP_BUCKET=bkt; GROVE_BACKUP_GROVE=z
old="grove=z/user=u/clone=a/date=2026-10-01.tar.gz"
bnd="grove=z/bound=inside/user=u/clone=a/date=2026-10-01.tar.gz"
other="grove=y/user=u/clone=a/date=2026-10-01.tar.gz"

echo "   the tag scope"
unset GROVE_BACKUP_TAG_SCOPE
grove_backup_tag_set "$old" migrate; rc=$?
claim "a box's own scope · an old-lane tag is refused" "$rc" 7
grove_backup_tag_set "$bnd" migrate; rc=$?
claim "a box's own scope · a bound tag lands" "$rc" 0
GROVE_BACKUP_TAG_SCOPE=grove-prefix
: >"$CALLS"
grove_backup_tag_set "$old" migrate; rc=$?
claim "the admin scope · an old-lane tag lands" "$rc" 0
grove_backup_s3_version_tag_set "$old" v0 migrate; rc=$?
claim "the admin scope · an old-lane version tag lands" "$rc" 0
claim "the admin scope · each landed as one aws call" "$(wc -l <"$CALLS" | tr -d ' ')" 2
grove_backup_tag_set "$other" migrate; rc=$?
claim "the admin scope · another grove's tag is refused" "$rc" 7
grove_backup_s3_put /dev/null "$old" abc; rc=$?
claim "the admin scope · a put to the old lane is still refused" "$rc" 7
claim "the admin scope · the migrate work set takes an old-lane key" "$(grove_backup_migrate_key_in_scope "$old" && echo in || echo out)" in
unset GROVE_BACKUP_TAG_SCOPE
claim "a box's own scope · the migrate work set leaves an old-lane key" "$(grove_backup_migrate_key_in_scope "$old" && echo in || echo out)" out

echo "   the reach check for a named grove"
mkdir -p "$ROOT/decl"
grove_backup_name_file() { printf '%s/decl/name' "$ROOT"; }
grove_backup_bucket_file() { printf '%s/decl/backup.bucket' "$ROOT"; }
grove_backup_s3_whoami() { return 0; }
printf 'my-bucket-1\n' >"$ROOT/decl/backup.bucket"
GROVE_BACKUP_BUCKET=""
grove_backup_reach_check no; rc=$?
claim "no name needed · reaches with the bucket alone" "$rc" 0
claim "no name needed · the bucket is read" "$GROVE_BACKUP_BUCKET" my-bucket-1
grove_backup_reach_check yes; rc=$?
claim "a box's own read · a name undeclared is refused" "$rc" 2
claim "a box's own read · names the cause" "$GROVE_BACKUP_CAUSE" "grove name undeclared"

echo "   the bucket read takes its grove and bucket from the box"
printf 'grove-9\n' >"$ROOT/decl/name"
GROVE_BACKUP_BUCKET=""; GROVE_BACKUP_GROVE=""
grove_backup_box_runs_backup() { return 0; }
cost_versions_get() { echo "$GROVE_BACKUP_BUCKET $GROVE_BACKUP_GROVE" >"$ROOT/queried"; echo '{}' >"$1"; }
( cost_main --bucket ) >"$ROOT/out" 2>&1; rc=$?
claim "bucket read · exits 0" "$rc" 0
claim "bucket read · asks the declared bucket and grove" "$(cat "$ROOT/queried" 2>/dev/null)" "my-bucket-1 grove-9"

[[ "$failed" -ne 0 ]] && { sed 's/^/      │ /' "$ROOT/out" >&2; echo "💥 MalfunctionError: a claim failed" >&2; exit 1; }
echo "🌲 all claims passed ✔"
