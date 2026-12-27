#!/usr/bin/env bash
######################################################################
# .what = `git.grove.backup.migrate` tags each subject's newest `keep`, every other legacy snapshot
#   `migrate`, and each old version `migrate`: never a keeper, never over a tag, and once
#
# .why `migrate` is the one tag that lets a snapshot go. a keeper tagged `migrate` loses the work the
#   restore lays, so the keeper is the restore's own newest (a chain: its newest based chain, whole),
#   a tag a pass wrote is never overwritten, and a keeper outside the bound refuses the apply
#
# guarantee:
#   - no aws: the list, the versions, and each tag seam are local files
######################################################################
set -u

HERE="$(cd "$(dirname "${BASH_SOURCE[0]}")/../.." && pwd)"
# shellcheck source=/dev/null
source "$HERE/.agent/repo=.this/role=any/skills/git.grove.backup.migrate.sh"

failed=0
claim() { # <name> <got> <want>
  if [[ "$2" == "$3" ]]; then echo "   • $1 ✔"; else echo "   💥 MalfunctionError: $1 · got '$2', want '$3'" >&2; failed=1; fi
}

echo "🌲 prove.grove-backup-migrate"

ROOT="$(mktemp -d)"
trap 'rm -rf "$ROOT"' EXIT
mkdir -p "$ROOT/recs"

grove_backup_reach_check() { GROVE_BACKUP_GROVE=g; GROVE_BACKUP_BUCKET=bkt; return 0; }
grove_backup_state_dir() { printf '%s/recs' "$ROOT"; }

LIST="$ROOT/list.tsv"; VERS="$ROOT/versions.tsv"; TAGS="$ROOT/tags.tsv"; VTAGS="$ROOT/vtags.tsv"; CALLS="$ROOT/calls.log"
DENY=0
LIST_FAULT=0 VERS_FAULT=0
grove_backup_s3_list() {
  [[ "$LIST_FAULT" -eq 1 ]] && { GROVE_BACKUP_AWS_ERR="the endpoint timed out"; return 5; }
  awk -F'\t' -v p="$1" 'index($1, p) == 1' "$LIST" >"$2"
}
grove_backup_s3_versions_get() {
  [[ "$VERS_FAULT" -eq 1 ]] && { GROVE_BACKUP_AWS_ERR="the endpoint timed out"; return 5; }
  cp "$VERS" "$2"
}
GONE_KEY=""
grove_backup_tag_get() { [[ -n "$GONE_KEY" && "$1" == "$GONE_KEY" ]] && return 6; awk -F'\t' -v k="$1" '$1 == k { print $2 }' "$TAGS" | tail -n 1 >"$2"; }
FAULT=0
grove_backup_tag_set() {
  [[ "$DENY" -eq 1 ]] && return 3
  [[ "$FAULT" -eq 1 ]] && { GROVE_BACKUP_AWS_ERR="no answer from aws in 60s"; return 5; }
  echo "set $1 $2" >>"$CALLS"; printf '%s\t%s\n' "$1" "$2" >>"$TAGS"
}
grove_backup_s3_version_tag_get() { awk -F'\t' -v k="$1" -v v="$2" '$1 == k && $2 == v { print $3 }' "$VTAGS" | tail -n 1 >"$3"; }
grove_backup_s3_version_tag_set() { echo "vset $1 $2 $3" >>"$CALLS"; printf '%s\t%s\t%s\n' "$1" "$2" "$3" >>"$VTAGS"; }

b="grove=g/bound=inside"
a="$b/user=u/clone=a"        # a pass has put its newest since the marker
o="$b/user=u/clone=o"        # only legacy snapshots
c="$b/user=u/home=.claude/chain"
reset() {
  printf '%s\t%s\tSTANDARD\n' \
    "$a/date=2026-11-01.tar.gz" 2026-11-01T08:00:00Z "$a/date=2026-11-02.tar.gz" 2026-11-02T08:00:00Z "$a/date=2026-12-05.tar.gz" 2026-12-05T08:00:00Z \
    "$o/date=2026-11-01.tar.gz" 2026-11-01T08:00:00Z "$o/date=2026-11-02.tar.gz" 2026-11-02T08:00:00Z \
    "$c=2026-11-01T0800Z/seg=0000.tar.gz" 2026-11-01T08:00:00Z "$c=2026-11-01T0800Z/seg=0001.tar.gz" 2026-11-01T09:00:00Z \
    "$c=2026-11-02T0800Z/seg=0000.tar.gz" 2026-11-02T08:00:00Z >"$LIST"
  # one old version under a current key; one version behind a delete marker (the recover's)
  {
    printf '%s\tv1\tversion\ttrue\t2026-11-01T08:00:00Z\t10\tSTANDARD\n' "$a/date=2026-11-01.tar.gz"
    printf '%s\tv0\tversion\tfalse\t2026-10-30T08:00:00Z\t10\tSTANDARD\n' "$a/date=2026-11-01.tar.gz"
    printf '%s\tw1\tversion\tfalse\t2026-10-01T08:00:00Z\t10\tSTANDARD\n' "$o/date=2026-10-01.tar.gz"
    printf '%s\tm1\tmarker\ttrue\t2026-12-01T08:00:00Z\t0\tSTANDARD\n' "$o/date=2026-10-01.tar.gz"
  } >"$VERS"
  printf '%s\tkeep\n' "$a/date=2026-12-05.tar.gz" >"$TAGS"
  : >"$VTAGS"; : >"$CALLS"; DENY=0
  rm -rf "$ROOT/recs/tags"
  echo 2026-12-01 >"$ROOT/recs/since.txt"
}
tag_of() { awk -F'\t' -v k="$1" '$1 == k { print $2 }' "$TAGS" | tail -n 1; }
run() { ( migrate_main "$@" ) >"$ROOT/out" 2>&1; }
# snapshot the transcript of the last run, with the scratch root masked
source "$HERE/.play/permanent/play.snap.operations.sh"
snapdir="$HERE/.play/permanent/prove.grove-backup-migrate.snap"
snap() { play_snap_verify dir="$snapdir" name="$1" actual="$(sed -e "s|$ROOT|<root>|g" "$ROOT/out")" || failed=1; }

