#!/usr/bin/env bash
######################################################################
# .what = drive rung 5 of `git.grove.ready.verify` through every retention arm, against a
#         fixture record dir, and fail unless each arm prints its own verdict, an unread
#         record is never read as "no backup agent", and a decline past 7 days halts
#
# .why  = the rung reads the box's own backup record (`/var/lib/grove-backup`): no dir is no
#         agent, an empty dir is no pass yet, `status.json` is a pass that ended, `since.txt`
#         a label that landed, `declined-since.txt` a streak of denied tags. `none` once did
#         double duty for "absent" and "could not measure", and no play could reach the rung,
#         since it asked a live box. the send seam (`GROVE_OPS_SEND`) answers each ask from
#         a fixture dir, so every arm is driven and its words are snapped
#
# .the arms
#   landed · none · first · fresh · red · declined (inside 7 days) · unread · unreadable
#   (the dir test, then the dir read) · the halt past 7 days, with and without a ground seat
#
# guarantee:
#   - HERMETIC: a temp HOME; the send is a stub executable that answers from a fixture dir.
#     no box, no tailnet, no credential is touched
#   - volatile values (the day, the age in days, the temp path) are masked, then snapped
######################################################################

set -uo pipefail

export LC_ALL=C.UTF-8

HERE="$(cd "$(dirname "${BASH_SOURCE[0]}")/../.." && pwd)"
SKILL="$HERE/.agent/repo=.this/role=any/skills/git.grove.ready.verify.sh"
[[ -f "$SKILL" ]] || { echo "   └─ ✋ ConstraintError: the subject is absent: $SKILL" >&2; exit 2; }

FIX="$(mktemp -d)" || { echo "   └─ 💥 MalfunctionError: could not build a fixture dir" >&2; exit 1; }
trap 'rm -rf "$FIX"' EXIT
export HOME="$FIX/home"
# the skill keeps its logs under the user's own dir: point it into the fixture
unset XDG_STATE_HOME
export GIT_FOREST_DIR="$FIX/forest"
mkdir -p "$HOME" "$GIT_FOREST_DIR/groves"
REC="$FIX/box/grove-backup"
GROVE="grove-fixture"

# the stub send: `<seat> --reply --await <n> --what '<shell> <quoted command>'`. it answers the
#   one command from the fixture record, with the exit code the command would give on a box
cat > "$FIX/send" <<'STUB'
#!/usr/bin/env bash
what=""
while [[ $# -gt 0 ]]; do
  case "$1" in --what) what="$2"; shift 2 ;; *) shift ;; esac
done
cmd="${what//\\/}"
case "$cmd" in
  'test -f $HOME/.zshrc') exit 1 ;;
  *'gh auth status'*) exit 0 ;;
  *'aws sts get-caller-identity'*) exit 0 ;;
  *"test -d /var/lib/grove-backup"*)
    [[ -n "${STUB_TESTD_RC:-}" ]] && exit "$STUB_TESTD_RC"
    [[ -d "$REC" ]] ;;
  *"ls -1 /var/lib/grove-backup"*)
    [[ -n "${STUB_LS_RC:-}" ]] && exit "$STUB_LS_RC"
    ls -1 "$REC" ;;
  *"cat /var/lib/grove-backup/declined-since.txt"*) cat "$REC/declined-since.txt" ;;
esac
STUB
chmod +x "$FIX/send"
export GROVE_OPS_SEND="$FIX/send" REC

failed=0; passed=0
claim() {
  local label="$1"; shift
  if "$@"; then echo "   ✔ $label"; passed=$((passed + 1)); return 0; fi
  echo "   💥 MalfunctionError: $label" >&2; failed=$((failed + 1))
}
has()    { [[ "$OUT" == *"$1"* ]]; }
hasnot() { [[ "$OUT" != *"$1"* ]]; }

# .what = a day N days back, as the box writes it
day_back() { date -u -d "$1 days ago" +%F; }

transcript=""
OUT="" RC=0
# $1 = a header · the fixture record is laid by the caller
climb() {
  local header="$1"
  OUT="$(timeout -k 5 60 bash "$SKILL" "$GROVE" --from 5 --upto 5 </dev/null 2>&1)" && RC=0 || RC=$?
  # masked: the temp dir, the days a streak reads, and the age in days
  OUT="${OUT//$FIX/<fix>}"
  OUT="$(printf '%s\n' "$OUT" | sed -E 's/[0-9]{4}-[0-9]{2}-[0-9]{2}/<day>/g; s/\(([0-9]+) days/(<age> days/g')"
  transcript+="## $header (exit $RC)"$'\n'"$OUT"$'\n\n'
}
fresh_record() { rm -rf "$REC"; mkdir -p "$REC"; }
unset STUB_TESTD_RC STUB_LS_RC

