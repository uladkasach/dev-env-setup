#!/usr/bin/env bash
######################################################################
# .what = can a given user reach a path on this box: each directory on the
#         way, its owner, group, and mode, and the verdict for that user
#
# .why  = a question like "can the ground seat read camper's worktree" is a
#         walk of every ancestor's execute bit plus the target's read bit,
#         judged by owner, then group, then other. one call, never a guess
#
# usage:
#   rhx path.access.get --path <dir-or-file> --user <name>
#
# guarantee:
#   - READ-ONLY: stat, getent, id, getfacl; no write, no sudo
#   - judges by the classic mode bits; an ACL on a step is named, never judged
#
# exit: 0 = the user can reach and read the path · 1 = a read failed ·
#       2 = bad input, or the user cannot reach it (the step that stops it is named)
######################################################################
set -uo pipefail

TARGET="" WHO=""
while [[ $# -gt 0 ]]; do
  case "$1" in
    --path) TARGET="${2:-}"; shift 2 ;;
    --user) WHO="${2:-}"; shift 2 ;;
    --repo|--role|--skill) shift 2 ;;
    --help|-h)
      echo "path.access.get — can a user reach and read a path, step by step"
      echo "  usage:   rhx path.access.get --path <dir-or-file> --user <name>"
      echo "  example: rhx path.access.get --path ~/git --user ground"
      exit 0 ;;
    *) echo "✋ ConstraintError: unknown input '$1'" >&2; echo "   fix: rhx path.access.get --help" >&2; exit 2 ;;
  esac
done
[[ -n "$TARGET" && -n "$WHO" ]] || { echo "✋ ConstraintError: --path and --user are both required" >&2; echo "   fix: rhx path.access.get --help" >&2; exit 2; }
[[ -e "$TARGET" ]] || { echo "✋ ConstraintError: no such path: $TARGET" >&2; exit 2; }
getent passwd "$WHO" >/dev/null || { echo "✋ ConstraintError: no such user on this box: $WHO" >&2; exit 2; }

TARGET="$(realpath -e "$TARGET")" || { echo "💥 MalfunctionError: could not read the real path of $TARGET" >&2; exit 1; }
GROUPS_OF_WHO="$(id -nG "$WHO")" || { echo "💥 MalfunctionError: could not read the groups of $WHO" >&2; exit 1; }

# .what = may $WHO use bit (r|w|x) on a path? prints yes or no
# .why  = the kernel reads owner, then group, then other, and stops at the first that applies
may() {
  local bit="$1" p="$2" mode owner group idx
  read -r mode owner group < <(stat -c '%A %U %G' "$p")
  case "$bit" in r) idx=0 ;; w) idx=1 ;; x) idx=2 ;; esac
  local u="${mode:1:3}" g="${mode:4:3}" o="${mode:7:3}"
  if [[ "$owner" == "$WHO" ]]; then [[ "${u:idx:1}" =~ [rwxs] ]] && echo yes || echo no; return; fi
  if [[ " $GROUPS_OF_WHO " == *" $group "* ]]; then [[ "${g:idx:1}" =~ [rwxs] ]] && echo yes || echo no; return; fi
  [[ "${o:idx:1}" =~ [rwxt] ]] && echo yes || echo no
}

echo "🐢 far out"
echo ""
echo "🐚 path.access.get --path $TARGET --user $WHO"
echo "   ├─ groups of $WHO: $GROUPS_OF_WHO"
echo "   ├─ steps"

stopped=""
steps=()
p="$TARGET"
while :; do steps=("$p" "${steps[@]}"); [[ "$p" == / ]] && break; p="$(dirname "$p")"; done

for p in "${steps[@]}"; do
  read -r mode owner group < <(stat -c '%A %U %G' "$p")
  acl=""; [[ -n "$(getfacl -s -p "$p" 2>/dev/null)" ]] && acl=" (acl present, not judged)"
  if [[ "$p" == "$TARGET" && ! -d "$p" ]]; then
    verdict="read $(may r "$p")"
    [[ "$(may r "$p")" == yes ]] || stopped="${stopped:-$p (no read)}"
  else
    verdict="enter $(may x "$p")"
    [[ "$(may x "$p")" == yes ]] || stopped="${stopped:-$p (no enter)}"
    if [[ "$p" == "$TARGET" ]]; then
      verdict+=", list $(may r "$p")"
      [[ "$(may r "$p")" == yes ]] || stopped="${stopped:-$p (no list)}"
    fi
  fi
  echo "   │  ├─ $mode $owner:$group  $p  → $verdict$acl"
done
echo "   │"

if [[ -n "$stopped" ]]; then
  echo "   └─ ✋ $WHO cannot reach it: the first step that stops it is $stopped"
  exit 2
fi
echo "   └─ ✔ $WHO can reach and read it · write: $(may w "$TARGET")"
