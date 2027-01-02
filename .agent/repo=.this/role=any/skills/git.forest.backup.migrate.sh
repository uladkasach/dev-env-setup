#!/usr/bin/env bash
######################################################################
# .what = let go a grove that has no box: tag its newest of each subject `keep`, all else `migrate`
#
# usage:
#   rhx git.forest.backup.migrate --grove <slug>                  # plan
#   rhx git.forest.backup.migrate --grove <slug> --mode apply     # write the tags
#
# .why a grove with no box has no pass, no migrate, and no grant of its own to tag with, so the admin
#   tier does the one act for it, over its whole prefix (the bound and the old lane). the keepers are
#   the restore's own newest per subject, as the per-grove migrate derives them. then
#   rhx git.grove.backup.migration.verify --grove <slug> writes the same receipt, and
#   rhx git.forest.backup.migration.get reads the grove ✓ like any other
#
# guarantee:
#   - needs the admin tier's tag grant on that grove's prefix; a denied grant is ✋ exit 2, no tag half-named
#   - the apply refuses until the plan ran with the same --grove on the same day
#   - a tagged object is never overwritten; a keeper tagged other than `keep` is named, never `migrate`
#   - a rerun changes no tag
#   - exit 0 = done or none owed · 1 = a tag call faulted · 2 = constraint
######################################################################
set -uo pipefail

# .what = this command's own help
# .why a name of its own: the migrate skill sourced below declares `help` too, and the last one declared wins
forest_migrate_help() {
  echo "git.forest.backup.migrate — let go a grove with no box, from the admin tier"
  echo ""
  echo "usage:"
  echo "  rhx git.forest.backup.migrate --grove <slug> [--mode plan|apply]"
  echo ""
  echo "options:"
  echo "  --grove <slug>      the grove to let go (required)"
  echo "  --mode plan|apply   plan reads and writes naught (default); apply writes the tags, after a plan the same day"
  echo ""
  echo "example:"
  echo "  rhx git.forest.backup.migrate --grove grove-9 --mode plan"
}

REPO_ROOT="$(cd "$(dirname "$(realpath "${BASH_SOURCE[0]}")")/../../../.." && pwd)"
# shellcheck source=git.grove.backup.migrate.sh
source "$(dirname "$(realpath "${BASH_SOURCE[0]}")")/git.grove.backup.migrate.sh" || {
  echo "💥 MalfunctionError: could not load git.grove.backup.migrate.sh" >&2; exit 1; }

# .what = the day the plan ran for a grove: a stamp under the admin's agent dir
forest_plan_stamp_file() { printf '%s/forest-plan/%s.day' "$(grove_backup_state_dir)" "$1"; }

# .what = apply one work line for the admin form; sets the tag only where the object carries none
#   rc: 0 done or left · 3 denied · other = a fault
forest_one() {
  local kind="$1" key="$2" vid="$3" ttl="$4" tmp cur rc
  tmp="$(mktemp)" || return 1
  rc=0
  [[ "$kind" == version ]] && { grove_backup_s3_version_tag_get "$key" "$vid" "$tmp"; rc=$?; }
  [[ "$kind" != version ]] && { grove_backup_tag_get "$key" "$tmp"; rc=$?; }
  [[ "$rc" -eq 6 ]] && { rm -f "$tmp"; return 0; }
  [[ "$rc" -ne 0 ]] && { rm -f "$tmp"; return "$rc"; }
  cur="$(cat "$tmp")"; rm -f "$tmp"
  if [[ -n "$cur" ]]; then
    [[ "$kind" == keep && "$cur" != keep && "$cur" != frozen ]] && MIGRATE_CONFLICTS+=("$key · tagged $cur")
    return 0
  fi
  [[ "$kind" == version ]] && { grove_backup_s3_version_tag_set "$key" "$vid" "$ttl"; rc=$?; }
  [[ "$kind" != version ]] && { grove_backup_tag_set "$key" "$ttl"; rc=$?; }
  [[ "$rc" -eq 6 ]] && return 0
  [[ "$rc" -ne 0 ]] && return "$rc"
  MIGRATE_TAGGED=$((MIGRATE_TAGGED + 1))
}

