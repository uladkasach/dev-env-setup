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
#   - a play that crashes, declines, or passes has not caught the fault, and says so
#
# exit:
#   0 = each fault was caught · 1 = one was not · 2 = a constraint
######################################################################
set -uo pipefail

ROOT="$(git rev-parse --show-toplevel 2>/dev/null)" || { echo "✋ ConstraintError: not inside a git checkout" >&2; exit 2; }
cd "$ROOT" || exit 2
# .what = end on a word that cannot be acted on
constraint() { echo "✋ ConstraintError: $1" >&2; [[ -n "${2:-}" ]] && echo "   └─ $2" >&2; exit 2; }

PARTS=(src .play/permanent .agent/repo=.this)
PLAY="" WITHIN=900 FILES=() OLDS=() NEWS=()
while [[ $# -gt 0 ]]; do
  case "$1" in
    --play|--within) [[ $# -ge 2 ]] || constraint "$1 needs a value"
                     [[ "$1" == --play ]] && PLAY="${2%.play.sh}" || WITHIN="$2"; shift 2 ;;
    --fault) [[ $# -ge 4 ]] || constraint "--fault takes three words" "--fault <file> <old text> <new text>"
             FILES+=("${2#"$ROOT"/}") OLDS+=("$3") NEWS+=("$4"); shift 4 ;;
    --skill|--repo|--role) shift 2 ;;
    -h|--help) sed -n '3,/^####*$/p' "${BASH_SOURCE[0]}" | sed '/^####*$/d; s/^# \{0,1\}//'; exit 0 ;;
    *) constraint "unknown option '$1'" "see: rhx play.fault.verify --help" ;;
  esac
done
[[ -n "$PLAY" ]] || constraint "--play is required"
[[ -f ".play/permanent/$PLAY.play.sh" ]] || constraint "no play .play/permanent/$PLAY.play.sh"
[[ "${#FILES[@]}" -gt 0 ]] || constraint "at least one --fault is required"

# every fault must land, exactly once, before any run is spent
for i in "${!FILES[@]}"; do
  file="${FILES[$i]}"
  [[ "/$file/" != */../* && ( "$file" == src/* || "$file" == .play/permanent/* || "$file" == .agent/repo=.this/* ) ]] || constraint "no copy has $file" "a fault goes into a file under: ${PARTS[*]}"
  [[ -f "$file" && ! -L "$file" ]] || constraint "no file $file"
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

echo "🐚 play.fault.verify --play $PLAY"
missed=0
for i in "${!FILES[@]}"; do
  file="${FILES[$i]}"
  text="$(cat "$file"; echo .)"
  text="${text/"${OLDS[$i]}"/"${NEWS[$i]}"}"
  # written through, never moved over, so the copy keeps its mode
  printf '%s' "${text%.}" >"$COPY/$file"
  said="$(timeout -k 30 "$WITHIN" bash "$COPY/.play/permanent/$PLAY.play.sh" 2>&1 </dev/null)"; rc=$?
  cp -a "$file" "$COPY/$file" || exit 1
  # the play's own failed claims: its last word on the run names no claim
  claims="$(grep -E '^ *(✋|💥) ' <<<"$said" | grep -v 'a claim failed')"
  echo "   ├─ $(basename "$file") · ${OLDS[$i]:0:70} → ${NEWS[$i]:0:50}"
  if [[ "$rc" -eq 1 && -n "$claims" ]]; then
    echo "   │  ├─ caught ✔ · $(wc -l <<<"$claims") claim(s)"
    head -n 3 <<<"$claims" | sed -E 's/^ */   │  │  /; s/^(.{200}).*/\1…/'
    continue
  fi
  missed=$((missed + 1))
  echo "   │  ├─ 💥 NOT caught · the play's exit was $rc"
  tail -n 4 <<<"$said" | sed -E 's/^ */   │  │  /'
done
echo "   └─ ${#FILES[@]} planted · $missed not caught"
[[ "$missed" -eq 0 ]]
