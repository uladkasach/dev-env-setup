#!/usr/bin/env bash
######################################################################
# .what = prove this grove migrated: four counts, each at zero, and a receipt the forest reads
#
# usage:
#   rhx git.grove.backup.migration.verify
#
# .why infra's one-time rules turn on only after every grove is proven. the proof reads, never writes a tag:
#   - legacy non-keepers without migrate: a legacy snapshot that is no keeper and carries no `migrate`
#     (a `day`, `week`, or `month` a pass wrote over legacy counts too)
#   - old versions without migrate: a noncurrent version under a live key, no `migrate` on it
#   - keepers in the old lane: a keeper whose key sits outside the bound
#   - keepers with a bad head: a keeper with no sha256 metadata, or no bytes
#   it then lays one tree and one home dir aside through the restore (which checks each archive whole; a
#   keeper in deep archive makes the restore ask for a thaw, so the proof reads ✗ until it lands), and puts its
#   receipt at grove=<slug>/bound=inside/.proof/migration.json, untagged: no snapshot, so no rule reads it
#
# guarantee:
#   - runs on this box's own grove; the receipt is its one write
#   - exit 0 = every count at zero · 2 = a count above zero, or the grove is not reachable
#   - exit 1 = a read faulted
######################################################################
set -uo pipefail

# .what = this command's own help
# .why a name of its own: the migrate skill sourced below declares `help` too, and the last one declared wins
verify_help() {
  echo "git.grove.backup.migration.verify — prove this grove migrated, and write the receipt the forest reads"
  echo ""
  echo "usage:"
  echo "  rhx git.grove.backup.migration.verify"
  echo "  rhx git.grove.backup.migration.verify --grove <slug>   the admin form, for a grove with no box"
  echo ""
  echo "example:"
  echo "  rhx git.grove.backup.migration.verify"
  echo ""
  echo "it runs for tens of minutes on a large grove; run it detached on the grove:"
  echo "  rhx git.grove.send --repo .this --role any <grove> --detach --log '\$HOME/grove.backup.migration-ready.log' --what 'rhx git.grove.backup.migration.verify'"
}

REPO_ROOT="$(cd "$(dirname "$(realpath "${BASH_SOURCE[0]}")")/../../../.." && pwd)"
# shellcheck source=../../../../src/grove.provision/5.devtools/5.27.backup/grove.backup.sh
source "$REPO_ROOT/src/grove.provision/5.devtools/5.27.backup/grove.backup.sh" || {
  echo "💥 MalfunctionError: could not load grove.backup.sh under $REPO_ROOT" >&2; exit 1; }
# shellcheck source=grove.backup.s3.versions.sh
source "$(dirname "$(realpath "${BASH_SOURCE[0]}")")/grove.backup.s3.versions.sh" || {
  echo "💥 MalfunctionError: could not load grove.backup.s3.versions.sh" >&2; exit 1; }
# shellcheck source=git.grove.backup.migrate.sh
source "$(dirname "$(realpath "${BASH_SOURCE[0]}")")/git.grove.backup.migrate.sh" || {
  echo "💥 MalfunctionError: could not load git.grove.backup.migrate.sh" >&2; exit 1; }

# a refusal after the header drew its `├─` lines closes that tree: it is the last `└─` of it, and its
#   own lines hang one level in. before the header, it stands alone at column 0
VERIFY_HEADER_OPEN=0

verify_constraint() {
  local lead="" pad="   " line glyph
  [[ "$VERIFY_HEADER_OPEN" -eq 1 ]] && { lead="   └─ "; pad="      "; }
  echo "${lead}✋ ConstraintError: $1" >&2
  shift
  local left="$#"
  for line in "$@"; do left=$((left - 1)); glyph="├─"; [[ "$left" -eq 0 ]] && glyph="└─"; echo "$pad$glyph $line" >&2; done
  exit 2
}