echo "🔎 prove.ready-ladder-retention-rung"
echo "   └─ subject: git.grove.ready.verify, rung 5 (the backup's retention tags)"
echo ""

# a pass that ended and a label that landed
fresh_record; : > "$REC/status.json"; : > "$REC/since.txt"
climb "landed: a pass ended and a label landed"
claim "landed · ready (exit 0)" [ "$RC" -eq 0 ]
claim "landed · names the landed tags" has "✔ retention tags landed"

# no agent on this box: the record dir is absent (the dir test answers 1)
rm -rf "$REC"
climb "none: no backup agent on this box"
claim "none · ready (exit 0), a 🌙 and no more" [ "$RC" -eq 0 ]
claim "none · says no agent, none to label" has "🌙 no backup agent on this box: none to label"

# an agent that enrolled, and no pass ended yet
fresh_record
climb "first: enrolled, and its first pass has not ended"
claim "first · says no label can land before the first pass ends" has "the first backup pass has not ended"

# a pass ended, and no label has landed
fresh_record; : > "$REC/status.json"
climb "fresh: a pass ended, and no label has landed"
claim "fresh · says no tag has landed yet" has "🌙 no tag has landed yet"

# tags denied, and none ever landed: the red window stays open
fresh_record; : > "$REC/status.json"; day_back 3 > "$REC/declined-since.txt"
climb "red: tags denied, and none has landed"
claim "red · says the red window stays open" has "and none has landed: the red window stays open"

# tags denied inside the 7-day window, after a label landed
fresh_record; : > "$REC/status.json"; : > "$REC/since.txt"; day_back 3 > "$REC/declined-since.txt"
climb "declined: tags denied inside the 7-day window, after a label landed"
claim "declined · ready (exit 0), inside the window" [ "$RC" -eq 0 ]
claim "declined · names the window, and that the grant is awaited" has "inside the 7-day decline window): infra's grant is awaited"

# a decline file with no day in it: it is read as unread, never as a clean pass
fresh_record; : > "$REC/status.json"; : > "$REC/since.txt"; echo "garbled" > "$REC/declined-since.txt"
climb "unread: a decline file that names no day"
claim "unread · says the record did not answer" has "the retention record did not answer"
claim "unread · names its logs" has "retention.log"

# the dir test could not be answered (rc 2): could not measure, never "none"
fresh_record
STUB_TESTD_RC=2 climb "unreadable: the dir test did not answer"
claim "unreadable test · is no 'none'" hasnot "no backup agent on this box"
claim "unreadable test · names the dir and the rc it answered" has "the backup record at /var/lib/grove-backup could not be read (the ask answered 2)"

# the dir is there and its read fails: the same, with that read's rc
fresh_record
STUB_LS_RC=2 climb "unreadable: the dir is there and its read fails"
claim "unreadable read · is no 'none'" hasnot "no backup agent on this box"
claim "unreadable read · names the rc it answered" has "(the ask answered 2)"

# a decline past 7 days after a label landed: a halt that names the grant, and its fix
fresh_record; : > "$REC/status.json"; : > "$REC/since.txt"; day_back 12 > "$REC/declined-since.txt"
climb "halt: tags denied past 7 days, no ground seat registered"
claim "halt · rung 5 is named, and the box is not ready (exit 3)" bash -c '[[ "$1" -eq 3 && "$2" == *"rung 5 (creds)"* && "$2" == *"ask ahbode/infrastructure"* ]]' _ "$RC" "$OUT"
claim "halt · with no ground seat, the fix addresses the grove itself" has "rhx git.grove.send $GROVE --repo .this --role any \\"

# the same decline, with a ground seat registered: the fix addresses the ground seat
printf '{}\n' > "$GIT_FOREST_DIR/groves/$GROVE.ground.json"
climb "halt: tags denied past 7 days, a ground seat registered"
claim "halt · with a ground seat, the fix addresses it" has "rhx git.grove.send $GROVE.ground --repo .this --role any \\"
rm -f "$GIT_FOREST_DIR/groves/$GROVE.ground.json"

# shellcheck source=/dev/null
source "$HERE/.play/permanent/play.snap.operations.sh"
claim "snapshot · every arm's words" \
  play_snap_verify dir="$HERE/.play/permanent/prove.ready-ladder-retention-rung.snap" name=transcript actual="$transcript"

echo ""
echo "🌊 $passed pass · $failed failed"
[[ "$failed" -eq 0 ]] || exit 1
exit 0
