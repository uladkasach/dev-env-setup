#!/usr/bin/env bash
######################################################################
# .what = the admin tier's thaw and head read of one archived backup object, as a skill
#
# usage:
#   rhx git.grove.backup.thaw --grove <slug> --key <key>                       ask s3 to thaw the object
#   rhx git.grove.backup.thaw --grove <slug> --key <key> --version-id <vid>    thaw one version of it
#   rhx git.grove.backup.thaw --grove <slug> --key <key> [--version-id <vid>] --read
#                                                                              read its head; ask for no thaw
#
# .why a grove's box is locked out of an archived object past its 90-day reach, and a human at the
#   admin tier thaws it. the three fix-texts that name this act (the restore's past-90-day refusal, the
#   migrate's archived-keeper refusal, the recover's thaw-denied refusal) point here, so no human is
#   handed a raw `aws` call. the request is the one the migrate plan composes: 7 days, Standard tier
#
# guarantee:
#   - the key must sit under grove=<slug>/ (the grove's whole prefix, as the admin form of the migrate)
#   - `--read` writes no object; a thaw writes one request, which s3 then runs for 12-48h
#   - exit 0 = the thaw is asked, under way, or done (or the head read) · 2 = a refusal, with its fix
#   - exit 1 = a call faulted
######################################################################
set -uo pipefail

help() {
  echo "git.grove.backup.thaw — ask s3 to thaw one archived backup object, at the admin tier"
  echo ""
  echo "usage:"
  echo "  rhx git.grove.backup.thaw --grove <slug> --key <key> [--version-id <vid>]"
  echo "  rhx git.grove.backup.thaw --grove <slug> --key <key> [--version-id <vid>] --read    read its head, ask for no thaw"
  echo ""
  echo "example:"
  echo "  rhx git.grove.backup.thaw --grove grove-1 --key 'grove=grove-1/bound=inside/user=<seat>/org=<org>/repo=<repo>/tree=<tree>/date=2026-11-02.tar.gz'"
}

REPO_ROOT="$(cd "$(dirname "$(realpath "${BASH_SOURCE[0]}")")/../../../.." && pwd)"
# shellcheck source=../../../../src/grove.provision/5.devtools/5.27.backup/grove.backup.sh
source "$REPO_ROOT/src/grove.provision/5.devtools/5.27.backup/grove.backup.sh" || {
  echo "💥 MalfunctionError: could not load grove.backup.sh under $REPO_ROOT" >&2; exit 1; }
# shellcheck source=grove.backup.s3.versions.sh
source "$(dirname "$(realpath "${BASH_SOURCE[0]}")")/grove.backup.s3.versions.sh" || {
  echo "💥 MalfunctionError: could not load grove.backup.s3.versions.sh" >&2; exit 1; }

# a refusal after the header drew its `├─` lines closes that tree: it is the last `└─` of it, and its
#   own lines hang one level in. before the header, it stands alone at column 0
THAW_HEADER_OPEN=0

constraint() {
  local line glyph left lead="" pad="   "
  [[ "$THAW_HEADER_OPEN" -eq 1 ]] && { lead="   └─ "; pad="      "; }
  echo "${lead}✋ ConstraintError: $1" >&2
  shift
  left="$#"
  for line in "$@"; do left=$((left - 1)); glyph="├─"; [[ "$left" -eq 0 ]] && glyph="└─"; echo "$pad$glyph $line" >&2; done
  exit 2
}

malfunction() {
  local line glyph left lead="" pad="   "
  [[ "$THAW_HEADER_OPEN" -eq 1 ]] && { lead="   └─ "; pad="      "; }
  echo "${lead}💥 MalfunctionError: $1" >&2
  shift
  left="$#"
  for line in "$@"; do left=$((left - 1)); glyph="├─"; [[ "$left" -eq 0 ]] && glyph="└─"; echo "$pad$glyph $line" >&2; done
  exit 1
}

