#!/usr/bin/env bash
######################################################################
# .what = a verb on one crew runs beside the backup pass, and beside another verb, and none meets the other
#
# .why the pass runs every 3 hours, for an hour or more, and a freeze takes a crew's dir away. two acts on one
#   crew at the same moment would pack half of it, or put a daily copy over its last one
#
# guarantee:
#   - no network, no credential: the bucket is a dir
######################################################################
set -u

HERE="$(cd "$(dirname "${BASH_SOURCE[0]}")/../.." && pwd)"
BUNDLE="$HERE/src/grove.provision/5.devtools/5.27.backup"
export GROVE_ENV_SERVER=cloud@aws.ec2

fixture="$(mktemp -d)"
holder=""
trap '[[ -n "$holder" ]] && kill $holder 2>/dev/null; rm -rf "$fixture"' EXIT
ME="$(id -un)"

failed=0
claim() { # <name> <got> <want>
  if [[ "$2" == "$3" ]]; then echo "   • $1 ✔"; else echo "   💥 MalfunctionError: $1 · got '$2', want '$3'" >&2; failed=1; fi
}
has() { grep -qF -- "$1" "$2" && echo yes || echo no; }

echo "🌲 prove.git-tree-freeze-beside-a-pass"

# shellcheck source=/dev/null
source "$HERE/.play/permanent/play.grove.operations.sh"
# shellcheck source=/dev/null
source "$HERE/.agent/repo=.this/role=any/skills/git.tree.backup.sh"
# shellcheck source=/dev/null
source "$HERE/.play/permanent/play.snap.operations.sh"
snapdir="$HERE/.play/permanent/prove.git-tree-freeze-beside-a-pass.snap"
snap() { # <name> <file>
  play_snap_verify dir="$snapdir" name="$1" actual="$(sed -E -e "s#$fixture#<fixture>#g; s#/$ME/#/<seat>/#g" -e "s#as $ME\$#as <seat>#; s#user=$ME#user=<seat>#g" \
    -e "s#$(date -u +%F)#<today>#g" -e 's#detached at [0-9a-f]+#detached at <sha>#g' -e 's#pid [0-9]+#pid <pid>#g' -e 's#since [^ ]*Z#since <when>#g' -e 's#[0-9.]+ (KB|MB|B)#<size>#g' "$2")" || failed=1
}

unit_of() { printf 'user=%s/org=acme/repo=widget/tree=%s' "$ME" "$1"; }
feat="$(unit_of widget.feat-x)"

######################################################################
echo "   the lock, one per crew"
######################################################################
# .what = a process of its own that takes a crew's lock, says so, and keeps it until it is told to go
crew_taken_by() { # <unit> <verb> [<command that it runs once it has it>]
  rm -f "$fixture/taken" "$fixture/go"
  ( grove_backup_crew_lock_set "$1" "$2" 0 && : >"$fixture/taken" && { [[ -z "${3:-}" ]] || eval "$3"; }
    until [[ -e "$fixture/go" ]]; do sleep 0.05; done ) &
  holder=$!
  until [[ -e "$fixture/taken" ]]; do sleep 0.05; done
}
let_go() { : >"$fixture/go"; wait "$holder" 2>/dev/null; holder=""; }

crew_taken_by "$feat" git.tree.freeze
grove_backup_crew_lock_set "$(unit_of widget.spike)" play 0; claim "two crews at once: each takes its own" "$?" 0
grove_backup_crew_lock_del "$GROVE_BACKUP_CREW_LOCK_FD"
grove_backup_crew_lock_set "$feat" play 0; claim "the same crew twice: the second is told it is busy" "$?" 1
claim "it names who has it" "$(sed -E 's/pid [0-9]+/pid N/; s/since .*/since T/' <<<"$GROVE_BACKUP_CREW_LOCK_WHO")" "git.tree.freeze, pid N, since T"
grove_backup_crew_lock_set "$feat/actors" play 0; claim "a tree's conversation is the same crew" "$?" 1
let_go
grove_backup_crew_lock_set "$feat" play 0; claim "once it ends, the next one takes it" "$?" 0
grove_backup_crew_lock_del "$GROVE_BACKUP_CREW_LOCK_FD"

