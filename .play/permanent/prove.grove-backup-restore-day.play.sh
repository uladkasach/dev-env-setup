#!/usr/bin/env bash
######################################################################
# .what = `git.tree.backup.restore --day` lays one day's snapshot of one files subject
#
# .why the newest snapshot is not always the one a human wants: a day that carried the
#   work before a bad edit is the recovery. a day the subject lacks refuses, with where
#   to look; a day over --all or in a bad shape refuses before any unit runs
#
# .the case
#   pass 1 puts a unit; its object is re-dated to an older day. an edit and pass 2 put today.
#   restore --day <older> lays the older content; no --day lays today's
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

echo "🌲 prove.grove-backup-restore-day"

# shellcheck source=/dev/null
source "$BUNDLE/grove-backup"
# shellcheck source=/dev/null
source "$HERE/.agent/repo=.this/role=any/skills/git.tree.backup.restore.sh"

BUCKET="$fixture/bucket"
RECORDS="$fixture/records"
mkdir -p "$BUCKET" "$fixture/etc" "$RECORDS"
# the seams sit in one function, so a skill sourced later can be given them again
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
printf 'old work\n' >"$clone/work.txt"

printf 'grove-1\n' >"$fixture/etc/name"
printf 'fixture-bucket\n' >"$fixture/etc/bucket"
run() { ( grove_backup_run ) >"$fixture/run.out" 2>&1; }

run
old_key="$(find "$BUCKET" -type f -name '*.tar.gz' | head -n 1)"
claim "pass 1 · one object put" test -n "$old_key"

# re-date the object to an older day: its key and its stamp
older="$(date -u -d '5 days ago' +%F)"
today="$(date -u +%F)"
new_key="${old_key/date=$today/date=$older}"
mv "$old_key" "$new_key" && mv "$old_key.sha" "$new_key.sha"
touch -d "$older 12:00:00 UTC" "$new_key"

printf 'new work\n' >"$clone/work.txt"
run
claim "pass 2 · today's object is put beside the older one" test "$(find "$BUCKET" -type f -name '*.tar.gz' | wc -l)" -eq 2

fresh() { rm -rf "$fixture/fresh"; mkdir -p "$fixture/fresh/$ME"; }
restore_into_fresh() { fresh; ( HOME="$fixture/fresh/$ME"; restore_main --from grove-1 --of acme/widget --tree widget "$@" ) >"$fixture/out" 2>&1; }