reset
echo "   plan acts on naught"
run; rc=$?
claim "plan · exits 0" "$rc" 0
snap plan
claim "plan · names the keepers: each subject's newest, a chain's newest based chain" "$(grep -c 'keepers: 3 ' "$ROOT/out")" 1
claim "plan · names the legacy it lets go" "$(grep -c 'legacy snapshots to let go: 5 ' "$ROOT/out")" 1
claim "plan · names the old version, and never the one behind a marker" "$(grep -c 'old versions to let go: 1 ' "$ROOT/out")" 1
claim "plan · writes no tag" "$(grep -c '^v\?set' "$CALLS")" 0

echo "   apply"
run --mode apply; rc=$?
claim "apply · exits 0" "$rc" 0
snap apply
claim "apply · the newest of a subject a pass labeled keeps its tag, never rewritten" "$(grep -c "set $a/date=2026-12-05" "$CALLS")" 0
claim "apply · a legacy newest is a keeper" "$(tag_of "$o/date=2026-11-02.tar.gz")" keep
claim "apply · an older legacy snapshot is migrate" "$(tag_of "$o/date=2026-11-01.tar.gz")" migrate
claim "apply · both older legacy of the pass-labeled subject are migrate" "$(tag_of "$a/date=2026-11-01.tar.gz")$(tag_of "$a/date=2026-11-02.tar.gz")" migratemigrate
claim "apply · the newest chain is a keeper, base and all" "$(tag_of "$c=2026-11-02T0800Z/seg=0000.tar.gz")" keep
claim "apply · the older chain is migrate, whole" "$(tag_of "$c=2026-11-01T0800Z/seg=0000.tar.gz")$(tag_of "$c=2026-11-01T0800Z/seg=0001.tar.gz")" migratemigrate
claim "apply · the old version is migrate, by its id" "$(grep -c "vset $a/date=2026-11-01.tar.gz v0 migrate" "$CALLS")" 1
claim "apply · a version behind a marker is left to the recover" "$(grep -c 'w1' "$CALLS")" 0
claim "apply · no keeper is ever migrate" "$(for k in "$a/date=2026-12-05.tar.gz" "$o/date=2026-11-02.tar.gz" "$c=2026-11-02T0800Z/seg=0000.tar.gz"; do tag_of "$k"; done | grep -c migrate)" 0

echo "   a rerun changes no tag"
: >"$CALLS"
run --mode apply; rc=$?
claim "rerun · exits 0" "$rc" 0
snap rerun
claim "rerun · writes no tag" "$(wc -l <"$CALLS" | tr -d ' ')" 0

echo "   a tag a pass wrote is never overwritten"
reset
printf '%s\tday\n' "$a/date=2026-11-01.tar.gz" >>"$TAGS"
run --mode apply >/dev/null
claim "a tagged legacy snapshot keeps its tag" "$(tag_of "$a/date=2026-11-01.tar.gz")" day

echo "   a keeper tagged otherwise is named, never migrate"
reset
printf '%s\tday\n' "$o/date=2026-11-02.tar.gz" >>"$TAGS"
run --mode apply; rc=$?
claim "conflict · exits 2" "$rc" 2
snap refuse.conflict
claim "conflict · names the keeper" "$(grep -c "o/date=2026-11-02.tar.gz · tagged day" "$ROOT/out")" 1
claim "conflict · the keeper keeps its tag" "$(tag_of "$o/date=2026-11-02.tar.gz")" day

echo "   an object the lifecycle expired after the list is skipped, never a fault"
reset
GONE_KEY="$o/date=2026-11-01.tar.gz"
run --mode apply; rc=$?
GONE_KEY=""
claim "expired mid-run · exits 0" "$rc" 0
claim "expired mid-run · no fault is named" "$(grep -c 'faulted' "$ROOT/out")" 0
claim "expired mid-run · the rest is tagged" "$(tag_of "$o/date=2026-11-02.tar.gz")" keep
claim "expired mid-run · the gone key is tagged naught" "$(tag_of "$o/date=2026-11-01.tar.gz")" ""