# a verb is killed while a command it ran is still at work: the lock ends with that command
( grove_backup_crew_lock_set "$feat" git.tree.rethaw 0; sleep 30 & echo $! >"$fixture/child"; kill -9 "$BASHPID" ) 2>/dev/null
grove_backup_crew_lock_set "$feat" play 0; claim "a verb was killed, its install lives on: still busy" "$?" 1
claim "it says that the verb ended, and what it began has not" "$(sed -E 's/.*pid [0-9]+//; s/, since .*//' <<<"$GROVE_BACKUP_CREW_LOCK_WHO")" " (it ended, and what it started has not)"
kill "$(cat "$fixture/child")"; sleep 0.2
grove_backup_crew_lock_set "$feat" play 0; claim "that install ends: the lock is free" "$?" 0
# what a verb starts to outlive it has none of its locks
grove_backup_crew_lock_free_run bash -c 'sleep 30 >/dev/null 2>&1 & echo $!' >"$fixture/child"
grove_backup_crew_lock_del "$GROVE_BACKUP_CREW_LOCK_FD"
grove_backup_crew_lock_set "$feat" play 0; claim "a server a verb started on purpose keeps no lock" "$?" 0
grove_backup_crew_lock_del "$GROVE_BACKUP_CREW_LOCK_FD"
kill "$(cat "$fixture/child")"

######################################################################
echo "   the scratch, one per act"
######################################################################
scratches() { find "$STATE/tmp" -mindepth 1 -maxdepth 1 2>/dev/null | wc -l; }
( grove_backup_run_begin; : >"$GROVE_BACKUP_RUN_TMP/unit.tar.gz"; kill -9 "$BASHPID" ) 2>/dev/null
claim "an act cut short leaves its scratch" "$(scratches)" 1
mkdir -p "$STATE/tmp/pack" && : >"$STATE/tmp/index"
rm -f "$fixture/taken" "$fixture/go"
( grove_backup_run_begin && echo "$GROVE_BACKUP_RUN_TMP" >"$fixture/other" && : >"$fixture/taken"; until [[ -e "$fixture/go" ]]; do sleep 0.05; done ) & holder=$!
until [[ -e "$fixture/taken" ]]; do sleep 0.05; done
claim "the next act clears it, and leaves an older engine's alone" "$(scratches)" 3
grove_backup_run_begin pass
claim "a pass clears an older engine's too, and never the scratch of one at work" "$(test -d "$(cat "$fixture/other")" && echo kept) · $(scratches)" "kept · 2"
# the act at work ends, and takes its lock file away just as another one looks at it
flock() { [[ "$entry" != "$(cat "$fixture/other")" ]] || rm -f "$entry/live"; command flock "$@"; }
grove_backup_run_clear_dead "$STATE/tmp"; unset -f flock
claim "one that ends as another looks: its lock file is not made again" "$(test -e "$(cat "$fixture/other")/live" && echo made) · $(scratches)" " · 2"
grove_backup_run_end; let_go; rm -rf "$STATE/tmp"

######################################################################
echo "   a pass meets a crew that a verb has"
######################################################################
run; claim "a first pass lands each subject" "$? · $(status .put)" "0 · $units"
printf 'more work\n' >>"$wt/draft.md"
packs_reset
crew_taken_by "$feat" git.tree.freeze
run; claim "it goes on past the crew, and ends ✓" "$? · $(status .verdict)" "0 · ok"
snap pass.meets-a-verb "$fixture/run.out"
claim "naught of that crew went up" "$(grep -c "$feat" "$fixture/puts")" 0
let_go
run; claim "the next pass puts it" "$? · $(grep -cx "$feat" "$fixture/puts")" "0 · 1"