verify_malfunction() {
  local lead="" pad="   " line glyph
  [[ "$VERIFY_HEADER_OPEN" -eq 1 ]] && { lead="   └─ "; pad="      "; }
  echo "${lead}💥 MalfunctionError: $1" >&2
  shift
  local left="$#"
  for line in "$@"; do left=$((left - 1)); glyph="├─"; [[ "$left" -eq 0 ]] && glyph="└─"; echo "$pad$glyph $line" >&2; done
  exit 1
}

######################################################################
# the transformers
######################################################################

# .what = the receipt's json, from the four counts and the bound's object count
#   usage: grove_backup_migration_receipt_get <stamp> <legacy> <versions> <lane> <head> <objects> <lay refused>
# .why the laid-aside proof is a count too: the forest read sums the counts, so a refused lay (or a keeper
#   that awaits a thaw) never reads ✓
grove_backup_migration_receipt_get() {
  jq -nc --arg stamp "$1" --argjson l "$2" --argjson v "$3" --argjson n "$4" --argjson h "$5" --argjson o "$6" --argjson a "$7" \
    '{stamp: $stamp, counts: {legacy_without_migrate: $l, old_versions_without_migrate: $v, keepers_in_old_lane: $n, keepers_bad_head: $h, lay_refused: $a}, bound_objects: $o}'
}

# .what = a keeper's head is whole: the sha256 metadata is present, and the object carries bytes
#   usage: grove_backup_migration_head_is_whole <head file> <size>
grove_backup_migration_head_is_whole() {
  local sha
  sha="$(cut -f1 "$1" 2>/dev/null | head -n 1)"
  [[ -n "$sha" && "$sha" != None && "$2" =~ ^[0-9]+$ && "$2" -gt 0 ]]
}

# .what = the restore, as the proof runs it: this repo's own skill, with the argv it is given
#   usage: grove_backup_migration_restore_run <restore args>
# .why a seam: a play swaps only the restore's act, so the real line composition below reads its rc and words
grove_backup_migration_restore_run() {
  "$(dirname "$(realpath "${BASH_SOURCE[0]}")")/git.tree.backup.restore.sh" "$@"
}

# .what = the laid-aside check: restore one tree and one home dir into a scratch dir (the restore checks each sha)
#   usage: grove_backup_migration_aside_check <keepers file> <scratch dir>   → one line per lay: "ok|fail|none<TAB>what"
# .why a seam: a play swaps it. the argv a lay uses is the scratch lay a human runs
grove_backup_migration_aside_check() {
  local keepers="$1" scratch="$2" key org repo tree home rc
  key="$(grep -m1 -E '/org=[^/]+/repo=[^/]+/tree=[^/]+/' "$keepers" || true)"
  [[ -z "$key" ]] && printf 'none\ta tree\n'
  if [[ -n "$key" ]]; then
    org="$(grove_backup_unit_field "$key" org)"; repo="$(grove_backup_unit_field "$key" repo)"; tree="$(grove_backup_unit_field "$key" tree)"
    # the tree's dir is left unmade: a tree lays into --into only where naught is, so a made dir would be refused
    GROVE_BACKUP_RESTORE_SEAT="$(grove_backup_unit_field "$key" user)" grove_backup_migration_restore_run --from "$GROVE_BACKUP_GROVE" --of "$org/$repo" --tree "$tree" --into "$scratch/tree" >"$scratch/tree.out" 2>"$scratch/tree.err"
    rc=$?
    grove_backup_migration_aside_line_get "tree $org/$repo/$tree" "$rc" "$scratch/tree.out" "$scratch/tree.err"
  fi
  key="$(grep -m1 -E '/home=[^/]+/' "$keepers" || true)"
  if [[ -z "$key" ]]; then printf 'none\ta home\n'; return 0; fi
  home="$(grove_backup_unit_field "$key" home)"
  mkdir -p "$scratch/home"
  GROVE_BACKUP_RESTORE_SEAT="$(grove_backup_unit_field "$key" user)" grove_backup_migration_restore_run --from "$GROVE_BACKUP_GROVE" --home "$home" --into "$scratch/home" >"$scratch/home.out" 2>"$scratch/home.err"
  rc=$?
  grove_backup_migration_aside_line_get "home $home" "$rc" "$scratch/home.out" "$scratch/home.err"
}

