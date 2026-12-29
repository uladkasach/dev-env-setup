#!/usr/bin/env bash
######################################################################
# .what = let go the legacy snapshots this grove never labeled: tag each subject's newest `keep`, every
#   other legacy snapshot `migrate`, and each old version `migrate`, so infra's one-time rules can act
#
# usage:
#   rhx git.grove.backup.migrate                   # plan: the keepers, what goes
#   rhx git.grove.backup.migrate --mode apply      # write the tags
#
# .why a legacy snapshot (put before the first label landed) is left by every pass: only this one
#   act classes it, once. the keeper of each subject is the restore's own newest, so a restore after
#   the migrate lays what it laid before. `migrate` is final: infra's grant admits no other value over it
#
# guarantee:
#   - runs on this box's own grove, over that grove's own bound
#   - plan reads and writes naught
#   - apply refuses before the first label landed ("the tag grant comes first"), and while a keeper
#     sits outside the bound (a pass moves it in)
#   - a tagged snapshot is the pass's: the apply never overwrites a tag; a keeper that carries a tag
#     other than `keep` is named and left, never tagged `migrate`
#   - batches of 500 tags: the pass lock is taken per batch and let go between, and the keepers
#     are derived again from a fresh list at the start of each batch
#   - a rerun changes no tag
#   - exit 0 = done or none owed · 1 = a tag call faulted · 2 = constraint
######################################################################
set -uo pipefail

help() {
  echo "git.grove.backup.migrate — let go this grove's legacy snapshots, and keep each subject's newest"
  echo ""
  echo "usage:"
  echo "  rhx git.grove.backup.migrate [--mode plan|apply]"
  echo ""
  echo "options:"
  echo "  --mode plan|apply   plan reads and writes naught (default); apply writes the tags"
  echo ""
  echo "example:"
  echo "  rhx git.grove.backup.migrate --mode plan"
  echo ""
  echo "run it on the grove itself (its tag grant covers its own bound alone):"
  echo "  rhx git.grove.send --repo .this --role any <grove> --reply --what 'rhx git.grove.backup.migrate --mode plan'"
}

REPO_ROOT="$(cd "$(dirname "$(realpath "${BASH_SOURCE[0]}")")/../../../.." && pwd)"
# shellcheck source=../../../../src/grove.provision/5.devtools/5.27.backup/grove.backup.sh
source "$REPO_ROOT/src/grove.provision/5.devtools/5.27.backup/grove.backup.sh" || {
  echo "💥 MalfunctionError: could not load grove.backup.sh under $REPO_ROOT" >&2; exit 1; }
# shellcheck source=grove.backup.s3.versions.sh
source "$(dirname "$(realpath "${BASH_SOURCE[0]}")")/grove.backup.s3.versions.sh" || {
  echo "💥 MalfunctionError: could not load grove.backup.s3.versions.sh" >&2; exit 1; }
# shellcheck source=grove.backup.chains.sh
source "$(dirname "$(realpath "${BASH_SOURCE[0]}")")/grove.backup.chains.sh" || {
  echo "💥 MalfunctionError: could not load grove.backup.chains.sh" >&2; exit 1; }

MIGRATE_BATCH=500
# seconds to wait on a pass's lock: ten minutes, a seam so a play proves the refusal without the wait
MIGRATE_LOCK_WAIT="${MIGRATE_LOCK_WAIT:-600}"

# a refusal after the header drew its `├─` lines closes that tree: it is the last `└─` of it, and its
#   own lines hang one level in. before the header, it stands alone at column 0
MIGRATE_HEADER_OPEN=0

constraint() {
  local lead="" pad="   " line glyph
  [[ "$MIGRATE_HEADER_OPEN" -eq 1 ]] && { lead="   └─ "; pad="      "; }
  echo "${lead}✋ ConstraintError: $1" >&2
  shift
  local left="$#"
  for line in "$@"; do left=$((left - 1)); glyph="├─"; [[ "$left" -eq 0 ]] && glyph="└─"; echo "$pad$glyph $line" >&2; done
  exit 2
}

