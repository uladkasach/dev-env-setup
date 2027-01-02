#!/usr/bin/env bash
######################################################################
# .what = read every grove's migration receipt: a table, and the one line infra's gate reads
#
# usage:
#   rhx git.forest.backup.migration.get
#
# .why infra turns its one-time rules on only once every grove is proven. each grove puts a receipt
#   at grove=<slug>/bound=inside/.proof/migration.json; this read lists every grove's prefix, reads each
#   receipt, and says which groves are ✓ and which are not, and why
#
# guarantee:
#   - read-only; needs the admin tier's read of the whole bucket
#   - a grove is ✓ when its receipt carries four zeros and its bound has not moved past 1% since
#   - exit 0 = every grove ✓ · 2 = a grove is not, or the seat cannot read the bucket
######################################################################
set -uo pipefail

help() {
  echo "git.forest.backup.migration.get — every grove's migration proof, in one table"
  echo ""
  echo "usage:"
  echo "  rhx git.forest.backup.migration.get"
  echo ""
  echo "example:"
  echo "  rhx git.forest.backup.migration.get"
  echo ""
  echo "a grove's proof is: rhx git.grove.backup.migration.verify (on the grove)"
  echo "a grove with no box is let go from here: rhx git.forest.backup.migrate --grove <slug>"
}

REPO_ROOT="$(cd "$(dirname "$(realpath "${BASH_SOURCE[0]}")")/../../../.." && pwd)"
# shellcheck source=../../../../src/grove.provision/5.devtools/5.27.backup/grove.backup.sh
source "$REPO_ROOT/src/grove.provision/5.devtools/5.27.backup/grove.backup.sh" || {
  echo "💥 MalfunctionError: could not load grove.backup.sh under $REPO_ROOT" >&2; exit 1; }

# a refusal after the table began closes that tree: it is the last `└─` of it, and its own lines hang
#   one level in. before the table, it stands alone at column 0
FOREST_HEADER_OPEN=0

constraint() {
  local lead="" pad="   " line glyph
  [[ "$FOREST_HEADER_OPEN" -eq 1 ]] && { lead="   └─ "; pad="      "; }
  echo "${lead}✋ ConstraintError: $1" >&2
  shift
  local left="$#"
  for line in "$@"; do left=$((left - 1)); glyph="├─"; [[ "$left" -eq 0 ]] && glyph="└─"; echo "$pad$glyph $line" >&2; done
  exit 2
}

malfunction() {
  local lead="" pad="   " line glyph
  [[ "$FOREST_HEADER_OPEN" -eq 1 ]] && { lead="   └─ "; pad="      "; }
  echo "${lead}💥 MalfunctionError: $1" >&2
  shift
  local left="$#"
  for line in "$@"; do left=$((left - 1)); glyph="├─"; [[ "$left" -eq 0 ]] && glyph="└─"; echo "$pad$glyph $line" >&2; done
  exit 1
}

# .what = one grove's verdict from its receipt (or `-` for none) and the bound's object count now
#   usage: grove_backup_migration_verdict_get <receipt file | -> <objects now>   → "ok|bad<TAB>reason"
grove_backup_migration_verdict_get() {
  local receipt="$1" now="$2" sum then drift
  [[ "$receipt" == - || ! -s "$receipt" ]] && { printf 'bad\tno receipt\n'; return 0; }
  sum="$(jq -r '.counts | [.[]] | add' "$receipt" 2>/dev/null)" || { printf 'bad\tan unreadable receipt\n'; return 0; }
  [[ "$sum" =~ ^[0-9]+$ ]] || { printf 'bad\tan unreadable receipt\n'; return 0; }
  [[ "$sum" -gt 0 ]] && { printf 'bad\ta count above zero: %s\n' "$(jq -r '.counts | to_entries | [.[] | select(.value > 0) | "\(.key) \(.value)"] | join(", ")' "$receipt")"; return 0; }
  then="$(jq -r '.bound_objects' "$receipt")"
  [[ "$then" =~ ^[0-9]+$ ]] || { printf 'bad\tan unreadable receipt\n'; return 0; }
  # the bound moved past 1% since: a migrate or a pass ran after the proof
  drift=$(( now > then ? now - then : then - now ))
  if [[ $(( drift * 100 )) -gt "$then" ]]; then printf 'bad\ta stale receipt: %s objects then, %s now\n' "$then" "$now"; return 0; fi
  printf 'ok\t%s objects, proven %s\n' "$now" "$(jq -r '.stamp' "$receipt")"
}