# .what = the line of one lay: ok, or fail with the first fault the restore named
#   usage: grove_backup_migration_aside_line_get <what> <restore rc> <stdout file> <stderr file>
grove_backup_migration_aside_line_get() {
  local why
  [[ "$2" -eq 0 ]] && { printf 'ok\t%s\n' "$1"; return 0; }
  # rc 3 is the restore's thaw: the keeper is archived, a thaw is asked for, and the lay waits on it
  [[ "$2" -eq 3 ]] && { printf 'fail\t%s · the keeper is in deep archive: a thaw is requested, rerun the proof once it lands\n' "$1"; return 0; }
  why="$(cat "$3" "$4" | grep -m 1 -E 'ConstraintError|MalfunctionError' || true)"
  printf 'fail\t%s · %s\n' "$1" "${why:-the restore named no cause}"
}

######################################################################
# the run
######################################################################
prove_main() {
  local scratch list versions keepers marker key lastmod class vid kind latest size tag head legacy_n=0 versions_n=0 lane_n=0 head_n=0 objects stamp receipt sha bad=() aside rc
  if [[ " $* " == *" help "* || " $* " == *" --help "* || " $* " == *" -h "* ]]; then verify_help; return 0; fi
  local admin_grove="" need_name
  while [[ $# -gt 0 ]]; do
    [[ "$1" == --grove && $# -lt 2 ]] && verify_constraint "--grove needs a value" "see: rhx git.grove.backup.migration.verify --help"
    case "$1" in
      --grove) admin_grove="$2"; shift 2 ;;
      --skill|--repo|--role) shift 2 ;;
      --) shift ;;
      *) verify_constraint "unknown argument '$1'" "see: rhx git.grove.backup.migration.verify --help" ;;
    esac
  done

  # a box reads its own grove, so it needs its declared name; the admin form names its grove by --grove
  need_name=yes
  [[ -n "$admin_grove" ]] && { need_name=no; grove_backup_admin_seat_use; }
  grove_backup_reach_check "$need_name" || verify_constraint "${GROVE_BACKUP_CAUSE:-the backup is not reachable}" "${GROVE_BACKUP_FIX:-see the setup}"
  scratch="$(mktemp -d)" && [[ -d "$scratch" ]] || verify_malfunction "could not make a scratch dir" "check the disk and TMPDIR"
  trap "rm -rf '$scratch'" EXIT
  list="$scratch/list"; versions="$scratch/versions"; keepers="$scratch/keepers"
  marker=""
  [[ -z "$admin_grove" ]] && marker="$(grove_backup_retention_marker_get)"
  if [[ -n "$admin_grove" ]]; then
    # the admin form, for a grove with no box: its whole prefix is in scope, and no label ever landed, so every snapshot reads legacy
    GROVE_BACKUP_GROVE="$admin_grove"
    GROVE_BACKUP_TAG_SCOPE=grove-prefix
    marker="$GROVE_BACKUP_ADMIN_MARKER"
  fi
  [[ -n "$marker" ]] || verify_constraint "the tag grant comes first: no label has landed on this grove" "a grove that was never labeled has migrated naught"

  grove_backup_s3_list_grove "$GROVE_BACKUP_GROVE" "$list" || verify_malfunction "could not list this grove" "${GROVE_BACKUP_AWS_ERR:-aws gave no words}"
  grove_backup_s3_versions_get "grove=$GROVE_BACKUP_GROVE/$([[ -n "$admin_grove" ]] || echo "$GROVE_BACKUP_BOUND_INSIDE/")" "$versions" \
    || verify_malfunction "could not read the versions of this grove's bound" "${GROVE_BACKUP_AWS_ERR:-aws gave no words}"
  grove_backup_migrate_keepers_get "$list" | LC_ALL=C sort -u >"$keepers"

  echo "🔭 git.grove.backup.migration.verify"
  echo "   ├─ grove: $GROVE_BACKUP_GROVE"
  VERIFY_HEADER_OPEN=1

  # the legacy non-keepers, and the keepers: a tag read per object
  objects=0
  while IFS=$'\t' read -r key lastmod class _; do
    grove_backup_key_is_snapshot "$key" || continue
    # the receipt counts the bound's snapshots alone, the one count the forest read repeats
    if grove_backup_key_is_in_bound "$key"; then
      objects=$((objects + 1))
      (( objects % 1000 == 0 )) && echo "   │  … $objects objects read"
    fi
    grove_backup_migrate_key_in_scope "$key" || continue
    if grep -qxF -- "$key" "$keepers"; then continue; fi
    grove_backup_snapshot_is_legacy "" "$lastmod" "$marker" || continue
    tag="$(mktemp "$scratch/t.XXXXXX")"
    grove_backup_tag_get "$key" "$tag"; rc=$?
    [[ "$rc" -eq 6 ]] && continue
    [[ "$rc" -ne 0 ]] && verify_malfunction "a tag read faulted: ${GROVE_BACKUP_AWS_ERR:-aws gave no words}" "rerun the proof"
    [[ "$(cat "$tag")" == migrate ]] || { legacy_n=$((legacy_n + 1)); bad+=("legacy · $key · tagged $(cat "$tag" | grep . || echo none)"); }
  done <"$list"

  # the old versions: noncurrent, under a key that has a current version
  grove_backup_versions_current_keys_get "$versions" | LC_ALL=C sort -u >"$scratch/cur"
  while IFS=$'\t' read -r key vid kind latest lastmod size class; do
    [[ "$kind" == version && "$latest" == false ]] || continue
    grep -qxF -- "$key" "$scratch/cur" || continue
    grove_backup_key_is_snapshot "$key" && grove_backup_migrate_key_in_scope "$key" || continue
    tag="$(mktemp "$scratch/t.XXXXXX")"
    grove_backup_s3_version_tag_get "$key" "$vid" "$tag"; rc=$?
    [[ "$rc" -ne 0 ]] && verify_malfunction "a version tag read faulted: ${GROVE_BACKUP_AWS_ERR:-aws gave no words}" "rerun the proof"
    [[ "$(cat "$tag")" == migrate ]] || { versions_n=$((versions_n + 1)); bad+=("version · $key · $vid"); }
  done <"$versions"

  # the keepers: in the old lane, or with a bad head
  while IFS= read -r key; do
    # the lane is the bound, whatever the caller's tag scope: the admin form's scope reaches the whole prefix, and it must never hide a keeper left in the old lane
    if ! grove_backup_key_is_in_bound "$key"; then lane_n=$((lane_n + 1)); bad+=("old lane · $key"); continue; fi
    size="$(grove_backup_version_current_size_get "$key" "$versions")"
    head="$(mktemp "$scratch/h.XXXXXX")"
    grove_backup_s3_head "$key" "$head"; rc=$?
    [[ "$rc" -eq 6 ]] && continue
    [[ "$rc" -ne 0 ]] && verify_malfunction "a head read faulted: ${GROVE_BACKUP_AWS_ERR:-aws gave no words}" "rerun the proof"
    grove_backup_migration_head_is_whole "$head" "${size:-0}" || { head_n=$((head_n + 1)); bad+=("bad head · $key"); }
  done <"$keepers"

  echo "   ├─ legacy non-keepers without migrate: $legacy_n"
  echo "   ├─ old versions without migrate: $versions_n"
  echo "   ├─ keepers in the old lane: $lane_n"
  echo "   ├─ keepers with a bad head: $head_n"

  # one tree and one home dir, laid aside
  aside="$(grove_backup_migration_aside_check "$keepers" "$scratch")"
  local aside_bad=0 aside_thaw=0 line
  while IFS=$'\t' read -r kind key; do
    case "$kind" in
      ok) echo "   ├─ laid aside whole: $key" ;;
      none) echo "   ├─ 🌙 laid aside: $key — none in this grove to lay" ;;
      # a lay's line carries its own cause (` · <cause>`); only a bare lay earns the plain refusal
      *)
        aside_bad=$((aside_bad + 1)); [[ "$key" == *" · "* ]] || key="$key · the restore refused"
        if [[ "$key" == *"a thaw is requested"* ]]; then aside_thaw=$((aside_thaw + 1)); fi
        echo "   ├─ ✗ laid aside: $key" ;;
    esac
  done <<<"$aside"

  # the receipt: untagged, in the bound's dot prefix; no snapshot reads it
  stamp="$(date -u +%Y-%m-%dT%H:%M:%SZ)"
  receipt="$scratch/migration.json"
  grove_backup_migration_receipt_get "$stamp" "$legacy_n" "$versions_n" "$lane_n" "$head_n" "$objects" "$aside_bad" >"$receipt" || verify_malfunction "could not make the receipt" "check jq"
  sha="$(sha256sum "$receipt" | cut -d' ' -f1)"
  grove_backup_s3_put "$receipt" "grove=$GROVE_BACKUP_GROVE/$GROVE_BACKUP_BOUND_INSIDE/.proof/migration.json" "$sha"; rc=$?
  [[ "$rc" -eq 3 ]] && verify_malfunction "could not put the receipt: ${GROVE_BACKUP_AWS_ERR:-aws gave no words}" "the grove's own put grant covers its bound's dot prefix"
  [[ "$rc" -ne 0 ]] && verify_malfunction "could not put the receipt: ${GROVE_BACKUP_AWS_ERR:-aws gave no words}" "once it answers, run the proof again"
  echo "   ├─ receipt: $GROVE_BACKUP_BOUND_INSIDE/.proof/migration.json ($objects objects in the bound)"

  if [[ $((legacy_n + versions_n + lane_n + head_n + aside_bad)) -gt 0 ]]; then
    shown=("${bad[@]:0:20}")
    [[ "${#bad[@]}" -gt 20 ]] && shown+=("… $(( ${#bad[@]} - 20 )) more")
    for i in "${!shown[@]}"; do
      glyph="├─"; [[ "$i" -eq $(( ${#shown[@]} - 1 )) ]] && glyph="└─"
      echo "   │  $glyph ${shown[$i]}" >&2
    done
    # every count at zero: the lay-aside alone failed, and a migrate rerun acts on naught
    if [[ $((legacy_n + versions_n + lane_n + head_n)) -eq 0 ]]; then
      if [[ "$aside_thaw" -eq "$aside_bad" ]]; then
        verify_constraint "this grove is not migrated" "a thaw is requested: rerun the proof once the thaw lands"
      fi
      verify_constraint "this grove is not migrated" "a lay was refused: read the cause above, fix it, rerun the proof"
    fi
    # a line for each count above zero, and none for the rest. a grove with no box is let go from the admin's seat
    local again="rhx git.grove.backup.migrate --mode apply" moved="a pass moves them in"
    [[ -n "$admin_grove" ]] && { again="rhx git.forest.backup.migrate --grove $admin_grove --mode apply"; moved="no pass moves them, since this grove has no box. infra keeps the expiry of its old-lane prefix off"; }
    local -a fix=()
    [[ $((legacy_n + versions_n)) -gt 0 ]] && fix+=("legacy or old versions without migrate: $again")
    [[ "$lane_n" -gt 0 ]] && fix+=("keepers in the old lane: $moved")
    [[ $((head_n + aside_bad)) -gt 0 ]] && fix+=("a bad head, or a refused lay: read the key named above")
    verify_constraint "this grove is not migrated" "${fix[@]}"
  fi
  echo "   └─ ✓ every count at zero: $(grove_backup_plural "$objects" object) in the bound"
}

# run only when executed — a play sources this file and calls prove_main itself
if [[ "${BASH_SOURCE[0]}" == "$0" ]]; then
  prove_main "$@"
  exit $?
fi