malfunction() {
  local lead="" pad="   " line glyph
  [[ "$MIGRATE_HEADER_OPEN" -eq 1 ]] && { lead="   └─ "; pad="      "; }
  echo "${lead}💥 MalfunctionError: $1" >&2
  shift
  local left="$#"
  for line in "$@"; do left=$((left - 1)); glyph="├─"; [[ "$left" -eq 0 ]] && glyph="└─"; echo "$pad$glyph $line" >&2; done
  exit 1
}

######################################################################
# the transformers — pure over a list file ("key<TAB>lastmod<TAB>class<TAB>size")
######################################################################

# .what = the keeper keys: each subject's newest snapshot, by the restore's own rules, and every segment
#   of each chain's newest based chain, which the backfill reads
#   usage: grove_backup_migrate_keepers_get <list file>
# .why `units_latest` alone skips every chain key, so a chain keeper comes from `chain_segs`
grove_backup_migrate_keepers_get() {
  local list="$1" cu
  grove_backup_units_latest <"$list" | cut -f2
  grove_backup_chain_units_of_keys "$list" | sort -u | while IFS= read -r cu; do
    grove_backup_chain_segs "$list" "$cu" | cut -f3
  done
}

# .what = a snapshot key's subject and when, as "subject<TAB>when": a files key's day, a chain key's stamp
grove_backup_migrate_key_parts_get() {
  local k="${1#grove=*/}"
  k="${k#"$GROVE_BACKUP_BOUND_INSIDE"/}"
  if [[ "$k" == */chain=*/seg=*.tar.gz ]]; then
    local stamp="${k#*/chain=}"
    printf '%s\t%s' "${k%%/chain=*}" "${stamp%%/*}"
    return 0
  fi
  printf '%s\n' "$1" | grove_backup_key_parse | cut -f4,5
}

# .what = each keeper whose key sits outside the bound (the old lane), from the keeper keys on stdin
grove_backup_migrate_keepers_outside_get() {
  local key
  while IFS= read -r key; do
    grove_backup_key_is_in_bound "$key" || printf '%s\n' "$key"
  done
}

# .what = of the keys on stdin, those the list shows in DEEP_ARCHIVE
#   usage: printf '%s\n' "$keys" | grove_backup_migrate_archived_get <list file>
# .why a pass cannot copy an archived keeper into the bound until it thaws, so the refusal names them
grove_backup_migrate_archived_get() {
  awk -F'\t' 'NR == FNR { want[$0] = 1; next } ($1 in want) && $3 == "DEEP_ARCHIVE" { print $1 }' - "$1"
}

# .what = the marker day of a grove no label ever reached: every snapshot is put before it, so every one reads legacy
GROVE_BACKUP_ADMIN_MARKER=9999-12-31

# .what = is a key in the migrate's scope? a grove's own pass reaches its bound alone; the admin form
#   (GROVE_BACKUP_TAG_SCOPE=grove-prefix) takes the grove's whole prefix
# .why one scope, one variable: the tag write reads it too (grove_backup_assert_in_tag_scope), so the
#   keys the work set names are the keys a tag may land on
grove_backup_migrate_key_in_scope() {
  [[ "${GROVE_BACKUP_TAG_SCOPE:-bound}" == grove-prefix ]] && return 0
  grove_backup_key_is_in_bound "$1"
}