######################################################################
echo "   git.tree.backup: one crew, now"
######################################################################
backup() { ( backup_main "$@" ) >"$fixture/out" 2>&1; }
puts() { sort "$fixture/puts" | sed "s#user=$ME/##" | paste -sd' '; }
( backup_main --help ) >"$fixture/out"; snap backup.help "$fixture/out"
packs_reset
printf 'and more\n' >>"$wt/draft.md"
backup --name widget.feat-x; claim "no --mode: a plan, and naught is put" "$? · $(puts)" "0 · "
snap backup.plan "$fixture/out"
backup --name widget.feat-x --mode apply; claim "apply: that crew alone goes up" "$? · $(puts)" "0 · org=acme/repo=widget/tree=widget.feat-x"
snap backup.apply "$fixture/out"
packs_reset; backup --name acme/widget.feat-x --mode apply; claim "apply again, by org and name: unchanged" "$? · $(puts)" "0 · "
snap backup.apply.unchanged "$fixture/out"
# a heavy one the pass would leave for tomorrow goes up when it is asked for by name
printf 'one line more\n' >>"$wt/$transcript_rel"
( GROVE_BACKUP_DAILY_PAST_BYTES=1; grove_backup_run ) >"$fixture/run.out" 2>&1
claim "a pass leaves a heavy one that went up today for tomorrow" "$(has 'left for tomorrow' "$fixture/run.out")" yes
packs_reset; ( GROVE_BACKUP_DAILY_PAST_BYTES=1; backup_main --name widget.feat-x --mode apply ) >"$fixture/out" 2>&1
claim "asked for by name, it goes up now" "$? · $(puts)" "0 · org=acme/repo=widget/tree=widget.feat-x/actors"
backup --name widget.dropped --mode apply; claim "a dir git dropped" "$?" 0
snap backup.orphan "$fixture/out"

GROVE_BACKUP_CREW_LOCK_WAIT_SECS=1
crew_taken_by "$feat" "the backup pass"
backup --name widget.feat-x --mode apply; claim "another act has the crew: it waits, then ✋" "$?" 2
snap backup.busy "$fixture/out"
( sleep 0.6; : >"$fixture/go" ) &
GROVE_BACKUP_CREW_LOCK_WAIT_SECS=20
backup --name widget.feat-x --mode apply; claim "that act ends while it waits: it goes on" "$?" 0
wait "$holder" 2>/dev/null; holder=""

printf 'x\n' >>"$wt/draft.md"
STUB_PUT=3; backup --name widget.feat-x --mode apply; claim "the put is denied" "$?" 2; snap backup.denied "$fixture/out"
STUB_PUT=5 GROVE_BACKUP_AWS_ERR="the endpoint reset the connection"; backup --name widget.feat-x --mode apply; claim "the put faults" "$?" 1; snap backup.fault "$fixture/out"
STUB_PUT=0 STUB_LIST=5 GROVE_BACKUP_AWS_ERR="the endpoint reset the connection"; backup --name widget.feat-x --mode apply; claim "the bucket does not list" "$?" 1; snap backup.unlisted "$fixture/out"
STUB_LIST=0
mv "$STATE/prefix.claimed" "$fixture/claimed"; mv "$STATE/status.json" "$fixture/status.json"
backup --name widget.feat-x --mode apply; claim "a rebuilt box of an old name puts naught" "$?" 2; snap backup.not-ours "$fixture/out"
mv "$fixture/claimed" "$STATE/prefix.claimed"; mv "$fixture/status.json" "$STATE/status.json"

backup; claim "no name" "$?" 2; snap backup.refuse.no-name "$fixture/out"
backup --name widget.feat; claim "a name no crew has" "$?" 2; snap backup.refuse.no-crew "$fixture/out"
backup --name widget.feat-x --into deep; claim "a flag it does not take" "$?" 2; snap backup.refuse.flag "$fixture/out"
backup --name widget.feat-x --mode go; claim "a mode that is none" "$?" 2; snap backup.refuse.mode "$fixture/out"
backup --name; claim "a flag with no value" "$?" 2; snap backup.refuse.no-value "$fixture/out"
gx clone -q "$origin" "$seat/git/other/widget" 2>/dev/null
backup --name widget; claim "a name in two orgs" "$?" 2; snap backup.refuse.two-orgs "$fixture/out"
rm -rf "$seat/git/other"

