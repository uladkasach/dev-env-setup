#!/usr/bin/env bash
######################################################################
# .what = `git.grove.backup.migration.verify` reads four counts and puts a receipt: each count at zero only
#   once the migrate ran, and a keeper out of the bound or with a bad head reads ✗
#
# .why infra's one-time rules turn on only after every grove is proven; a proof that reads ✓ on a
#   grove that has legacy or old versions without `migrate` would leave a keeper's neighbors unlabeled,
#   and one that reads ✗ on a migrated grove would keep the rules off for naught
#
# guarantee:
#   - no aws: the list, the versions, the heads, and each tag seam are local files
######################################################################
set -u

HERE="$(cd "$(dirname "${BASH_SOURCE[0]}")/../.." && pwd)"
# shellcheck source=/dev/null
source "$HERE/.agent/repo=.this/role=any/skills/git.grove.backup.migration.verify.sh"

failed=0
claim() { # <name> <got> <want>
  if [[ "$2" == "$3" ]]; then echo "   • $1 ✔"; else echo "   💥 MalfunctionError: $1 · got '$2', want '$3'" >&2; failed=1; fi
}

echo "🌲 prove.grove-backup-migration-ready"

ROOT="$(mktemp -d)"
trap 'rm -rf "$ROOT"' EXIT
mkdir -p "$ROOT/recs"

grove_backup_reach_check() { GROVE_BACKUP_GROVE=g; GROVE_BACKUP_BUCKET=bkt; return 0; }
grove_backup_state_dir() { printf '%s/recs' "$ROOT"; }

LIST="$ROOT/list.tsv"; VERS="$ROOT/versions.tsv"; TAGS="$ROOT/tags.tsv"; VTAGS="$ROOT/vtags.tsv"; CALLS="$ROOT/calls.log"
BADHEAD=""; ASIDE="ok"
# a seam that gives no answer: each names the call it fails, and answers rc 5 with its cause
FAULT=""
fault_is() { [[ "$FAULT" == "$1" ]] && { GROVE_BACKUP_AWS_ERR="the endpoint timed out"; return 0; }; return 1; }
grove_backup_s3_list() { fault_is list && return 5; awk -F'\t' -v p="$1" 'index($1, p) == 1' "$LIST" >"$2"; }
grove_backup_s3_versions_get() { fault_is versions && return 5; cp "$VERS" "$2"; }
grove_backup_tag_get() { fault_is tag && return 5; awk -F'\t' -v k="$1" '$1 == k { print $2 }' "$TAGS" | tail -n 1 >"$2"; }
grove_backup_tag_set() { echo "set $1 $2" >>"$CALLS"; printf '%s\t%s\n' "$1" "$2" >>"$TAGS"; }
grove_backup_s3_version_tag_get() { fault_is version-tag && return 5; awk -F'\t' -v k="$1" -v v="$2" '$1 == k && $2 == v { print $3 }' "$VTAGS" | tail -n 1 >"$3"; }
grove_backup_s3_version_tag_set() { echo "vset $1 $2 $3" >>"$CALLS"; printf '%s\t%s\t%s\n' "$1" "$2" "$3" >>"$VTAGS"; }
grove_backup_s3_head() { fault_is head && return 5; [[ "$1" == "$BADHEAD" ]] && printf 'None\tSTANDARD\tNone\n' >"$2" || printf 'abc123\tSTANDARD\tNone\n' >"$2"; }
grove_backup_s3_put() { fault_is put && return 5; echo "put $2" >>"$CALLS"; cp "$1" "$ROOT/receipt.json"; }
# the real laid-aside check is kept, to run its own line composition; ASIDE=real reaches it, and only the
#   restore's act below is swapped, for an rc and the words the restore would print
eval "play_real_$(declare -f grove_backup_migration_aside_check)"
RESTORE_TREE_RC=0; RESTORE_CHAIN_RC=0; RESTORE_TREE_WORDS=""; RESTORE_CHAIN_WORDS=""
grove_backup_migration_restore_run() {
  if [[ "$*" == *--home* ]]; then [[ -n "$RESTORE_CHAIN_WORDS" ]] && echo "$RESTORE_CHAIN_WORDS" >&2; return "$RESTORE_CHAIN_RC"; fi
  [[ -n "$RESTORE_TREE_WORDS" ]] && echo "$RESTORE_TREE_WORDS" >&2
  return "$RESTORE_TREE_RC"
}
grove_backup_migration_aside_check() {
  case "$ASIDE" in
    ok) printf 'ok\ttree o/r/t\nok\tchain .claude\n' ;;
    fail) printf 'fail\ttree o/r/t\nok\tchain .claude\n' ;;
    none) printf 'none\ttree\nnone\tchain\n' ;;
    real) play_real_grove_backup_migration_aside_check "$@" ;;
  esac
}
run() { ( prove_main "$@" ) >"$ROOT/out" 2>&1; }
# snapshot the transcript of the last run, with the scratch root and the clock masked
source "$HERE/.play/permanent/play.snap.operations.sh"
snapdir="$HERE/.play/permanent/prove.grove-backup-migration-ready.snap"
snap() { play_snap_verify dir="$snapdir" name="$1" actual="$(sed -e "s|$ROOT|<root>|g" -E -e 's/[0-9]{4}-[0-9]{2}-[0-9]{2}T[0-9:]+Z/<stamp>/g' "$ROOT/out")" || failed=1; }
count() { jq -r ".counts.$1" "$ROOT/receipt.json"; }
migrate_apply() { ( migrate_main --mode apply ) >/dev/null 2>&1; }

