#!/usr/bin/env bash
######################################################################
# .what = prove a play catches a fault: plant it in a copy of the code, and run the play there (a claim must fail)
#
# .why  = `play.clamp.verify` reverts a whole file to HEAD, so it cannot ask about one line of a file that
#         is new, or about one guard among many
# .why a copy: this tree is never touched, so no cut run leaves a fault in it, and none rides in a commit or a deploy
#
# usage:
#   rhx play.fault.verify --play <slug> --fault <file> <old text> <new text> [--fault …]
#
# options:
#   --play SLUG                 a play under `.play/permanent/` (as `play.run`)
#   --fault FILE OLD NEW        OLD must be in FILE exactly once, as plain text; repeat per fault. FILE is under
#                               src, .play/permanent, or .agent/repo=.this: those are what the copy has
#   --within SECS               bound per run (default 900)
#   -h, --help                  show this header
#
# guarantee:
#   - this tree is read, never written; each fault has a fresh copy of its file, one fault at a time
#   - the play runs once with no fault, and is refused unless it is green there: so each claim that fails later,
#     fails by the fault
#   - a play that crashes, declines, or passes has not caught the fault, and says so
#   - it prints the claims that failed: read that they are about the guard that was broken
#
# exit:
#   0 = each fault was caught · 1 = one was not · 2 = a constraint
######################################################################
set -uo pipefail

ROOT="$(git rev-parse --show-toplevel 2>/dev/null)" || { echo "✋ ConstraintError: not inside a git checkout" >&2; exit 2; }
cd "$ROOT" || exit 2
# .what = end on a word that cannot be acted on, and say what to do. after the header, it closes that tree
LEAD="" PAD="   "
constraint() { echo "$LEAD✋ ConstraintError: $1" >&2; echo "$PAD└─ $2" >&2; exit 2; }
# .what = the lines on stdin, each a branch of the line above it
branches() { # <what goes ahead of each>
  sed -E 's/^ +//; s/^(.{200}).*/\1…/' | sed -E "\$!s#^#$1├─ #; \$s#^#$1└─ #"
}
USAGE="rhx play.fault.verify --play <slug> --fault <file> <old text> <new text>"

PARTS=(src .play/permanent .agent/repo=.this)
PLAY="" WITHIN=900 FILES=() OLDS=() NEWS=()
while [[ $# -gt 0 ]]; do
  case "$1" in
    --play|--within) [[ $# -ge 2 ]] || constraint "$1 needs a value" "$USAGE"
                     [[ "$1" == --play ]] && PLAY="${2%.play.sh}" || WITHIN="$2"; shift 2 ;;
    --fault) [[ $# -ge 4 ]] || constraint "--fault takes three words" "--fault <file> <old text> <new text>"
             FILES+=("${2#"$ROOT"/}") OLDS+=("$3") NEWS+=("$4"); shift 4 ;;
    --skill|--repo|--role) shift 2 ;;
    -h|--help) sed -n '3,/^####*$/p' "${BASH_SOURCE[0]}" | sed '/^####*$/d; s/^# \{0,1\}//'; exit 0 ;;
    *) constraint "unknown option '$1'" "see: rhx play.fault.verify --help" ;;
  esac
done
[[ -n "$PLAY" ]] || constraint "--play is required" "$USAGE"
[[ -f ".play/permanent/$PLAY.play.sh" ]] || constraint "no play .play/permanent/$PLAY.play.sh" "see the plays there are: tree .play/permanent -L 1 -P '*.play.sh'"
[[ "${#FILES[@]}" -gt 0 ]] || constraint "at least one --fault is required" "$USAGE"

# every fault must land, exactly once, before any run is spent
for i in "${!FILES[@]}"; do
  file="${FILES[$i]}"
  [[ "/$file/" != */../* && ( "$file" == src/* || "$file" == .play/permanent/* || "$file" == .agent/repo=.this/* ) ]] || constraint "no copy has $file" "a fault goes into a file under: ${PARTS[*]}"
  [[ -f "$file" && ! -L "$file" ]] || constraint "no file $file" "name it from the top of this checkout: $ROOT"
  text="$(cat "$file"; echo .)"
  rest="${text#*"${OLDS[$i]}"}"
  [[ "$rest" != "$text" ]] || constraint "fault $((i + 1)): its old text is not in $file" "${OLDS[$i]}"
  [[ "${rest#*"${OLDS[$i]}"}" == "$rest" ]] || constraint "fault $((i + 1)): its old text is in $file more than once" "${OLDS[$i]}"
done

COPY="$(mktemp -d)" || { echo "💥 MalfunctionError: could not make a scratch dir" >&2; exit 1; }
trap 'rm -rf "$COPY"' EXIT
trap 'exit 130' INT TERM
for part in "${PARTS[@]}"; do
  mkdir -p "$COPY/$(dirname "$part")" && cp -a "$part" "$COPY/$part" || { echo "💥 MalfunctionError: $part could not be copied to $COPY" >&2; exit 1; }
done

# .what = run the play on the copy, from within it: a play that asks its cwd, or GROVE_SRC, reads the copy too
run_copy() { (cd "$COPY" && GROVE_SRC="$COPY/src" GIT_CEILING_DIRECTORIES="$(dirname "$COPY")" timeout -k 30 "$WITHIN" bash "$COPY/.play/permanent/$PLAY.play.sh" 2>&1 </dev/null); }

echo "🐚 play.fault.verify --play $PLAY"
# a play that is red with no fault would read each fault as caught
said="$(run_copy)"; rc=$?
LEAD="   └─ " PAD="      "
[[ "$rc" -eq 0 ]] || { echo "   ├─ no fault · red"; tail -n 6 <<<"$said" | branches "   │  "; constraint "the play is not green on the copy with no fault in it: exit $rc" "the copy has ${PARTS[*]}, and is no git checkout. make it green first"; }
echo "   ├─ no fault · green"
missed=0
for i in "${!FILES[@]}"; do
  file="${FILES[$i]}"
  text="$(cat "$file"; echo .)"
  text="${text/"${OLDS[$i]}"/"${NEWS[$i]}"}"
  # written through, never moved over, so the copy keeps its mode
  printf '%s' "${text%.}" >"$COPY/$file"
  said="$(run_copy)"; rc=$?
  cp -a "$file" "$COPY/$file" || exit 1
  # the play's own failed claims: its last word on the run names no claim
  claims="$(grep -E '^ *(✋|💥) ' <<<"$said" | grep -v 'a claim failed')"
  echo "   ├─ $(basename "$file") · ${OLDS[$i]:0:70} → ${NEWS[$i]:0:50}"
  if [[ "$rc" -eq 1 && -n "$claims" ]]; then
    count="$(wc -l <<<"$claims")"
    echo "   │  └─ caught ✔ · $count $([[ "$count" -eq 1 ]] && echo claim || echo claims) failed"
    { head -n 3 <<<"$claims"; [[ "$count" -le 3 ]] || echo "… $((count - 3)) more"; } | branches "   │     "
    continue
  fi
  missed=$((missed + 1))
  echo "   │  └─ 💥 NOT caught · the play's exit was $rc"
  tail -n 4 <<<"$said" | branches "   │     "
done
echo "   └─ ${#FILES[@]} planted · $missed not caught"
[[ "$missed" -eq 0 ]]