# .what = the tag calls this grove owes, from a fresh list and the versions
#   usage: grove_backup_migrate_work_get <list file> <versions file> <marker day>
#   out:   "kind<TAB>key<TAB>vid<TAB>ttl": keep (a keeper), migrate (a legacy non-keeper), version (an old version)
grove_backup_migrate_work_get() {
  local list="$1" versions="$2" marker="$3" keepers key lastmod class kind vid ttl
  keepers="$(mktemp)" || return 1
  grove_backup_migrate_keepers_get "$list" | LC_ALL=C sort -u >"$keepers"
  while IFS=$'\t' read -r key lastmod class _; do
    grove_backup_key_is_snapshot "$key" || continue
    grove_backup_migrate_key_in_scope "$key" || continue
    if grep -qxF -- "$key" "$keepers"; then
      printf 'keep\t%s\t-\tkeep\n' "$key"
      continue
    fi
    grove_backup_snapshot_is_legacy "" "$lastmod" "$marker" && printf 'migrate\t%s\t-\tmigrate\n' "$key"
  done <"$list"
  # an old version: noncurrent, under a key that has a current version (a version behind a marker is the recover's)
  awk -F'\t' '$3 == "version" && $4 == "true" { cur[$1] = 1 } END { for (k in cur) print k }' "$versions" | LC_ALL=C sort >"$keepers.cur"
  awk -F'\t' 'NR == FNR { cur[$1] = 1; next } $3 == "version" && $4 == "false" && ($1 in cur) { print "version\t" $1 "\t" $2 "\tmigrate" }' \
    "$keepers.cur" "$versions" | while IFS=$'\t' read -r kind key vid ttl; do
      grove_backup_key_is_snapshot "$key" && grove_backup_migrate_key_in_scope "$key" && printf '%s\t%s\t%s\t%s\n' "$kind" "$key" "$vid" "$ttl"
    done
  rm -f "$keepers" "$keepers.cur"
}

######################################################################
# the run
######################################################################
MIGRATE_TAGGED=0
MIGRATE_CONFLICTS=()

# .what = the file of old versions this box has tagged or found tagged: "key<TAB>vid" per line
migrate_versions_done_file() { printf '%s/tags/migrated-versions.txt' "$(grove_backup_state_dir)"; }

# .what = is a work line done? a current object is done once its record names a tag other than `legacy`;
#   an old version is done once it is in the done file
migrate_is_done() {
  local kind="$1" key="$2" vid="$3" parts subject when known
  if [[ "$kind" == version ]]; then
    grep -qxF -- "$key	$vid" "$(migrate_versions_done_file)" 2>/dev/null
    return
  fi
  parts="$(grove_backup_migrate_key_parts_get "$key")"
  IFS=$'\t' read -r subject when <<<"$parts"
  known="$(grove_backup_retention_known_tag_get "$when" "$(grove_backup_retention_record_file "$subject")" 2>/dev/null)"
  # a keeper is done once its record names keep or frozen: any other tag stays a conflict the rerun names again
  [[ "$kind" == keep ]] && { [[ "$known" == keep || "$known" == frozen ]]; return; }
  [[ -n "$known" && "$known" != legacy ]]
}

# .what = did this run already name the key as a keeper with a tag other than keep? rc 0 = yes
# .why a named conflict is reported once and left alone; the batch loop never derives it again
migrate_conflict_is_named() {
  local line
  for line in "${MIGRATE_CONFLICTS[@]:-}"; do
    [[ "$line" == "$1 · "* ]] && return 0
  done
  return 1
}

# .what = the key (and version) the lifecycle expired after the list: no fault, skipped and counted
MIGRATE_GONE=()
migrate_gone_note() { MIGRATE_GONE+=("$1	$2"); }
migrate_is_gone() {
  local line
  for line in "${MIGRATE_GONE[@]:-}"; do
    [[ "$line" == "$1	$2" ]] && return 0
  done
  return 1
}