######################################################################
echo "   the engine a verb loads"
######################################################################
load() { ( unset -f grove_backup_run_begin; engine_dir() { printf '%s/engine' "$fixture"; }; engine_load "$@" ) >"$fixture/out" 2>&1; }
load; claim "a grove with none yet" "$?" 2; snap engine.absent "$fixture/out"
( GROVE_ENV_SERVER=local@unix; [[ -e /etc/grove/name ]] || { load; exit $?; }; exit 2 ); claim "a box that is no camp grove" "$?" 2
[[ -e /etc/grove/name ]] || snap engine.no-camp "$fixture/out"
load "$HERE"; claim "a restore onto such a box takes the checkout's" "$?" 0
mkdir -p "$fixture/engine" && cp "$BUNDLE"/grove.backup*.sh "$fixture/engine/"
load; claim "the installed one, of the same number" "$?" 0
sed -i 's/^GROVE_BACKUP_ENGINE_NUMBER=.*/GROVE_BACKUP_ENGINE_NUMBER=99/' "$fixture/engine/grove.backup.sh"
load; claim "a later one" "$?" 2; snap engine.later "$fixture/out"
sed -i '/^GROVE_BACKUP_ENGINE_NUMBER=/d' "$fixture/engine/grove.backup.sh"
load; claim "one from before the number" "$?" 2; snap engine.older "$fixture/out"

######################################################################
echo "   two lays of one repo, its clone absent"
######################################################################
fresh="$fixture/fresh/$ME"
restore() { ( HOME="$fresh"; restore_main --from grove-1 --of acme/widget "$@" ) >"$fixture/out" 2>&1; }
half='LAY_WORK="$fixture/w"; mkdir -p "$LAY_WORK" "$fresh/git/acme"; live="$fresh/git/acme/widget"; grove_backup_lay_unfinished_set "$live" k; gx clone -q "$origin" "$live" 2>/dev/null; grove_backup_lay_unfinished_mark_inside "$live"; echo mine >"$live/.git/of-the-first"; until grep -q tree=widget.feat-x "$fixture/out"; do sleep 0.05; done; for _ in {1..80}; do [[ -e "$live/.git/worktrees/widget.feat-x/gitdir" ]] && break; sleep 0.05; done; : >"$fixture/first.whole"; grove_backup_lay_unfinished_clear "$live"'
rm -rf "$fresh"; mkdir -p "$fresh"
# the first lays the clone, half done; the second begins, and waits
rm -f "$fixture/taken" "$fixture/go"
( grove_backup_crew_lock_set "$(unit_of widget)" "the lay of widget" 0; : >"$fixture/taken"; eval "$half" ) & holder=$!
until [[ -e "$fresh/git/acme/widget/.git/of-the-first" ]]; do sleep 0.05; done
restore --tree widget.feat-x; claim "the second waits, then links into the first's clone" "$? · $(cat "$fresh/git/acme/widget/.git/of-the-first" 2>/dev/null)" "0 · mine"
claim "it links only once that clone is whole" "$(test "$fresh/git/acme/widget/.git/worktrees/widget.feat-x/gitdir" -nt "$fixture/first.whole" && echo yes || echo no)" yes
claim "its tree is laid" "$(tail -n 1 "$fresh/git/acme/_worktrees/widget.feat-x/draft.md" 2>/dev/null)" "$(tail -n 1 "$fixture/dead/$ME/git/acme/_worktrees/widget.feat-x/draft.md" | sed 's/^x$/and more/')"
wait "$holder" 2>/dev/null; holder=""
# a crew another act has is refused by name; the run's peers go on
rm -rf "$fresh"; mkdir -p "$fresh"
GROVE_BACKUP_CREW_LOCK_WAIT_SECS=1
crew_taken_by "$feat" git.tree.rethaw
( HOME="$fresh"; restore_main --from grove-1 --all ) >"$fixture/out" 2>&1; claim "a restore of all, one crew busy: exit 2" "$?" 2
snap restore.one-busy "$fixture/out"
claim "each other one is laid" "$(test -d "$fresh/git/acme/_worktrees/widget.spike" && test -d "$fresh/git/acme/solo" && echo yes)" yes
claim "the busy one is not" "$(test -e "$fresh/git/acme/_worktrees/widget.feat-x" && echo yes || echo no)" no
let_go
GROVE_BACKUP_CREW_LOCK_WAIT_SECS=20

