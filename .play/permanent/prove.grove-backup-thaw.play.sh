#!/usr/bin/env bash
######################################################################
# .what = `git.grove.backup.thaw`, the admin tier's thaw of one archived backup object: it asks once, it
#   names a thaw under way and a thaw done, it reads a head and asks for none on `--read`, and it
#   refuses a key outside the grove
#
# .why three fix-texts hand a human this skill in place of a raw `aws` call, so the skill must do what
#   they promise: one request, never a second, and no write on a read
#
# guarantee:
#   - no aws: the head and the thaw seams are local stubs that log each call
######################################################################
set -u

HERE="$(cd "$(dirname "${BASH_SOURCE[0]}")/../.." && pwd)"
# shellcheck source=/dev/null
source "$HERE/.agent/repo=.this/role=any/skills/git.grove.backup.thaw.sh"

failed=0
claim() { # <name> <got> <want>
  if [[ "$2" == "$3" ]]; then echo "   • $1 ✔"; else echo "   💥 MalfunctionError: $1 · got '$2', want '$3'" >&2; failed=1; fi
}

echo "🌲 prove.grove-backup-thaw"

ROOT="$(mktemp -d)"
trap 'rm -rf "$ROOT"' EXIT
CALLS="$ROOT/calls.log"; : >"$CALLS"

grove_backup_reach_check() { GROVE_BACKUP_BUCKET=bkt; return 0; }
HEAD_CLASS=DEEP_ARCHIVE; HEAD_RESTORE=None; HEAD_RC=0; THAW_RC=0
grove_backup_s3_head() { echo "head $1" >>"$CALLS"; [[ "$HEAD_RC" -ne 0 ]] && { GROVE_BACKUP_AWS_ERR="the endpoint timed out"; return "$HEAD_RC"; }; printf 'abc123\t%s\t%s\n' "$HEAD_CLASS" "$HEAD_RESTORE" >"$2"; }
grove_backup_s3_version_head_get() { echo "vhead $1 $2" >>"$CALLS"; printf 'abc123\t%s\t%s\n' "$HEAD_CLASS" "$HEAD_RESTORE" >"$3"; }
grove_backup_s3_thaw() { echo "thaw $1" >>"$CALLS"; [[ "$THAW_RC" -ne 0 ]] && GROVE_BACKUP_AWS_ERR="the endpoint timed out"; return "$THAW_RC"; }
grove_backup_s3_version_thaw() { echo "vthaw $1 $2" >>"$CALLS"; return "$THAW_RC"; }

source "$HERE/.play/permanent/play.snap.operations.sh"
snapdir="$HERE/.play/permanent/prove.grove-backup-thaw.snap"
snap() { play_snap_verify dir="$snapdir" name="$1" actual="$(sed -e "s|$ROOT|<root>|g" "$ROOT/out")" || failed=1; }
run() { ( thaw_main "$@" ) >"$ROOT/out" 2>&1; }
calls() { grep -c "^$1" "$CALLS"; }
reset() { : >"$CALLS"; HEAD_CLASS=DEEP_ARCHIVE; HEAD_RESTORE=None; HEAD_RC=0; THAW_RC=0; }

K="grove=grove-1/bound=inside/user=<seat>/org=acme/repo=widget/tree=widget/date=2026-11-02.tar.gz"

echo "   an archived object not yet thawed"
reset
run --grove grove-1 --key "$K"; rc=$?
claim "ask · exits 0" "$rc" 0
snap ask
claim "ask · one thaw request" "$(calls thaw)" 1
claim "ask · names the wait" "$(grep -c 'thaw requested, eta 12–48h' "$ROOT/out")" 1

echo "   a thaw under way is asked for once"
reset; HEAD_RESTORE='request="true"'
run --grove grove-1 --key "$K"; rc=$?
claim "under way · exits 0" "$rc" 0
snap under-way
claim "under way · no second request" "$(calls thaw)" 0

echo "   a thaw done reads ✓"
reset; HEAD_RESTORE='request="false", expiry-date="Fri, 01 Jan 2027 00:00:00 GMT"'
run --grove grove-1 --key "$K"; rc=$?
claim "done · exits 0" "$rc" 0
snap done
claim "done · no request" "$(calls thaw)" 0

echo "   an object that is not archived needs no thaw"
reset; HEAD_CLASS=STANDARD
run --grove grove-1 --key "$K"; rc=$?
claim "standard · exits 0" "$rc" 0
claim "standard · no request" "$(calls thaw)" 0

echo "   a version is thawed by its id"
reset
run --grove grove-1 --key "$K" --version-id v1; rc=$?
claim "version · exits 0" "$rc" 0
claim "version · the version head is read" "$(calls vhead)" 1
claim "version · the version is thawed" "$(calls vthaw)" 1
claim "version · the current object is not" "$(calls thaw)" 0

echo "   --read writes no request"
reset
run --grove grove-1 --key "$K" --read; rc=$?
claim "read · exits 0" "$rc" 0
snap read
claim "read · no request" "$(( $(calls thaw) + $(calls vthaw) ))" 0

echo "   a key outside the grove is refused"
reset
run --grove grove-1 --key 'grove=grove-2/bound=inside/x/date=2026-11-02.tar.gz'; rc=$?
claim "outside · exits 2" "$rc" 2
snap refuse.outside
claim "outside · no call" "$(wc -l <"$CALLS" | tr -d ' ')" 0
run --grove grove-1 --key 'grove=grove-1/../grove-2/x'; rc=$?
claim "dot dot · exits 2" "$rc" 2
run --grove grove-1; rc=$?
claim "no key · exits 2" "$rc" 2

echo "   a thaw the grant denies, and a call that faults"
reset; THAW_RC=3
run --grove grove-1 --key "$K"; rc=$?
claim "denied · exits 2" "$rc" 2
snap refuse.denied
reset; THAW_RC=5
run --grove grove-1 --key "$K"; rc=$?
claim "fault · exits 1" "$rc" 1
snap fault.thaw
reset; HEAD_RC=6
run --grove grove-1 --key "$K"; rc=$?
claim "absent object · exits 2" "$rc" 2
snap refuse.absent

[[ "$failed" -ne 0 ]] && { sed 's/^/      │ /' "$ROOT/out" >&2; echo "💥 MalfunctionError: a claim failed" >&2; exit 1; }
echo "🌲 all claims passed ✔"