echo "   refusals act on naught"
reset
rm -f "$ROOT/recs/since.txt"
run --mode apply; rc=$?
claim "no tag landed yet · exits 2" "$rc" 2
snap refuse.no-tag-landed
claim "no tag landed yet · the grant comes first, in the header and in the refusal" "$(grep -c 'the tag grant comes first' "$ROOT/out")" 2
claim "no tag landed yet · no tag written" "$(grep -c '^v\?set' "$CALLS")" 0
reset
printf '%s\t%s\tSTANDARD\n' "grove=g/user=u/clone=z/date=2026-11-02.tar.gz" 2026-11-02T08:00:00Z >>"$LIST"
run --mode apply; rc=$?
claim "a keeper in the old lane · exits 2" "$rc" 2
snap refuse.old-lane
claim "a keeper in the old lane · names the pass that moves it, in the header and in the refusal" "$(grep -cE 'moves (it|them) in' "$ROOT/out")" 2
claim "a keeper in the old lane · no tag written" "$(grep -c '^v\?set' "$CALLS")" 0
reset
printf '%s\t%s\tDEEP_ARCHIVE\n' "grove=g/user=u/clone=z/date=2026-11-02.tar.gz" 2026-11-02T08:00:00Z >>"$LIST"
run --mode apply; rc=$?
claim "an archived keeper in the old lane · exits 2" "$rc" 2
snap refuse.old-lane-archived
claim "an archived keeper in the old lane · names the thaw command" "$(grep -c "rhx git.grove.backup.thaw --grove g --key 'grove=g/user=u/clone=z/date=2026-11-02.tar.gz'" "$ROOT/out")" 1
claim "an archived keeper in the old lane · the header counts it" "$(grep -c 'of them in DEEP_ARCHIVE: 1' "$ROOT/out")" 1
claim "an archived keeper in the old lane · no tag written" "$(grep -c '^v\?set' "$CALLS")" 0
reset; DENY=1
run --mode apply; rc=$?
claim "a denied grant · exits 2" "$rc" 2
snap refuse.denied-grant
claim "a denied grant · names the grant" "$(grep -c 's3:PutObjectTagging' "$ROOT/out")" 1
reset; FAULT=1
run --mode apply; rc=$?
FAULT=0
claim "a tag call that faults · exits 1" "$rc" 1
snap refuse.tag-fault
claim "a tag call that faults · names the cause" "$(grep -c 'a tag call faulted: no answer from aws in 60s' "$ROOT/out")" 1
reset
run --mode drop; rc=$?
claim "a bad mode · exits 2" "$rc" 2
snap refuse.bad-mode

echo "   the plan reads a keeper still in the old lane, and acts on naught"
reset
printf '%s\t%s\tSTANDARD\n' "grove=g/user=u/clone=z/date=2026-11-02.tar.gz" 2026-11-02T08:00:00Z >>"$LIST"
run; rc=$?
claim "a plan with a keeper in the old lane · exits 0" "$rc" 0
snap plan.old-lane
claim "a plan with a keeper in the old lane · names the pass that moves it" "$(grep -c 'a pass moves it into the bound' "$ROOT/out")" 1
claim "a plan with a keeper in the old lane · offers no apply" "$(grep -c 'write them' "$ROOT/out")" 0
claim "a plan with a keeper in the old lane · writes no tag" "$(grep -c '^v\?set' "$CALLS")" 0

echo "   a read that gives no answer is a malfunction, never an empty plan"
reset; LIST_FAULT=1
run --mode apply; rc=$?
LIST_FAULT=0
claim "a list that faults · exits 1" "$rc" 1
snap fault.list
claim "a list that faults · names the cause" "$(grep -c 'could not list this grove' "$ROOT/out")" 1
reset; VERS_FAULT=1
run --mode apply; rc=$?
VERS_FAULT=0
claim "a versions read that faults · exits 1" "$rc" 1
snap fault.versions
claim "a versions read that faults · names the cause" "$(grep -c "could not read the versions of this grove's bound" "$ROOT/out")" 1

echo "   a pass that keeps its lock past the wait is named, and no tag is written"
reset
mkdir -p "$ROOT/recs"
exec 8>"$ROOT/recs/run.lock"; flock -n 8
MIGRATE_LOCK_WAIT=1 run --mode apply; rc=$?
exec 8>&-
claim "a lock a pass keeps · exits 2" "$rc" 2
snap refuse.lock
claim "a lock a pass keeps · no tag written" "$(grep -c '^v\?set' "$CALLS")" 0

[[ "$failed" -ne 0 ]] && { sed 's/^/      │ /' "$ROOT/out" >&2; echo "💥 MalfunctionError: a claim failed" >&2; exit 1; }
echo "🌲 all claims passed ✔"
