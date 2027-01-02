#!/usr/bin/env bash
######################################################################
# .what = `git.tree.backup.recover` returns a day the rules let go, and only that
#
# .why the 3-day way back must work before the rules run: a mis-tag found late is recovered by
#   it. each status of a key (current, ready, archived, gone, none) must branch to its one act,
#   a copy must read its sha back, and a ✋ must act on naught
#
# guarantee:
#   - no aws: the version list and each version seam are a local fixture
######################################################################
set -u

HERE="$(cd "$(dirname "${BASH_SOURCE[0]}")/../.." && pwd)"
fixture="$(mktemp -d)"
trap 'rm -rf "$fixture"' EXIT
ME="$(id -un)"

failed=0
claim() { local label="$1"; shift; if "$@"; then echo "   • $label ✔"; else echo "   💥 MalfunctionError: $label" >&2; failed=1; fi; }

echo "🌲 prove.grove-backup-recover"

# shellcheck source=/dev/null
source "$HERE/.agent/repo=.this/role=any/skills/git.tree.backup.recover.sh"

# the box: it is grove-1, with a bucket
grove_backup_reach_check() { GROVE_BACKUP_GROVE=grove-1; GROVE_BACKUP_BUCKET=fixture-bucket; return 0; }

VERS="$fixture/versions"      # key vid kind latest lastmod size class
CALLS="$fixture/calls"        # each act a seam made
RESTORE_FACT=None             # the Restore header a head reads
SHA_OLD=aaaa
SHA_NEW=aaaa
: >"$VERS"; : >"$CALLS"

VERS_RC=0                     # what the version-list seam answers: 0 ok · 1 a fault
grove_backup_s3_versions_get() { [[ "$VERS_RC" -eq 0 ]] || { GROVE_BACKUP_AWS_ERR="the endpoint timed out"; return 1; }; awk -F'\t' -v p="$1" 'index($1, p) == 1' "$VERS" >"$2"; }
HEAD_RC=0                     # what the version head seam answers: 0 ok · 5 no answer
HEAD2_RC=0                    # what the read-back of the recovered key answers: 0 ok · 5 no answer
grove_backup_s3_version_head_get() { [[ "$HEAD_RC" -eq 0 ]] || { GROVE_BACKUP_AWS_ERR="the endpoint timed out"; return "$HEAD_RC"; }; printf '%s\t%s\t%s\n' "$SHA_OLD" STANDARD "$RESTORE_FACT" >"$3"; }
THAW_RC=0                     # what the thaw seam answers: 0 ok · 3 the grant is denied · 5 no answer
COPY_RC=0                     # what the copy seam answers: 0 ok · 3 the grant is denied · 5 no answer
grove_backup_s3_version_current_set() { echo "copy $1 $2" >>"$CALLS"; [[ "$COPY_RC" -le 3 ]] || GROVE_BACKUP_AWS_ERR="the endpoint timed out"; return "$COPY_RC"; }
grove_backup_s3_version_thaw() { echo "thaw $1 $2" >>"$CALLS"; [[ "$THAW_RC" -le 3 ]] || GROVE_BACKUP_AWS_ERR="the endpoint timed out"; return "$THAW_RC"; }
grove_backup_s3_head() { [[ "$HEAD2_RC" -eq 0 ]] || { GROVE_BACKUP_AWS_ERR="the endpoint timed out"; return "$HEAD2_RC"; }; printf '%s\t%s\t%s\n' "$SHA_NEW" STANDARD None >"$2"; }

