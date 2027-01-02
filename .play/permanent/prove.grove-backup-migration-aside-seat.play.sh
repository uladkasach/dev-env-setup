#!/usr/bin/env bash
######################################################################
# .what = the migration proof lays a keeper aside under the keeper's own seat, through the real restore
#
# .why the admin run (`--grove <slug>`) is a laptop user, and a boxless grove's keeper is keyed under the
#   grove's own seat (user=keeper/...): the restore derives its seat from `id -un`, so it refused every such
#   keeper and the proof read ✗ forever. only the aws transport is swapped here; the restore's own seat
#   check runs, and a caller who names no seat for a proof lay is still refused
#
# .the case
#   a pass puts a tree unit; its object is re-keyed from the caller's seat to seat `keeper`, which is no one who runs this
#   the proof's lay reads ok. the plain restore, with no seat named, is refused. a seat named with no --into is refused
######################################################################
set -u

HERE="$(cd "$(dirname "${BASH_SOURCE[0]}")/../.." && pwd)"
BUNDLE="$HERE/src/grove.provision/5.devtools/5.27.backup"

fixture="$(mktemp -d)"
trap 'rm -rf "$fixture"' EXIT
ME="$(id -un)"

failed=0
pass() { echo "   • $1 ✔"; }
fail() { echo "   💥 MalfunctionError: $1" >&2; failed=1; }
claim() { local label="$1"; shift; if "$@"; then pass "$label"; else fail "$label"; fi; }

echo "🌲 prove.grove-backup-migration-aside-seat"

# shellcheck source=/dev/null
source "$BUNDLE/grove-backup"
# shellcheck source=/dev/null
source "$HERE/.agent/repo=.this/role=any/skills/git.grove.backup.migration.verify.sh"

BUCKET="$fixture/bucket"
RECORDS="$fixture/records"
mkdir -p "$BUCKET" "$fixture/etc" "$RECORDS"
# the aws transport alone, as local files; each subshell that sources the restore gives them again
seams() {
grove_backup_name_file()   { printf '%s' "$fixture/etc/name"; }
grove_backup_bucket_file() { printf '%s' "$fixture/etc/bucket"; }
grove_backup_seat_home()   { printf '%s/%s' "$HOME_ROOT" "$ME"; }
grove_backup_state_dir()   { printf '%s' "$RECORDS"; }
printf '%s\n' 0123456789abcdef0123456789abcdef >"$fixture/etc/machine-id"
grove_backup_machine_id_file() { printf '%s' "$fixture/etc/machine-id"; }
GROVE_BACKUP_DISK_FLOOR_KB=0
grove_backup_s3_whoami() { return 0; }
grove_backup_s3_list() {
  local prefix="$1" out="$2" f key
  : >"$out"
  while IFS= read -r f; do
    key="${f#"$BUCKET"/}"
    [[ "$key" == "$prefix"* ]] || continue
    printf '%s\t%s\t%s\t%s\n' "$key" "$(date -u -r "$f" +%FT%T+00:00)" STANDARD 10 >>"$out"
  done < <(find "$BUCKET" -type f -name '*.tar.gz' | sort)
}
grove_backup_s3_prefixes() { find "$BUCKET" -mindepth 1 -maxdepth 1 -type d -printf '%f/\n' | sort >"$1"; }
grove_backup_s3_head() {
  [[ -f "$BUCKET/$1" ]] || return 6
  printf '%s\t%s\t%s\n' "$(cat "$BUCKET/$1.sha")" STANDARD None >"$2"
}
grove_backup_s3_put() { mkdir -p "$(dirname "$BUCKET/$2")" && cp "$1" "$BUCKET/$2" && printf '%s\n' "$3" >"$BUCKET/$2.sha"; }
grove_backup_s3_get()  { cp "$BUCKET/$1" "$2"; }
grove_backup_s3_thaw() { return 0; }
}
seams