thaw_main() {
  local grove="" key="" vid="" read_only=0 head rc sha class restore
  if [[ " $* " == *" help "* || " $* " == *" --help "* || " $* " == *" -h "* ]]; then help; return 0; fi
  while [[ $# -gt 0 ]]; do
    [[ "$1" =~ ^--(grove|key|version-id|skill|repo|role)$ && $# -lt 2 ]] && constraint "$1 needs a value" "see: rhx git.grove.backup.thaw --help"
    case "$1" in
      --grove) grove="$2"; shift 2 ;;
      --key) key="$2"; shift 2 ;;
      --version-id) vid="$2"; shift 2 ;;
      --read) read_only=1; shift ;;
      --skill|--repo|--role) shift 2 ;;
      --) shift ;;
      *) constraint "unknown argument '$1'" "see: rhx git.grove.backup.thaw --help" ;;
    esac
  done
  [[ -n "$grove" ]] || constraint "--grove names the grove" "see: rhx git.grove.backup.thaw --help"
  [[ -n "$key" ]] || constraint "--key names the object" "see: rhx git.grove.backup.thaw --help"
  [[ "$grove" =~ $GROVE_BACKUP_SLUG_PATTERN ]] || constraint "'$grove' is no grove slug" "see: rhx git.tree.backup.get --list"
  [[ "$key" == "grove=$grove/"* && "$key" != *..* && ! "$key" =~ [[:cntrl:]] ]] \
    || constraint "the key sits outside grove=$grove/" "name an object of this grove; read the keys: rhx git.tree.backup.get --from $grove --list"

  grove_backup_admin_seat_use
  grove_backup_reach_check no || constraint "${GROVE_BACKUP_CAUSE:-the backup is not reachable}" "${GROVE_BACKUP_FIX:-see the setup}"
  GROVE_BACKUP_GROVE="$grove"

  echo "🔭 git.grove.backup.thaw"
  THAW_HEADER_OPEN=1
  echo "   ├─ grove: $grove"
  echo "   ├─ key: $key"
  [[ -n "$vid" ]] && echo "   ├─ version: $vid"

  head="$(mktemp)" || malfunction "could not make a temp file" "check the disk and TMPDIR"
  trap "rm -f '$head'" EXIT
  if [[ -n "$vid" ]]; then grove_backup_s3_version_head_get "$key" "$vid" "$head"; else grove_backup_s3_head "$key" "$head"; fi
  rc=$?
  [[ "$rc" -eq 3 ]] && constraint "this seat may not read the object" "the admin seat needs s3:GetObject on this grove's prefix"
  [[ "$rc" -eq 6 ]] && constraint "the bucket has no such object" "read the keys: rhx git.tree.backup.get --from $grove --list"
  [[ "$rc" -ne 0 ]] && malfunction "the head read faulted: ${GROVE_BACKUP_AWS_ERR:-aws gave no words}" "rerun it"
  IFS=$'\t' read -r sha class restore <"$head"
  echo "   ├─ sha256: ${sha:-None}"
  echo "   ├─ class: ${class:-None}"
  echo "   ├─ restore: ${restore:-None}"

  if [[ "$read_only" -eq 1 ]]; then
    echo "   └─ read only: no thaw was asked"
    return 0
  fi
  if ! grove_backup_class_needs_thaw "${class:-STANDARD}"; then
    echo "   └─ ✓ the object is not archived: no thaw is needed"
    return 0
  fi
  if [[ "$restore" == *'request="false"'* ]]; then
    echo "   └─ ✓ the thaw is done: the object reads now"
    return 0
  fi
  if [[ "$restore" == *'request="true"'* ]]; then
    echo "   └─ 🌙 a thaw is under way, eta 12–48h from its request"
    return 0
  fi

  if [[ -n "$vid" ]]; then grove_backup_s3_version_thaw "$key" "$vid"; else grove_backup_s3_thaw "$key"; fi
  rc=$?
  [[ "$rc" -eq 3 ]] && constraint "this seat may not thaw the object" "the admin seat needs s3:RestoreObject on this grove's prefix"
  if [[ "$rc" -ne 0 && "${GROVE_BACKUP_AWS_ERR:-}" != *RestoreAlreadyInProgress* ]]; then
    malfunction "the thaw request failed: ${GROVE_BACKUP_AWS_ERR:-aws gave no words}" "rerun it"
  fi
  echo "   └─ 🌙 thaw requested, eta 12–48h; then rerun the command that named it"
}

# run only when executed — a play sources this file and calls thaw_main itself
if [[ "${BASH_SOURCE[0]}" == "$0" ]]; then
  thaw_main "$@"
  exit $?
fi