# .what = apply one work line; sets the tag only where the object carries none
#   rc: 0 done or left · 3 denied · other = a fault
migrate_one() {
  local kind="$1" key="$2" vid="$3" ttl="$4" tmp cur rc parts subject when
  tmp="$(mktemp)" || return 1
  rc=0
  [[ "$kind" == version ]] && { grove_backup_s3_version_tag_get "$key" "$vid" "$tmp"; rc=$?; }
  [[ "$kind" != version ]] && { grove_backup_tag_get "$key" "$tmp"; rc=$?; }
  [[ "$rc" -eq 6 ]] && { rm -f "$tmp"; migrate_gone_note "$key" "$vid"; return 0; }     # the key left after the list: naught is owed
  [[ "$rc" -ne 0 ]] && { rm -f "$tmp"; return "$rc"; }
  cur="$(cat "$tmp")"; rm -f "$tmp"

  parts="$(grove_backup_migrate_key_parts_get "$key")"
  IFS=$'\t' read -r subject when <<<"$parts"
  if [[ "$kind" == version ]]; then
    if [[ -z "$cur" ]]; then
      grove_backup_s3_version_tag_set "$key" "$vid" "$ttl"; rc=$?
      [[ "$rc" -eq 6 ]] && { migrate_gone_note "$key" "$vid"; return 0; }
      [[ "$rc" -ne 0 ]] && return "$rc"
      MIGRATE_TAGGED=$((MIGRATE_TAGGED + 1))
    fi
    mkdir -p "$(dirname "$(migrate_versions_done_file)")" \
      && printf '%s\t%s\n' "$key" "$vid" >>"$(migrate_versions_done_file)" \
      || { echo "💥 MalfunctionError: could not record the old version $vid of $key in $(migrate_versions_done_file)" >&2; return 1; }
    return 0
  fi

  if [[ -n "$cur" ]]; then
    # a tagged snapshot is the pass's; a keeper that is no `keep` is named, never tagged `migrate`
    [[ "$kind" == keep && "$cur" != keep && "$cur" != frozen ]] && MIGRATE_CONFLICTS+=("$key · tagged $cur")
    grove_backup_retention_record_set "$subject" "$when" "$cur" || return 1
    return 0
  fi
  grove_backup_tag_set "$key" "$ttl"; rc=$?
  [[ "$rc" -eq 6 ]] && { migrate_gone_note "$key" "$vid"; return 0; }
  [[ "$rc" -ne 0 ]] && return "$rc"
  grove_backup_retention_record_set "$subject" "$when" "$ttl" || return 1
  MIGRATE_TAGGED=$((MIGRATE_TAGGED + 1))
  return 0
}