b="grove=g/bound=inside"
a="$b/user=u/clone=a"
o="$b/user=u/clone=o"
c="$b/user=u/home=.claude/chain"
reset() {
  printf '%s\t%s\tSTANDARD\n' \
    "$a/date=2026-11-01.tar.gz" 2026-11-01T08:00:00Z "$a/date=2026-11-02.tar.gz" 2026-11-02T08:00:00Z "$a/date=2026-12-05.tar.gz" 2026-12-05T08:00:00Z \
    "$o/date=2026-11-01.tar.gz" 2026-11-01T08:00:00Z "$o/date=2026-11-02.tar.gz" 2026-11-02T08:00:00Z \
    "$c=2026-11-01T0800Z/seg=0000.tar.gz" 2026-11-01T08:00:00Z "$c=2026-11-01T0800Z/seg=0001.tar.gz" 2026-11-01T09:00:00Z \
    "$c=2026-11-02T0800Z/seg=0000.tar.gz" 2026-11-02T08:00:00Z >"$LIST"
  {
    printf '%s\tv9\tversion\ttrue\t2026-12-05T08:00:00Z\t10\tSTANDARD\n' "$a/date=2026-12-05.tar.gz"
    printf '%s\tv8\tversion\ttrue\t2026-11-02T08:00:00Z\t10\tSTANDARD\n' "$o/date=2026-11-02.tar.gz"
    printf '%s\tv7\tversion\ttrue\t2026-11-02T08:00:00Z\t10\tSTANDARD\n' "$c=2026-11-02T0800Z/seg=0000.tar.gz"
    printf '%s\tv1\tversion\ttrue\t2026-11-01T08:00:00Z\t10\tSTANDARD\n' "$a/date=2026-11-01.tar.gz"
    printf '%s\tv0\tversion\tfalse\t2026-10-30T08:00:00Z\t10\tSTANDARD\n' "$a/date=2026-11-01.tar.gz"
  } >"$VERS"
  printf '%s\tkeep\n' "$a/date=2026-12-05.tar.gz" >"$TAGS"
  : >"$VTAGS"; : >"$CALLS"; BADHEAD=""; ASIDE=ok; FAULT=""; GROVE_BACKUP_AWS_ERR=""
  rm -rf "$ROOT/recs/tags" "$ROOT/receipt.json"
  echo 2026-12-01 >"$ROOT/recs/since.txt"
}

reset
echo "   a grove not migrated reads ✗, and the receipt says so"
run; rc=$?
claim "unmigrated · exits 2" "$rc" 2
snap unmigrated
claim "unmigrated · legacy non-keepers without migrate" "$(count legacy_without_migrate)" 5
claim "unmigrated · old versions without migrate" "$(count old_versions_without_migrate)" 1
claim "unmigrated · the receipt is still put, at the dot prefix" "$(grep -c '^put grove=g/bound=inside/.proof/migration.json$' "$CALLS")" 1
claim "unmigrated · the proof writes no tag" "$(grep -c '^v\?set' "$CALLS")" 0
claim "unmigrated · the receipt counts the bound's objects" "$(jq -r .bound_objects "$ROOT/receipt.json")" 8

echo "   a migrated grove reads ✓"
reset
migrate_apply
: >"$CALLS"
run; rc=$?
claim "migrated · exits 0" "$rc" 0
snap migrated
claim "migrated · four counts at zero" "$(jq -r '.counts | [.[]] | add' "$ROOT/receipt.json")" 0
claim "migrated · the stamp is a utc time" "$(jq -r .stamp "$ROOT/receipt.json" | grep -cE '^[0-9]{4}-[0-9]{2}-[0-9]{2}T[0-9:]+Z$')" 1
claim "migrated · both lays checked" "$(grep -c 'laid aside whole' "$ROOT/out")" 2
claim "migrated · the verdict line" "$(grep -c '✓ every count at zero' "$ROOT/out")" 1

echo "   a class a pass wrote over legacy is no migrate"
reset
migrate_apply
printf '%s\tday\n' "$o/date=2026-11-01.tar.gz" >>"$TAGS"
run; rc=$?
claim "a day over legacy · exits 2" "$rc" 2
snap refuse.day-over-legacy
claim "a day over legacy · counted" "$(count legacy_without_migrate)" 1