# the text a human reads, per variant: the fixture root, the seat, and the days masked
# shellcheck source=/dev/null
source "$HERE/.play/permanent/play.snap.operations.sh"
snapdir="$HERE/.play/permanent/prove.grove-backup-restore-day.snap"
snap() { play_snap_verify dir="$snapdir" name="$1" actual="$(sed -e "s#$fixture#<fixture>#g" -e "s#$ME#<seat>#g" -e "s#$older#<older>#g" -e "s#$today#<today>#g" -e "s#${between:-none}#<between>#g" -e "s#plans \(day\|week\|month\)#plans <class>#" "$2")" || failed=1; }

restore_into_fresh; rc=$?
claim "newest · exits 0" test "$rc" -eq 0
snap newest "$fixture/out"
claim "newest · lays today's work" test "$(cat "$fixture/fresh/$ME/git/acme/widget/work.txt" 2>/dev/null)" == "new work"

restore_into_fresh --day "$older"; rc=$?
claim "--day · exits 0" test "$rc" -eq 0
snap day "$fixture/out"
claim "--day · lays that day's work, in place of the newest" test "$(cat "$fixture/fresh/$ME/git/acme/widget/work.txt" 2>/dev/null)" == "old work"

restore_into_fresh --day 2001-01-01; rc=$?
claim "absent day · refuses, exit 2" test "$rc" -eq 2
snap refuse.absent-day "$fixture/out"
claim "absent day · names the day" grep -q '2001-01-01' "$fixture/out"
claim "absent day · names where to look" grep -q 'git.tree.backup.get' "$fixture/out"

restore_into_fresh --day 'not-a-day'; rc=$?
claim "bad day · refuses, exit 2" test "$rc" -eq 2
snap refuse.bad-day "$fixture/out"
claim "bad day · names the shape" grep -q 'YYYY-MM-DD' "$fixture/out"

fresh; ( HOME="$fixture/fresh/$ME"; restore_main --from grove-1 --all --day "$older" ) >"$fixture/out" 2>&1; rc=$?
claim "--all · refuses, exit 2" test "$rc" -eq 2
snap refuse.all-clash "$fixture/out"
claim "--all · names the clash" grep -q 'does not combine with --all' "$fixture/out"
# a day between two puts lays the newest at or before it: no pass ran a put on a day naught moved
between="$(date -u -d "$older 1 day" +%F)"
restore_into_fresh --day "$between"; rc=$?
claim "a day between two puts · exits 0" test "$rc" -eq 0
snap day.between "$fixture/out"
claim "a day between two puts · names the day it reads" grep -q "tree=widget · $older · " "$fixture/out"
claim "a day between two puts · lays that older work" test "$(cat "$fixture/fresh/$ME/git/acme/widget/work.txt" 2>/dev/null)" == "old work"

# conversations have days as each other subject does: one whole file a day
talk_dir="$BUCKET/grove=grove-1/bound=inside/user=$ME/home=.claude"
mkdir -p "$talk_dir" "$fixture/talk/projects"
for d in "$older" "$today"; do
  printf 'as of %s\n' "$d" >"$fixture/talk/projects/s.jsonl"
  tar -czf "$talk_dir/date=$d.tar.gz" -C "$fixture/talk" .
done
fresh; ( HOME="$fixture/fresh/$ME"; restore_main --from grove-1 --home .claude --day "$older" ) >"$fixture/out" 2>&1; rc=$?
claim "conversations by day · exits 0" test "$rc" -eq 0
snap day.home "$fixture/out"
claim "conversations by day · lays that day's lines" test "$(cat "$fixture/fresh/$ME/.claude/projects/s.jsonl" 2>/dev/null)" == "as of $older"
rm -rf "$talk_dir"

# a subject an earlier agent left as a chain alone: --day refuses it, and names the backfill
mkdir -p "$talk_dir/chain=${older}T0000Z" && printf 'a base\n' >"$talk_dir/chain=${older}T0000Z/seg=0000.tar.gz"
fresh; ( HOME="$fixture/fresh/$ME"; restore_main --from grove-1 --home .claude --day "$older" ) >"$fixture/out" 2>&1; rc=$?
claim "chain subject · refuses, exit 2" test "$rc" -eq 2
snap refuse.chain-subject "$fixture/out"
claim "chain subject · names the backfill that makes it whole" grep -q 'rhx git.grove.backup.backfill --what chains --mode apply' "$fixture/out"
claim "chain subject · lays naught" test ! -e "$fixture/fresh/$ME/.claude"
fresh; ( HOME="$fixture/fresh/$ME"; restore_main --from grove-1 --home .claude --day 2001-01-01 ) >"$fixture/out" 2>&1; rc=$?
claim "chain subject, a day before it began · refuses, exit 2" test "$rc" -eq 2
claim "chain subject, a day before it began · says no snapshot by that day" grep -q 'no snapshot of this subject on or before 2001-01-01' "$fixture/out"
rm -rf "$talk_dir"

# get --days and --subject: the days a subject has, each with the class the label step plans
get_days() {
  (
    # shellcheck source=/dev/null
    source "$HERE/.agent/repo=.this/role=any/skills/git.tree.backup.get.sh"
    seams
    grove_backup_reach_check() { return 0; }
    get_main "$@"
  ) >"$fixture/get.out" 2>&1
}
get_days --from grove-1 --list --days --subject widget; rc=$?
claim "get --days · exits 0" test "$rc" -eq 0
snap get.days "$fixture/get.out"
# which class it is turns with the calendar, so the snapshot masks the word, and this asks for the one of that day
older_class="$(grove_backup_retention_class_get "$older" "$today" STANDARD)"
claim "get --days · the older day plans the class of its date, with its storage class" grep -qE "$older · STANDARD · plans ${older_class:?no class for $older}( |\$)" "$fixture/get.out"
claim "get --days · the newest day plans keep" grep -q "$today · STANDARD · plans keep" "$fixture/get.out"
zeta="$BUCKET/grove=grove-1/bound=inside/user=$ME/org=acme/repo=zeta/tree=zeta"
mkdir -p "$zeta" && printf 'x\n' >"$zeta/date=$today.tar.gz"
get_days --from grove-1 --list --days; rc=$?
claim "get --days · two subjects exit 0" test "$rc" -eq 0
snap get.days.many "$fixture/get.out"
claim "get --days · the first subject is a middle branch, the last closes the tree" bash -c "grep -q '^   ├─ org=acme/repo=widget/tree=widget\$' '$fixture/get.out' && grep -q '^   └─ org=acme/repo=zeta/tree=zeta\$' '$fixture/get.out'"
rm -rf "$zeta"
get_days --from grove-1 --list --subject 'no-such-text'; rc=$?
claim "get --subject · a text no subject has refuses, exit 2" test "$rc" -eq 2
snap get.refuse.subject "$fixture/get.out"
get_days --list --days; rc=$?
claim "get --days · with no --from refuses, exit 2" test "$rc" -eq 2
snap get.refuse.no-from "$fixture/get.out"

if [[ "$failed" -ne 0 ]]; then
  sed 's/^/      │ /' "$fixture/get.out" >&2
  sed 's/^/      │ /' "$fixture/out" >&2
  echo "💥 MalfunctionError: a claim failed" >&2
  exit 1
fi
echo "🌲 all claims passed ✔"