######################################################################
echo "   [freeze.i002] a crew at cold, and a pass"
######################################################################
# shellcheck source=/dev/null
source "$HERE/.play/permanent/play.crew.operations.sh"
# shellcheck source=/dev/null
source "$HERE/.agent/repo=.this/role=any/skills/git.tree.freeze.sh"
# shellcheck source=/dev/null
source "$BUNDLE/grove.backup.frozen.acts.sh"
crew_seams_set
set +o pipefail
trap '[[ -n "$holder" ]] && kill $holder 2>/dev/null; crews_down; rm -rf "$fixture"' EXIT
freeze() { ( freeze_main "$@" ) >"$fixture/out" 2>&1; }
puts_of() { grep -c -e "tree=$1\$" -e "tree=$1/actors\$" "$fixture/puts"; }
crew_with_talk() { crew_make "$1" && mkdir -p "$(tree_of "$1")/$ACTOR_AMBIENT/projects/p" && printf '{"type":"user","text":"hello from %s"}\n' "$1" >"$(tree_of "$1")/$ACTOR_AMBIENT/projects/p/0b7ef5f1-1c1b-4c5e-9f51-0123456789ab.jsonl"; }
daily_of() { printf '%s/grove=grove-1/bound=inside/user=%s/org=acme/repo=gadget/tree=%s%s/date=%s.tar.gz' "$BUCKET" "$ME" "$1" "${2:-}" "$(date -u +%F)"; }

q=gadget.feat-q
crew_with_talk "$q"
run; claim "a pass puts a crew that is up" "$? · $(puts_of "$q")" "0 · 2"
freeze set --name "$q" --into cold --mode apply; claim "it goes down to cold" "$?" 0
packed="$seat/.local/share/grove-freeze/acme/gadget/$q/packed"
packs_reset
run; claim "the next pass puts its two packed files" "$? · $(status .verdict) · $(puts_of "$q")" "0 · ok · 2"
claim "as they are, byte for byte" "$(cmp "$packed/contribution.tar.gz" "$(daily_of "$q")" && cmp "$packed/conversation.tar.gz" "$(daily_of "$q" /actors)" && echo same)" same
packs_reset; run; claim "and once: the pass after puts naught of it" "$? · $(puts_of "$q")" "0 · 0"
backup --name "$q"; claim "git.tree.backup of it, a plan" "$?" 0; snap backup.cold.plan "$fixture/out"
backup --name "$q" --mode apply; claim "and apply: unchanged" "$?" 0; snap backup.cold.unchanged "$fixture/out"

# the grove dies while the crew is cold: its daily copy is a tree again on the next one
fresh_restore() { ( HOME="$fresh"; grove_backup_seat_home() { printf '%s' "$HOME"; }; restore_main --from grove-1 "$@" ) >"$fixture/out" 2>&1; }
fresh_tree() { printf '%s/git/acme/_worktrees/%s' "$fresh" "$1"; }
rm -rf "$fresh"; mkdir -p "$fresh"
fresh_restore --of acme/gadget --tree "$q"; claim "a grove that died with a crew at cold: its daily copy lays" "$?" 0
claim "its edit, its note, and its conversation" "$(tail -n 1 "$(fresh_tree "$q")/src/quote.ts") · $(cat "$(fresh_tree "$q")/notes.md") · $(grep -c "hello from $q" "$(fresh_tree "$q")/$ACTOR_AMBIENT/projects/p/"*.jsonl)" "// an edit · notes · 1"

