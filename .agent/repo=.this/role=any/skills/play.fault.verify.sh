#!/usr/bin/env bash
######################################################################
# .what = prove a play catches a fault: plant it in the code, run the play (a claim must fail), restore
#
# .why  = `play.clamp.verify` reverts a whole file to HEAD, so it cannot ask about one line of a file that
#         is new, or about one guard among many. by hand each fault is an edit, a run, and an edit back,
#         and an edit back that is missed leaves the fault in the tree
#
# usage:
#   rhx play.fault.verify --play <slug> --fault <file> <old text> <new text> [--fault …]
#
# options:
#   --play SLUG                 a play under `.play/permanent/` (as `play.run`)
#   --fault FILE OLD NEW        OLD must be in FILE exactly once, as plain text; repeat per fault
#   --within SECS               bound per run (default 900)
#   -h, --help                  show this header
#
# guarantee:
#   - one fault at a time; the file is restored on ANY exit, then compared byte for byte
#   - a play that crashes, declines, or passes has not caught the fault, and says so
#
# exit:
#   0 = each fault was caught · 1 = one was not, or a restore failed · 2 = a constraint
######################################################################
set -uo pipefail

SKILLS="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
ROOT="$(git rev-parse --show-toplevel 2>/dev/null)" || { echo "✋ ConstraintError: not inside a git checkout" >&2; exit 2; }
cd "$ROOT" || exit 2
constraint() { echo "✋ ConstraintError: $1" >&2; [[ -n "${2:-}" ]] && echo "   └─ $2" >&2; exit 2; }

PLAY="" WITHIN=900 FILES=() OLDS=() NEWS=()
while [[ $# -gt 0 ]]; do
  case "$1" in
    --play|--within) [[ $# -ge 2 ]] || constraint "$1 needs a value"
                     [[ "$1" == --play ]] && PLAY="${2%.play.sh}" || WITHIN="$2"; shift 2 ;;
    --fault) [[ $# -ge 4 ]] || constraint "--fault takes three words" "--fault <file> <old text> <new text>"
             FILES+=("$2") OLDS+=("$3") NEWS+=("$4"); shift 4 ;;
    --skill|--repo|--role) shift 2 ;;
    -h|--help) sed -n '3,/^####*$/p' "${BASH_SOURCE[0]}" | sed '/^####*$/d; s/^# \{0,1\}//'; exit 0 ;;
    *) constraint "unknown option '$1'" "see: rhx play.fault.verify --help" ;;
  esac
done
[[ -n "$PLAY" ]] || constraint "--play is required"
[[ "${#FILES[@]}" -gt 0 ]] || constraint "at least one --fault is required"

# every fault must land, exactly once, before any run is spent
for i in "${!FILES[@]}"; do
  [[ -f "${FILES[$i]}" ]] || constraint "no file ${FILES[$i]}"
  text="$(cat "${FILES[$i]}"; echo .)"
  rest="${text#*"${OLDS[$i]}"}"
  [[ "$rest" != "$text" ]] || constraint "fault $((i + 1)): its old text is not in ${FILES[$i]}" "${OLDS[$i]}"
  [[ "${rest#*"${OLDS[$i]}"}" == "$rest" ]] || constraint "fault $((i + 1)): its old text is in ${FILES[$i]} more than once" "${OLDS[$i]}"
done

BAK="$(mktemp -d)" || { echo "💥 MalfunctionError: could not make a backup dir" >&2; exit 1; }
planted=""
restore() {
  [[ -n "$planted" ]] || return 0
  cat "$BAK/file" >"$planted" && cmp -s "$BAK/file" "$planted" \
    || { echo "💥 MalfunctionError: '$planted' was NOT restored; it is kept at $BAK/file" >&2; exit 1; }
  planted=""
}
trap 'restore; [[ -z "$planted" ]] && rm -rf "$BAK"' EXIT
trap 'exit 130' INT TERM

echo "🐚 play.fault.verify --play $PLAY"
missed=0
for i in "${!FILES[@]}"; do
  file="${FILES[$i]}"
  cp -p "$file" "$BAK/file" || exit 1
  planted="$file"
  text="$(cat "$file"; echo .)"
  text="${text/"${OLDS[$i]}"/"${NEWS[$i]}"}"
  # written through, never moved over, so the file keeps its mode
  printf '%s' "${text%.}" >"$file"
  said="$(bash "$SKILLS/play.run.sh" --play "$PLAY" --within "$WITHIN" 2>&1)"; rc=$?
  restore
  # the play's own failed claims: play.run's verdict on the run names no claim
  claims="$(grep -E '^ *(✋|💥) ' <<<"$said" | grep -vE "$PLAY (failed \(exit|declined)|a claim failed")"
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