forest_main() {
  local scratch prefixes slug receipt list now verdict kind reason key rc bad=0 total=0
  if [[ " $* " == *" help "* || " $* " == *" --help "* || " $* " == *" -h "* ]]; then help; return 0; fi
  while [[ $# -gt 0 ]]; do
    case "$1" in
      --skill|--repo|--role) shift 2 ;;
      --) shift ;;
      *) constraint "unknown argument '$1'" "see: rhx git.forest.backup.migration.get --help" ;;
    esac
  done

  # the forest read spans every grove: it needs the bucket and the credential, never one grove's name
  grove_backup_admin_seat_use
  grove_backup_reach_check no || constraint "${GROVE_BACKUP_CAUSE:-the backup is not reachable}" "${GROVE_BACKUP_FIX:-see the setup}"
  scratch="$(mktemp -d)" && [[ -d "$scratch" ]] || malfunction "could not make a scratch dir" "check the disk and TMPDIR"
  trap "rm -rf '$scratch'" EXIT
  prefixes="$scratch/prefixes"
  grove_backup_s3_prefixes "$prefixes"; rc=$?
  # a denied grant is the caller's to fix; any other fault is the system's, and a rerun may clear it
  [[ "$rc" -eq 0 ]] || { [[ "$rc" -eq 3 ]] && constraint "this seat cannot list the bucket's groves: ${GROVE_BACKUP_AWS_ERR:-aws gave no words}" \
    "the whole-bucket read is the admin tier's: s3:ListBucket on the bucket"; }
  [[ "$rc" -eq 0 ]] || malfunction "the bucket's groves could not be listed: ${GROVE_BACKUP_AWS_ERR:-aws gave no words}" \
    "rerun the read; a fault that stays is the bucket's or the network's"

  echo "🔭 git.forest.backup.migration.get"
  FOREST_HEADER_OPEN=1
  while IFS= read -r slug; do
    slug="${slug#grove=}"; slug="${slug%/}"
    [[ -n "$slug" ]] || continue
    total=$((total + 1))
    receipt="$scratch/receipt.$total"
    grove_backup_s3_get "grove=$slug/$GROVE_BACKUP_BOUND_INSIDE/.proof/migration.json" "$receipt"; rc=$?
    [[ "$rc" -eq 6 ]] && receipt=-
    [[ "$rc" -ne 0 && "$rc" -ne 6 ]] && { bad=$((bad + 1)); echo "   ├─ ✗ $slug · the receipt could not be read: ${GROVE_BACKUP_AWS_ERR:-aws gave no words}"; continue; }
    list="$scratch/list.$total"
    grove_backup_s3_list_grove "$slug" "$list" || malfunction "could not list $slug" "${GROVE_BACKUP_AWS_ERR:-aws gave no words}"
    now="$(grove_backup_bound_snapshot_count_get "$list")"
    verdict="$(grove_backup_migration_verdict_get "$receipt" "$now")"
    IFS=$'\t' read -r kind reason <<<"$verdict"
    [[ "$kind" == ok ]] && { echo "   ├─ ✓ $slug · $reason"; continue; }
    bad=$((bad + 1))
    echo "   ├─ ✗ $slug · $reason"
    [[ "$reason" == "no receipt" ]] && echo "   │  └─ on the grove: rhx git.grove.backup.migration.verify · no box: rhx git.forest.backup.migrate --grove $slug"
  done <"$prefixes"

  if [[ "$bad" -eq 0 && "$total" -gt 0 ]]; then
    echo "   └─ ✓ ready: every grove proven ($(grove_backup_plural "$total" grove))"
    return 0
  fi
  if [[ "$total" -eq 0 ]]; then
    { echo "   └─ ✋ not ready: no grove has a backup in this bucket, so there is none to prove"
      echo "      └─ see that it is the bucket you meant: cat $(grove_backup_bucket_file)"; } >&2
    return 2
  fi
  echo "   └─ ✋ not ready: infra's rules must stay off until every grove is ✓ ($bad of $total not proven)" >&2
  return 2
}

# run only when executed — a play sources this file and calls forest_main itself
if [[ "${BASH_SOURCE[0]}" == "$0" ]]; then
  forest_main "$@"
  exit $?
fi