# another tree at its path
tombstone_out "$q"; gx -C "$gadget" worktree add -q -b feat-q-2 "$(tree_of "$q")" origin/main
packs_reset; run; claim "another tree sits at its path: the pass ends ✗" "$?" 1
grep -F -e 'frozen crew' -e 'in no subject' "$fixture/run.out" >"$fixture/out"; snap pass.cold-beside-a-tree "$fixture/out"
claim "that tree goes up by the usual rule" "$(puts_of "$q")" 1
gx -C "$gadget" worktree remove --force "$(tree_of "$q")" && gx -C "$gadget" branch -qD feat-q-2

echo "   a crew that moves while a pass runs"
# .what = a pass whose walk read a crew at an older moment
run_walked() { # <kind> <path> <tree>
  ( walked="$1"$'\t'"$ME"$'\t'"$2"$'\t'"user=$ME/org=acme/repo=gadget/tree=$3"; grove_backup_units_walk() { printf '%s\n' "$walked"; }; grove_backup_run ) >"$fixture/run.out" 2>&1
}
packs_reset; run_walked worktree "$(tree_of "$q")" "$q"; claim "it went to cold since the walk: its packed file goes up, its conversation is there already" "$? · $(puts_of "$q")" "0 · 1"
crew_with_talk gadget.feat-r
packs_reset; run_walked packed "$seat/.local/share/grove-freeze/acme/gadget/gadget.feat-r/packed" gadget.feat-r
claim "it came back since the walk: its tree goes up" "$? · $(puts_of gadget.feat-r)" "0 · 2"
cp -a "$packed" "$fixture/packed.kept"
freeze set --name "$q" --into deep --mode apply; claim "it goes down to deep" "$?" 0
packs_reset; run_walked packed "$packed" "$q"; claim "it went to deep since the walk: no copy, no fault" "$? · $(puts_of "$q")" "0 · 0"
packs_reset; run_walked worktree "$(tree_of "$q")" "$q"; claim "the same, walked as a tree" "$? · $(puts_of "$q")" "0 · 0"
# a freeze to deep that was cut once its record was up
mkdir -p "${packed%/*}" && cp -a "$fixture/packed.kept" "$packed" && : >"${packed%/*}/put-begun"
packs_reset; run; claim "its files are here, and its record is up: no daily copy lands over it" "$? · $(puts_of "$q")" "0 · 0"
backup --name "$q" --mode apply; claim "nor one by name" "$?" 2; snap backup.deep "$fixture/out"
rm -rf "$seat/.local/share/grove-freeze"
packs_reset; run_walked worktree "$(tree_of gadget.feat-s)" gadget.feat-s; claim "a tree a hand deleted since the walk is a fault, as ever" "$?" 1