S="org=acme/repo=widget/tree=widget"
key_of() { printf 'grove=grove-1/bound=inside/user=%s/%s/date=%s.tar.gz' "$ME" "$S" "$1"; }
at() { date -u -d "$1 days ago" +%FT%T+00:00; }
reset() { : >"$VERS"; : >"$CALLS"; RESTORE_FACT=None; SHA_OLD=aaaa; SHA_NEW=aaaa; THAW_RC=0; COPY_RC=0; VERS_RC=0; HEAD_RC=0; HEAD2_RC=0; GROVE_BACKUP_AWS_ERR=""; }
# a key with an expired version: a marker 1 day old over a version of the given class
expired() { # <day> <class>
  printf '%s\tv1\tversion\tfalse\t%s\t100\t%s\n' "$(key_of "$1")" "$(at 40)" "$2" >>"$VERS"
  printf '%s\tm1\tmarker\ttrue\t%s\t0\tSTANDARD\n' "$(key_of "$1")" "$(at 1)" >>"$VERS"
}
recover() { ( recover_main "$@" ) >"$fixture/out" 2>&1; }
copies() { grep -c '^copy' "$CALLS"; }
# the text a human reads, per variant: the fixture root and the seat masked, every other byte read
# shellcheck source=/dev/null
source "$HERE/.play/permanent/play.snap.operations.sh"
snapdir="$HERE/.play/permanent/prove.grove-backup-recover.snap"
snap() { play_snap_verify dir="$snapdir" name="$1" actual="$(sed -e "s#$fixture#<fixture>#g" -e "s#user=$ME/#user=<seat>/#g" "$fixture/out")" || failed=1; }
thaws() { grep -c '^thaw' "$CALLS"; }

# the transformers
claim "status · no line is none" test "$(printf '' | grove_backup_recover_version_get)" == none
claim "status · a marker alone is gone" test "$(printf 'k\tm\tmarker\ttrue\t2026-01-01T00:00:00+00:00\t0\tSTANDARD\n' | grove_backup_recover_version_get)" == gone
claim "sha · equal and non-empty" grove_backup_recover_sha_is_equal abc abc
claim "sha · empty is never equal" bash -c "source '$HERE/.agent/repo=.this/role=any/skills/git.tree.backup.recover.sh' && ! grove_backup_recover_sha_is_equal '' ''"
claim "days left · a marker 1 day old leaves 2" test "$(grove_backup_recover_days_left_get "$(at 1)" "$(date -u +%s)")" == 2
claim "days left · a marker 4 days old leaves 0, never below" test "$(grove_backup_recover_days_left_get "$(at 4)" "$(date -u +%s)")" == 0

# each kind of subject is named to a restore by words of its own
while IFS='|' read -r unit words; do
  claim "restore words · $unit" test "$(recover_restore_words "user=u/$unit")" == "$words"
done <<'EOF'
home=.claude|--home .claude
org=acme/orphan=widget.lost|--orphan acme/widget.lost
org=acme/repo=widget/setaside=widget.old|--of acme/widget --setaside widget.old
org=acme/repo=widget/tree=widget|--of acme/widget --tree widget
org=acme/repo=widget/tree=widget.x/actors|--of acme/widget --tree widget.x
EOF

# plan acts on naught
reset; expired 2026-11-20 STANDARD
recover --from grove-1 --subject "$S" --day 2026-11-20 --mode plan; rc=$?
claim "plan · exits 0" test "$rc" -eq 0
snap plan
claim "plan · acts on naught" test "$(copies)" -eq 0
claim "plan · names the days left" grep -q '2 days left' "$fixture/out"

# apply a ready version
recover --from grove-1 --subject "$S" --day 2026-11-20 --mode apply; rc=$?
claim "apply · exits 0" test "$rc" -eq 0
snap apply
claim "apply · one copy, of that version" grep -q "^copy .*2026-11-20.tar.gz v1\$" "$CALLS"
claim "apply · sha equal is named" grep -q 'sha256 equal' "$fixture/out"
claim "apply · names the way back onto a box" grep -q 'git.tree.backup.restore --from grove-1 --day 2026-11-20' "$fixture/out"
claim "apply · that line names the subject, and leaves no blank to fill" bash -c "! grep -qE '<(org|dir|tree)' '$fixture/out'"

# a sha that differs fails loud
reset; expired 2026-11-20 STANDARD; SHA_NEW=bbbb
recover --from grove-1 --subject "$S" --day 2026-11-20 --mode apply; rc=$?
claim "sha differs · exits 1" test "$rc" -eq 1
snap refuse.sha-differs
claim "sha differs · names both" grep -q "'bbbb' vs 'aaaa'" "$fixture/out"

# a key already current converges
reset
printf '%s\tv9\tversion\ttrue\t%s\t100\tSTANDARD\n' "$(key_of 2026-11-21)" "$(at 1)" >>"$VERS"
recover --from grove-1 --subject "$S" --day 2026-11-21 --mode apply; rc=$?
claim "current · exits 0" test "$rc" -eq 0
snap current
claim "current · says already current" grep -q 'already current' "$fixture/out"
claim "current · acts on naught" test "$(copies)" -eq 0

# gone and none refuse, exit 2
reset
printf '%s\tm1\tmarker\ttrue\t%s\t0\tSTANDARD\n' "$(key_of 2026-11-22)" "$(at 4)" >>"$VERS"
recover --from grove-1 --subject "$S" --day 2026-11-22 --mode apply; rc=$?
claim "gone · refuses, exit 2" test "$rc" -eq 2
snap refuse.gone
claim "gone · names the 3-day window" grep -q '3-day window' "$fixture/out"
recover --from grove-1 --subject "$S" --day 2026-11-23 --mode apply; rc=$?
claim "none · refuses, exit 2" test "$rc" -eq 2
snap refuse.none
claim "none and gone · the one message" grep -q 'no snapshot to recover at this key' "$fixture/out"
claim "none · acts on naught" test "$(copies)" -eq 0

# an archived version thaws first, never copies
reset; expired 2026-11-24 DEEP_ARCHIVE
recover --from grove-1 --subject "$S" --day 2026-11-24 --mode plan; rc=$?
claim "archived plan · sends no thaw" test "$(thaws)" -eq 0
snap archived.plan
recover --from grove-1 --subject "$S" --day 2026-11-24 --mode apply; rc=$?
claim "archived apply · exits 0 with a 🌙" bash -c "test $rc -eq 0 && grep -q '🌙 thaw requested' '$fixture/out'"
snap archived.apply
claim "archived apply · one thaw, no copy" bash -c "test \"\$(grep -c '^thaw' '$CALLS')\" -eq 1 && test \"\$(grep -c '^copy' '$CALLS')\" -eq 0"
: >"$CALLS"; RESTORE_FACT='ongoing-request="true"'
recover --from grove-1 --subject "$S" --day 2026-11-24 --mode apply; rc=$?
claim "archived, thaw under way · no second request" test "$(thaws)" -eq 0
claim "archived, thaw under way · exits 0 and names the wait" bash -c "test $rc -eq 0 && grep -q 'a thaw is under way' '$fixture/out'"
snap archived.thaw-under-way
RESTORE_FACT='ongoing-request="false", expiry-date="Fri, 01 Jan 2027 00:00:00 GMT"'
recover --from grove-1 --subject "$S" --day 2026-11-24 --mode apply; rc=$?
claim "archived, thawed · the copy runs" test "$(copies)" -eq 1

# a grant that may not thaw: the admin tier's command, and no copy
reset; expired 2026-11-24 DEEP_ARCHIVE; THAW_RC=3
recover --from grove-1 --subject "$S" --day 2026-11-24 --mode apply; rc=$?
claim "thaw denied · refuses, exit 2" test "$rc" -eq 2
snap refuse.thaw-denied
claim "thaw denied · names the admin tier's thaw skill, never a raw aws call" bash -c "grep -q 'rhx git.grove.backup.thaw --grove grove-1 --key' '$fixture/out' && ! grep -q 'aws s3api' '$fixture/out'"
claim "thaw denied · no copy" test "$(copies)" -eq 0

# a grant that may not copy back
reset; expired 2026-11-20 STANDARD; COPY_RC=3
recover --from grove-1 --subject "$S" --day 2026-11-20 --mode apply; rc=$?
claim "copy denied · refuses, exit 2" test "$rc" -eq 2
snap refuse.copy-denied
claim "copy denied · names the grant" grep -q 's3:GetObjectVersion' "$fixture/out"

# a call that gives no answer is a malfunction that names its cause, never a refusal
reset; expired 2026-11-20 STANDARD; COPY_RC=5
recover --from grove-1 --subject "$S" --day 2026-11-20 --mode apply; rc=$?
claim "copy faults · a malfunction, exit 1" test "$rc" -eq 1
snap fault.copy
claim "copy faults · names the cause" grep -q 'the copy failed' "$fixture/out"
reset; expired 2026-11-20 STANDARD; HEAD_RC=5
recover --from grove-1 --subject "$S" --day 2026-11-20 --mode apply; rc=$?
claim "version head faults · a malfunction, exit 1" test "$rc" -eq 1
snap fault.version-head
claim "version head faults · acts on naught" test "$(copies)" -eq 0
reset; expired 2026-11-20 STANDARD; HEAD2_RC=5
recover --from grove-1 --subject "$S" --day 2026-11-20 --mode apply; rc=$?
claim "read-back faults · a malfunction, exit 1" test "$rc" -eq 1
snap fault.read-back
claim "read-back faults · names the key it could not read" grep -q 'could not read the recovered key back' "$fixture/out"
reset; expired 2026-11-24 DEEP_ARCHIVE; THAW_RC=5
recover --from grove-1 --subject "$S" --day 2026-11-24 --mode apply; rc=$?
claim "thaw faults · a malfunction, exit 1" test "$rc" -eq 1
snap fault.thaw
claim "thaw faults · no copy" test "$(copies)" -eq 0

# a version past the 5 GB a copy-object takes
reset
printf '%s\tv1\tversion\tfalse\t%s\t6000000000\tSTANDARD\n' "$(key_of 2026-11-20)" "$(at 40)" >>"$VERS"
printf '%s\tm1\tmarker\ttrue\t%s\t0\tSTANDARD\n' "$(key_of 2026-11-20)" "$(at 1)" >>"$VERS"
recover --from grove-1 --subject "$S" --day 2026-11-20 --mode apply; rc=$?
claim "past 5 GB · refuses, exit 2" test "$rc" -eq 2
snap refuse.past-5gb
claim "past 5 GB · acts on naught" test "$(copies)" -eq 0

# a storage class the recover does not know is never guessed
reset; expired 2026-11-20 MYSTERY_CLASS
recover --from grove-1 --subject "$S" --day 2026-11-20 --mode apply; rc=$?
claim "unknown class · a malfunction, exit 1" test "$rc" -eq 1
snap fault.unknown-class
claim "unknown class · acts on naught" test "$(copies)" -eq 0

# the days list
reset; expired 2026-11-20 STANDARD; expired 2026-11-25 DEEP_ARCHIVE
recover --from grove-1 --subject "$S"; rc=$?
claim "list · exits 0" test "$rc" -eq 0
snap list
claim "list · names each day with its class and days left" bash -c "grep -q '2026-11-20 · STANDARD · 2 days left' '$fixture/out' && grep -q '2026-11-25 · DEEP_ARCHIVE · 2 days left' '$fixture/out'"
claim "list · names two days" grep -q '2 days recoverable' "$fixture/out"

# a subject with no day let go inside its window: the list names that edge, never an empty tree
reset
recover --from grove-1 --subject "$S"; rc=$?
claim "list, none recoverable · exits 0" test "$rc" -eq 0
snap list.none
claim "list, none recoverable · names the 3 days" grep -q 'none was let go inside its 3 days' "$fixture/out"

# the version list faults: a malfunction that names the cause, in the list and in one day
reset; VERS_RC=1
recover --from grove-1 --subject "$S"; rc=$?
claim "list, versions read faults · a malfunction, exit 1" test "$rc" -eq 1
snap fault.versions-list
claim "list, versions read faults · names the cause" grep -q 'the endpoint timed out' "$fixture/out"
recover --from grove-1 --subject "$S" --day 2026-11-20 --mode apply; rc=$?
claim "day, versions read faults · a malfunction, exit 1" test "$rc" -eq 1
snap fault.versions-day
claim "day, versions read faults · acts on naught" test "$(copies)" -eq 0

# refusals before any act
reset; expired 2026-11-20 STANDARD
recover --from grove-2 --subject "$S" --day 2026-11-20 --mode apply; rc=$?
claim "other grove · refuses, exit 2" test "$rc" -eq 2
snap refuse.other-grove
claim "other grove · prints the wake and the send" bash -c "grep -q 'git.grove.wake grove-2' '$fixture/out' && grep -q 'git.grove.send' '$fixture/out'"
recover --from grove-1 --subject "$S" --mode apply; rc=$?
claim "apply with no day · refuses, exit 2" test "$rc" -eq 2
snap refuse.no-day
recover --from grove-1 --subject "$S" --day 'not-a-day'; rc=$?
claim "bad day · refuses, exit 2" test "$rc" -eq 2
snap refuse.bad-day
recover --from grove-1 --subject "$S/chain=2026-11-20T0800Z" --day 2026-11-20; rc=$?
claim "a shape no pass writes · refuses, exit 2" test "$rc" -eq 2
snap refuse.bad-subject
claim "every refusal acted on naught" test "$(copies)" -eq 0

[[ "$failed" -ne 0 ]] && { sed 's/^/      │ /' "$fixture/out" >&2; echo "💥 MalfunctionError: a claim failed" >&2; exit 1; }
echo "🌲 all claims passed ✔"