gx() { git -c user.name=t -c user.email=t@example.com -c init.defaultBranch=main -c advice.detachedHead=false "$@"; }
origin="$fixture/origin/widget.git"
gx init -q --bare "$origin"
HOME_ROOT="$fixture/dead"
seat="$HOME_ROOT/$ME"
clone="$seat/git/acme/widget"
mkdir -p "$seat/git/acme"
gx clone -q "$origin" "$clone" 2>/dev/null
printf 'readme\n' >"$clone/README.md"
gx -C "$clone" add README.md && gx -C "$clone" commit -qm base
gx -C "$clone" push -q origin main 2>/dev/null
printf 'camper work\n' >"$clone/work.txt"

printf 'grove-1\n' >"$fixture/etc/name"
printf 'fixture-bucket\n' >"$fixture/etc/bucket"
( grove_backup_run ) >"$fixture/run.out" 2>&1

# the keeper is keyed under the grove's own seat, never the caller's
mv "$BUCKET/grove=grove-1/bound=inside/user=$ME" "$BUCKET/grove=grove-1/bound=inside/user=keeper"
key="$(cd "$BUCKET" && find . -type f -name '*.tar.gz' | sed 's#^\./##' | head -n 1)"
claim "the keeper is keyed under seat keeper" test "${key#*user=keeper/}" != "$key"
printf '%s\n' "$key" >"$fixture/keepers"

# the proof's lay, through the real aside check and the real restore; only the aws transport is swapped
grove_backup_migration_restore_run() {
  ( source "$HERE/.agent/repo=.this/role=any/skills/git.tree.backup.restore.sh"; seams; HOME="$fixture/fresh/$ME"; restore_main "$@" )
}
rm -rf "$fixture/fresh"; mkdir -p "$fixture/fresh/$ME" "$fixture/scratch"
GROVE_BACKUP_GROVE=grove-1
grove_backup_migration_aside_check "$fixture/keepers" "$fixture/scratch" >"$fixture/aside.out" 2>&1

# shellcheck source=/dev/null
source "$HERE/.play/permanent/play.snap.operations.sh"
snapdir="$HERE/.play/permanent/prove.grove-backup-migration-aside-seat.snap"
snap() { play_snap_verify dir="$snapdir" name="$1" actual="$(sed -e "s#$fixture#<fixture>#g" -e "s#$ME#<seat>#g" "$2")" || failed=1; }

snap aside.camper "$fixture/aside.out"
claim "admin run · the tree lays aside ok under the keeper's own seat" grep -q '^ok	tree acme/widget/widget$' "$fixture/aside.out"
claim "admin run · the work is laid" test "$(cat "$fixture/scratch/tree/work.txt" 2>/dev/null)" == "camper work"

# the refusal stands: a restore that names no seat for a proof lay is refused for a seat it is not
rm -rf "$fixture/fresh" "$fixture/plain"; mkdir -p "$fixture/fresh/$ME"
( HOME="$fixture/fresh/$ME"; source "$HERE/.agent/repo=.this/role=any/skills/git.tree.backup.restore.sh"; seams; \
  restore_main --from grove-1 --of acme/widget --tree widget --into "$fixture/plain" ) >"$fixture/plain.out" 2>&1; rc=$?
claim "no seat named · refused, exit 2" test "$rc" -eq 2
snap refuse.no-seat "$fixture/plain.out"
claim "no seat named · names the seat of the subject" grep -q 'belongs to seat keeper' "$fixture/plain.out"

# a seat named with no --into reaches a home: refused, and names the way
rm -rf "$fixture/fresh"; mkdir -p "$fixture/fresh/$ME"
( HOME="$fixture/fresh/$ME"; source "$HERE/.agent/repo=.this/role=any/skills/git.tree.backup.restore.sh"; seams; \
  GROVE_BACKUP_RESTORE_SEAT=keeper restore_main --from grove-1 --of acme/widget --tree widget ) >"$fixture/home.out" 2>&1; rc=$?
claim "seat named, no --into · refused, exit 2" test "$rc" -eq 2
snap refuse.seat-no-into "$fixture/home.out"
claim "seat named, no --into · lays naught" test ! -e "$fixture/fresh/$ME/git"

if [[ "$failed" -ne 0 ]]; then
  sed 's/^/      │ /' "$fixture/aside.out" >&2
  echo "💥 MalfunctionError: a claim failed" >&2
  exit 1
fi
echo "🌲 all claims passed ✔"