######################################################################
echo "   a restore of a grove that died with frozen crews"
######################################################################
freeze_at="$(find "$BUCKET" -path "*/tree=$q/freeze=*" -name crew.json -printf '%h\n' | sed 's/.*freeze=//')"
record="$(find "$BUCKET" -path "*/tree=$q/freeze=*" -name crew.json)"
snap_restore() { sed "s/$freeze_at/<freeze>/g" "$fixture/out" >"$fixture/out.masked"; snap "$1" "$fixture/out.masked"; }
rm -rf "$fresh"; mkdir -p "$fresh"
fresh_restore --all; claim "--all: the frozen one is passed by" "$? · $(test -e "$(fresh_tree "$q")" && echo laid || echo not)" "0 · not"
tail -n 3 "$fixture/out" >"$fixture/tail"; snap restore.all.frozen "$fixture/tail"
fresh_restore --of acme/gadget --tree "$q"; claim "--tree: refused, with its call back" "$? · $(test -e "$(fresh_tree "$q")" && echo laid || echo not)" "2 · not"; snap restore.tree.frozen "$fixture/out"
fresh_restore --of acme/gadget --tree "$q" --into "$fresh/aside"; claim "--into: its daily copy, aside" "$? · $(cat "$fresh/aside/notes.md")" "0 · notes"
fresh_restore --of acme/gadget --tree "$q" --day "$freeze_at"; claim "--day <freeze>, with no --into" "$?" 2; snap_restore restore.freeze.no-into
fresh_restore --of acme/gadget --tree "$q" --day 2020-01-01T000000Z --into "$fresh/none"; claim "--day <no freeze of it>: it names the one it has" "$? · $(grep -c "it has: $freeze_at\$" "$fixture/out")" "2 · 1"; snap_restore restore.freeze.none
fresh_restore --of acme/gadget --tree "$q" --day "$freeze_at" --into "$fresh/frozen"
claim "--day <freeze> --into: the frozen copy, with its scratch and its conversation" "$? · $(cat "$fresh/frozen/.temp/plan.md") · $(cat "$fresh/frozen/$ACTOR_AMBIENT/projects/p/"*.jsonl | grep -c hello)" "0 · scratch · 1"
snap_restore restore.freeze.into

echo "   a newer tree wore its name"
touch -d '-2 hours' "$record"
tombstone_out "$q"; gx -C "$gadget" worktree add -q -b feat-q-3 "$(tree_of "$q")" origin/main && printf 'the newer one\n' >"$(tree_of "$q")/newer.md"
run >/dev/null; gx -C "$gadget" worktree remove --force "$(tree_of "$q")"
fresh_restore --all; claim "--all: neither is laid" "$? · $(test -e "$(fresh_tree "$q")" && echo laid || echo not)" "2 · not"
tail -n 4 "$fixture/out" >"$fixture/tail"; snap restore.all.newer "$fixture/tail"
fresh_restore --of acme/gadget --tree "$q"; claim "--tree: neither is laid" "$?" 2; snap restore.tree.newer "$fixture/out"
fresh_restore --of acme/gadget --tree "$q" --day 2020-01-01; claim "--day before either: neither" "$?" 2
fresh_restore --of acme/gadget --tree "$q" --day "$(date -u +%F)"; claim "the line it names lays the newer tree" "$? · $(cat "$(fresh_tree "$q")/newer.md")" "0 · the newer one"

echo "   it was called back"
rm -rf "$fresh"; mkdir -p "$fresh"
own="${record/grove=grove-1/grove=grove-2}"; own="${own%/*}/rethaw.json"
mkdir -p "${own%/*}" && echo '{}' >"$own"
fresh_restore --of acme/gadget --tree "$q"; claim "by another grove than this one: still frozen" "$?" 2
( printf 'grove-2\n' >"$fixture/etc/name"; fresh_restore --of acme/gadget --tree "$q" ); claim "by this grove, which replaced the old one: a tree like any" "$?" 0
printf 'grove-1\n' >"$fixture/etc/name"
echo '{}' >"${record%/*}/rethaw.json"; rm -rf "$fresh"; mkdir -p "$fresh"
fresh_restore --all; claim "by the old one itself: --all lays it" "$? · $(test -e "$(fresh_tree "$q")" && echo laid || echo not)" "0 · laid"

rm -rf "$fresh"; mkdir -p "$fresh"
STUB_CLASS=DEEP_ARCHIVE; fresh_restore --all; claim "--all, each copy awaits a thaw: not done, exit 2" "$?" 2
fresh_restore --of acme/gadget --tree "$q"; claim "one named alone that awaits a thaw: exit 0, as ever" "$?" 0
STUB_CLASS=STANDARD

[[ "$failed" -ne 0 ]] && { echo "💥 MalfunctionError: a claim failed" >&2; exit 1; }
echo "🌲 all claims passed ✔"
exit 0