migrate_main() {
  local archived mode=plan scratch list versions work pending marker total keepers_n legacy_n versions_n outside real_dir batch declined=0 fault=0 line kind key vid ttl rc left owed_n prior_n=""
  if [[ " $* " == *" help "* || " $* " == *" --help "* || " $* " == *" -h "* ]]; then help; return 0; fi
  while [[ $# -gt 0 ]]; do
    [[ "$1" =~ ^--(mode|skill|repo|role)$ && $# -lt 2 ]] && constraint "$1 needs a value" "see: rhx git.grove.backup.migrate --help"
    case "$1" in
      --mode) mode="${2:-}"; shift 2 ;;
      --skill|--repo|--role) shift 2 ;;
      --) shift ;;
      *) constraint "unknown argument '$1'" "see: rhx git.grove.backup.migrate --help" ;;
    esac
  done
  [[ "$mode" == plan || "$mode" == apply ]] || constraint "--mode takes plan or apply" "see: rhx git.grove.backup.migrate --help"

  grove_backup_reach_check yes || constraint "${GROVE_BACKUP_CAUSE:-the backup is not reachable}" "${GROVE_BACKUP_FIX:-see the setup}"
  scratch="$(mktemp -d)" && [[ -d "$scratch" ]] || malfunction "could not make a scratch dir" "check the disk and TMPDIR"
  trap "rm -rf '$scratch'" EXIT
  list="$scratch/list"; versions="$scratch/versions"; work="$scratch/work"; pending="$scratch/pending"
  real_dir="$(grove_backup_state_dir)"
  marker="$(grove_backup_retention_marker_get)"

  grove_backup_s3_list_grove "$GROVE_BACKUP_GROVE" "$list" || malfunction "could not list this grove" "${GROVE_BACKUP_AWS_ERR:-aws gave no words}"
  grove_backup_s3_versions_get "grove=$GROVE_BACKUP_GROVE/$GROVE_BACKUP_BOUND_INSIDE/" "$versions" \
    || malfunction "could not read the versions of this grove's bound" "${GROVE_BACKUP_AWS_ERR:-aws gave no words}"

  outside="$(grove_backup_migrate_keepers_get "$list" | grove_backup_migrate_keepers_outside_get)"
  # a grove no label ever reached has every snapshot put before the marker: the plan counts it so, to measure
  # the keepers before the tag grant lands. the apply refuses until a label lands (below)
  grove_backup_migrate_work_get "$list" "$versions" "${marker:-$GROVE_BACKUP_ADMIN_MARKER}" >"$work"
  total="$(wc -l <"$work" | tr -d ' ')"
  keepers_n="$(grep -c '^keep' "$work")"
  legacy_n="$(grep -c '^migrate' "$work")"
  versions_n="$(grep -c '^version' "$work")"

  echo "🗄️ git.grove.backup.migrate --mode $mode"
  echo "   ├─ grove: $GROVE_BACKUP_GROVE"
  echo "   ├─ keepers: $keepers_n (each subject's newest, tagged keep)"
  echo "   ├─ legacy snapshots to let go: $legacy_n (tagged migrate)"
  echo "   ├─ old versions to let go: $versions_n (tagged migrate, by version id)"
  archived=""
  [[ -n "$outside" ]] && archived="$(printf '%s\n' "$outside" | grove_backup_migrate_archived_get "$list")"
  [[ -n "$outside" ]] && echo "   ├─ 🌙 keepers still in the old lane: $(grep -c . <<<"$outside") (a pass moves $([[ "$(grep -c . <<<"$outside")" -eq 1 ]] && echo it || echo them) into the bound)"
  [[ -n "$archived" ]] && echo "   ├─ 🌙 of them in DEEP_ARCHIVE: $(grep -c . <<<"$archived") (a pass cannot move one until the admin thaws it)"
  [[ -z "$marker" ]] && echo "   ├─ 🌙 no label has landed on this grove yet: the tag grant comes first"
  MIGRATE_HEADER_OPEN=1

  if [[ "$mode" == plan ]]; then
    echo "   └─ plan: $(grove_backup_plural "$total" "tag call") owed; acts on naught"
    if [[ "$total" -gt 0 && -z "$outside" && -n "$marker" ]]; then echo ""; echo "🥥 write them: rhx git.grove.backup.migrate --mode apply"; fi
    return 0
  fi

  [[ -n "$marker" ]] || constraint "the tag grant comes first: no label has landed on this grove" \
    "ask ahbode/infrastructure for the grant, then let a pass label one snapshot" "rerun: rhx git.grove.backup.migrate --mode apply"
  if [[ -n "$archived" ]]; then
    constraint "a keeper in DEEP_ARCHIVE sits outside the bound, and a pass cannot move it until it thaws" \
      "$(grove_backup_plural "$(grep -c . <<<"$archived")" "archived keeper"); thaw $([[ "$(grep -c . <<<"$archived")" -eq 1 ]] && echo it || echo each), as the admin: rhx git.grove.backup.thaw --grove $GROVE_BACKUP_GROVE --key '$(head -n 1 <<<"$archived")'" \
      "once it thaws, wake the grove and run a pass, then rerun: rhx git.grove.backup.migrate --mode apply"
  fi
  if [[ -n "$outside" ]]; then
    constraint "a keeper sits outside the bound, and a tag there would be denied" \
      "$(grove_backup_plural "$(grep -c . <<<"$outside")" keeper) in the old lane: the next pass moves $([[ "$(grep -c . <<<"$outside")" -eq 1 ]] && echo it || echo them) in" \
      "a hibernated grove runs no pass: rhx git.grove.wake $GROVE_BACKUP_GROVE, then on its admin seat: rhx git.grove.send $GROVE_BACKUP_GROVE.ground --repo .this --role any --what 'sudo systemctl start grove-backup.service'" \
      "then rerun: rhx git.grove.backup.migrate --mode apply"
  fi

  # batches of 500 tag calls: the pass lock is taken per batch and let go between, so a pass lands between two
  mkdir -p "$real_dir" 2>/dev/null
  while :; do
    # the keepers are derived again from a fresh list: a pass that landed between two batches superseded a keeper
    grove_backup_s3_list_grove "$GROVE_BACKUP_GROVE" "$list" || malfunction "could not list this grove" "${GROVE_BACKUP_AWS_ERR:-aws gave no words}"
    grove_backup_migrate_work_get "$list" "$versions" "$marker" >"$work"
    : >"$pending"
    while IFS=$'\t' read -r kind key vid ttl; do
      migrate_conflict_is_named "$key" && continue
      migrate_is_gone "$key" "$vid" && continue
      migrate_is_done "$kind" "$key" "$vid" || printf '%s\t%s\t%s\t%s\n' "$kind" "$key" "$vid" "$ttl" >>"$pending"
    done <"$work"
    [[ -s "$pending" ]] || break
    owed_n="$(wc -l <"$pending" | tr -d ' ')"
    # a batch that leaves as many lines owed as the one before it made no progress: stop, never loop on it
    if [[ -n "$prior_n" && "$owed_n" -ge "$prior_n" ]]; then
      [[ "${#MIGRATE_CONFLICTS[@]}" -eq 0 ]] && fault=1
      break
    fi
    prior_n="$owed_n"
    exec 9>"$real_dir/run.lock"
    flock -w "$MIGRATE_LOCK_WAIT" 9 || constraint "a pass has kept the lock for ten minutes" "rerun once it ends"
    batch=0
    while IFS=$'\t' read -r kind key vid ttl; do
      migrate_one "$kind" "$key" "$vid" "$ttl"; rc=$?
      [[ "$rc" -eq 3 ]] && { declined=1; break; }
      [[ "$rc" -ne 0 ]] && { fault=1; break; }
      batch=$((batch + 1))
      [[ "$batch" -ge "$MIGRATE_BATCH" ]] && break
    done <"$pending"
    exec 9>&-
    echo "   │  … tagged $MIGRATE_TAGGED of $total"
    [[ "$declined" -eq 1 || "$fault" -eq 1 ]] && break
  done

  [[ "$declined" -eq 1 ]] && constraint "this grove's grant does not let it tag" \
    "$MIGRATE_TAGGED tags landed before the denial" "the grant is infra's: s3:PutObjectTagging and s3:PutObjectVersionTagging on this grove's bound"
  [[ "$fault" -eq 1 ]] && malfunction "a tag call faulted: ${GROVE_BACKUP_AWS_ERR:-aws gave no words}" \
    "$MIGRATE_TAGGED tags landed; rerun, which tags only what is left"
  if [[ "${#MIGRATE_CONFLICTS[@]}" -gt 0 ]]; then
    # each conflict is a line of the refusal itself, `├─` but the last, which is the fix
    constraint "$(grove_backup_plural "${#MIGRATE_CONFLICTS[@]}" keeper) with a tag other than keep, left as $([[ "${#MIGRATE_CONFLICTS[@]}" -eq 1 ]] && echo it is || echo they are)" \
      "${MIGRATE_CONFLICTS[@]}" \
      "a keeper is never tagged migrate; read $([[ "${#MIGRATE_CONFLICTS[@]}" -eq 1 ]] && echo its days || echo their days): rhx git.tree.backup.get --from $GROVE_BACKUP_GROVE --list --days"
  fi
  left="$(( total - MIGRATE_TAGGED ))"
  echo "   └─ tagged $(grove_backup_plural "$MIGRATE_TAGGED" object) of $total owed at the plan ($left already tagged)"
}

# run only when executed — a play sources this file and calls migrate_main itself
if [[ "${BASH_SOURCE[0]}" == "$0" ]]; then
  migrate_main "$@"
  exit $?
fi