forest_migrate_main() {
  local mode=plan slug="" scratch list versions work total keepers_n legacy_n versions_n kind key vid ttl rc declined=0 fault=0 stamp today line
  if [[ " $* " == *" help "* || " $* " == *" --help "* || " $* " == *" -h "* ]]; then forest_migrate_help; return 0; fi
  while [[ $# -gt 0 ]]; do
    [[ "$1" =~ ^--(mode|grove|skill|repo|role)$ && $# -lt 2 ]] && constraint "$1 needs a value" "see: rhx git.forest.backup.migrate --help"
    case "$1" in
      --mode) mode="${2:-}"; shift 2 ;;
      --grove) slug="${2:-}"; shift 2 ;;
      --skill|--repo|--role) shift 2 ;;
      --) shift ;;
      *) constraint "unknown argument '$1'" "see: rhx git.forest.backup.migrate --help" ;;
    esac
  done
  [[ "$mode" == plan || "$mode" == apply ]] || constraint "--mode takes plan or apply" "see: rhx git.forest.backup.migrate --help"
  [[ -n "$slug" ]] || constraint "--grove names the grove to let go" "list them: rhx git.forest.backup.migration.get"

  # the admin form names its grove by --grove: it needs the bucket and the credential, never the box's own name
  grove_backup_admin_seat_use
  grove_backup_reach_check no || constraint "${GROVE_BACKUP_CAUSE:-the backup is not reachable}" "${GROVE_BACKUP_FIX:-see the setup}"
  GROVE_BACKUP_GROVE="$slug"
  GROVE_BACKUP_TAG_SCOPE=grove-prefix
  scratch="$(mktemp -d)" && [[ -d "$scratch" ]] || malfunction "could not make a scratch dir" "check the disk and TMPDIR"
  trap "rm -rf '$scratch'" EXIT
  list="$scratch/list"; versions="$scratch/versions"; work="$scratch/work"

  grove_backup_s3_list_grove "$slug" "$list" || malfunction "could not list $slug" "${GROVE_BACKUP_AWS_ERR:-aws gave no words}"
  [[ -s "$list" ]] || constraint "no snapshot sits under grove=$slug/" "name a grove the bucket has: rhx git.forest.backup.migration.get"
  grove_backup_s3_versions_get "grove=$slug/" "$versions" || malfunction "could not read the versions of $slug" "${GROVE_BACKUP_AWS_ERR:-aws gave no words}"
  # no label ever landed on a grove with no box, so every snapshot reads legacy
  grove_backup_migrate_work_get "$list" "$versions" "$GROVE_BACKUP_ADMIN_MARKER" >"$work"
  total="$(wc -l <"$work" | tr -d ' ')"
  keepers_n="$(grep -c '^keep' "$work")"
  legacy_n="$(grep -c '^migrate' "$work")"
  versions_n="$(grep -c '^version' "$work")"

  echo "🗄️ git.forest.backup.migrate --grove $slug --mode $mode"
  echo "   ├─ keepers: $keepers_n (each subject's newest, tagged keep)"
  echo "   ├─ snapshots to let go: $legacy_n (tagged migrate)"
  echo "   ├─ old versions to let go: $versions_n (tagged migrate, by version id)"
  MIGRATE_HEADER_OPEN=1

  today="$(date -u +%Y-%m-%d)"
  stamp="$(forest_plan_stamp_file "$slug")"
  if [[ "$mode" == plan ]]; then
    { mkdir -p "$(dirname "$stamp")" && printf '%s\n' "$today" >"$stamp"; } 2>/dev/null \
      || malfunction "could not write the plan stamp $stamp" "check the disk and the permissions of $(dirname "$stamp")"
    echo "   └─ plan: $(grove_backup_plural "$total" "tag call") owed; acts on naught"
    [[ "$total" -gt 0 ]] && { echo ""; echo "🥥 write them: rhx git.forest.backup.migrate --grove $slug --mode apply"; }
    return 0
  fi

  [[ "$(cat "$stamp" 2>/dev/null)" == "$today" ]] || constraint "the apply follows a plan run today for $slug" \
    "read what it would do first: rhx git.forest.backup.migrate --grove $slug --mode plan"

  while IFS=$'\t' read -r kind key vid ttl; do
    forest_one "$kind" "$key" "$vid" "$ttl"; rc=$?
    [[ "$rc" -eq 3 ]] && { declined=1; break; }
    [[ "$rc" -ne 0 ]] && { fault=1; break; }
  done <"$work"

  [[ "$declined" -eq 1 ]] && constraint "the admin tier's grant does not let it tag $slug" \
    "$MIGRATE_TAGGED tags landed before the denial" "the grant is infra's: s3:PutObjectTagging and s3:PutObjectVersionTagging on grove=$slug/"
  [[ "$fault" -eq 1 ]] && malfunction "a tag call faulted: ${GROVE_BACKUP_AWS_ERR:-aws gave no words}" \
    "$MIGRATE_TAGGED tags landed; rerun, which tags only what is left"
  if [[ "${#MIGRATE_CONFLICTS[@]}" -gt 0 ]]; then
    # each conflict is a line of the refusal itself, `├─` but the last, which is the fix
    constraint "$(grove_backup_plural "${#MIGRATE_CONFLICTS[@]}" keeper) with a tag other than keep, left as $([[ "${#MIGRATE_CONFLICTS[@]}" -eq 1 ]] && echo it is || echo they are)" \
      "${MIGRATE_CONFLICTS[@]}" \
      "a keeper is never tagged migrate; read $([[ "${#MIGRATE_CONFLICTS[@]}" -eq 1 ]] && echo the key || echo the keys) named above"
  fi
  echo "   └─ tagged $(grove_backup_plural "$MIGRATE_TAGGED" object) of $total owed at the plan ($(( total - MIGRATE_TAGGED )) already tagged)"
  echo ""
  echo "🥥 prove it: rhx git.grove.backup.migration.verify --grove $slug"
}

# run only when executed — a play sources this file and calls forest_migrate_main itself
if [[ "${BASH_SOURCE[0]}" == "$0" ]]; then
  forest_migrate_main "$@"
  exit $?
fi