echo "   a keeper with a bad head"
reset
migrate_apply
BADHEAD="$o/date=2026-11-02.tar.gz"
run; rc=$?
claim "bad head · exits 2" "$rc" 2
snap refuse.bad-head
claim "bad head · counted" "$(count keepers_bad_head)" 1
claim "bad head · names the key" "$(grep -c "bad head · $o/date=2026-11-02.tar.gz" "$ROOT/out")" 1

echo "   a keeper in the old lane"
reset
printf '%s\t%s\tSTANDARD\n' "grove=g/user=u/clone=z/date=2026-11-02.tar.gz" 2026-11-02T08:00:00Z >>"$LIST"
run; rc=$?
claim "old lane · exits 2" "$rc" 2
snap refuse.old-lane
claim "old lane · counted" "$(count keepers_in_old_lane)" 1

echo "   a lay the restore refused"
reset
migrate_apply
ASIDE=fail
run; rc=$?
claim "refused lay · exits 2" "$rc" 2
snap refuse.refused-lay
claim "refused lay · named" "$(grep -c 'the restore refused' "$ROOT/out")" 1
claim "refused lay · counted, so the forest never reads ✓" "$(count lay_refused)" 1

# the lines a lay earns when the real check composes them: the restore's thaw, its first named fault, and no cause
real_aside() {
  reset
  printf '%s\t%s\tSTANDARD\n' "$b/user=u/org=o/repo=r/tree=t/date=2026-11-02.tar.gz" 2026-11-02T08:00:00Z >>"$LIST"
  printf '%s\tv6\tversion\ttrue\t2026-11-02T08:00:00Z\t10\tSTANDARD\n' "$b/user=u/org=o/repo=r/tree=t/date=2026-11-02.tar.gz" >>"$VERS"
  migrate_apply
  ASIDE=real; RESTORE_TREE_RC=0; RESTORE_CHAIN_RC=0; RESTORE_TREE_WORDS=""; RESTORE_CHAIN_WORDS=""
}
echo "   a lay that waits on a thaw, through the real line"
real_aside; RESTORE_TREE_RC=3
run; rc=$?
claim "thaw lay · exits 2" "$rc" 2
snap refuse.lay-thaw
claim "thaw lay · names the thaw once" "$(grep -c 'tree o/r/t · the keeper is in deep archive: a thaw is requested, rerun the proof once it lands' "$ROOT/out")" 1
claim "thaw lay · no refusal suffix is added over the thaw" "$(grep -c 'the restore refused' "$ROOT/out")" 0
claim "thaw lay · counted, so the forest never reads ✓" "$(count lay_refused)" 1

echo "   a lay the restore refused with a named fault, through the real line"
real_aside; RESTORE_TREE_RC=2; RESTORE_TREE_WORDS='✋ ConstraintError: no snapshot of this subject on 2026-11-02'
RESTORE_CHAIN_RC=1; RESTORE_CHAIN_WORDS='💥 MalfunctionError: the chain came back short'
run; rc=$?
claim "named fault · exits 2" "$rc" 2
snap refuse.lay-cause
claim "named fault · each lay names its own first fault" "$(grep -c '✗ laid aside: \(tree o/r/t · ✋ ConstraintError: no snapshot\|chain .claude · 💥 MalfunctionError: the chain came back short\)' "$ROOT/out")" 2
claim "named fault · no suffix repeats the refusal" "$(grep -c 'the restore refused' "$ROOT/out")" 0
claim "named fault · both lays counted" "$(count lay_refused)" 2

echo "   a lay the restore refused with no word"
real_aside; RESTORE_TREE_RC=2
run; rc=$?
claim "no cause · exits 2" "$rc" 2
snap refuse.lay-no-cause
claim "no cause · says the restore named none" "$(grep -c 'tree o/r/t · the restore named no cause' "$ROOT/out")" 1

echo "   a grove with no tree and no chain to lay aside says so, and is no refusal"
reset
migrate_apply
ASIDE=none
run; rc=$?
claim "none to lay · exits 0" "$rc" 0
snap lay-none
claim "none to lay · names both, as a 🌙" "$(grep -c '🌙 laid aside: .* — none in this grove to lay' "$ROOT/out")" 2

echo "   a read that gives no answer is a malfunction, never a count of zero"
for f in list versions tag version-tag head put; do
  reset
  migrate_apply
  FAULT="$f"
  run; rc=$?
  claim "$f faults · exits 1" "$rc" 1
  snap "fault.$f"
done
claim "put faults · names the receipt" "$(grep -c 'could not put the receipt: the endpoint timed out' "$ROOT/out")" 1

echo "   a grove no label ever reached"
reset
rm -f "$ROOT/recs/since.txt"
run; rc=$?
claim "no label · exits 2" "$rc" 2
snap refuse.no-label
claim "no label · names the grant" "$(grep -c 'the tag grant comes first' "$ROOT/out")" 1
claim "no label · no receipt" "$(test -f "$ROOT/receipt.json" && echo yes || echo no)" no

[[ "$failed" -ne 0 ]] && { sed 's/^/      │ /' "$ROOT/out" >&2; echo "💥 MalfunctionError: a claim failed" >&2; exit 1; }
echo "🌲 all claims passed ✔"
