#!/usr/bin/env bash
######################################################################
# .what = label every subject in this grove's bound at once, the same converge each pass runs
#
# usage:
#   rhx git.grove.backup.backfill                 # plan: each subject, the labels it would write
#   rhx git.grove.backup.backfill --mode apply    # write them
#
# .why a pass labels the subject it just put, so a quiet subject waits for its next put. the
#   backfill labels all of them now, with no cap per subject, so the bucket's bill falls at once
#   instead of over weeks. a legacy snapshot (put before the first label landed) is left to the
#   migrate; a rerun labels naught
#
# guarantee:
#   - runs on this box's own grove, under its own grant
#   - plan reads tags and writes naught: it runs the converge over a scratch copy of the records
#   - apply takes the pass lock: a pass active on this box refuses it, exit 2
#   - a denied tag call stops the run: ✋ exit 2 that names the grant
#   - exit 0 = labeled or none owed · 1 = a tag call faulted · 2 = constraint
######################################################################
set -uo pipefail

help() {
  echo "git.grove.backup.backfill — label every subject in this grove's bound, now"
  echo ""
  echo "usage:"
  echo "  rhx git.grove.backup.backfill [--mode plan|apply]"
  echo ""
  echo "options:"
  echo "  --mode plan|apply   plan reads and writes naught (default); apply labels each snapshot its dates earn"
  echo ""
  echo "example:"
  echo "  rhx git.grove.backup.backfill --mode apply"
}

REPO_ROOT="$(cd "$(dirname "$(realpath "${BASH_SOURCE[0]}")")/../../../.." && pwd)"
# shellcheck source=../../../../src/grove.provision/5.devtools/5.27.backup/grove.backup.sh
source "$REPO_ROOT/src/grove.provision/5.devtools/5.27.backup/grove.backup.sh" || {
  echo "💥 MalfunctionError: could not load grove.backup.sh under $REPO_ROOT" >&2; exit 1; }

# a refusal after the header drew its `├─` lines closes that tree: it is the last `└─` of it, and its
#   own lines hang one level in. before the header, it stands alone at column 0
BACKFILL_HEADER_OPEN=0

constraint() {
  local lead="" pad="   " line glyph
  [[ "$BACKFILL_HEADER_OPEN" -eq 1 ]] && { lead="   └─ "; pad="      "; }
  echo "${lead}✋ ConstraintError: $1" >&2
  shift
  local left="$#"
  for line in "$@"; do left=$((left - 1)); glyph="├─"; [[ "$left" -eq 0 ]] && glyph="└─"; echo "$pad$glyph $line" >&2; done
  exit 2
}

malfunction() {
  local lead="" pad="   " line glyph
  [[ "$BACKFILL_HEADER_OPEN" -eq 1 ]] && { lead="   └─ "; pad="      "; }
  echo "${lead}💥 MalfunctionError: $1" >&2
  shift
  local left="$#"
  for line in "$@"; do left=$((left - 1)); glyph="├─"; [[ "$left" -eq 0 ]] && glyph="└─"; echo "$pad$glyph $line" >&2; done
  exit 1
}

BACKFILL_PROGRESS_EVERY=500

# the labels a converge wrote, counted: the one write path is grove_backup_tags_set
eval "backfill_orig_$(declare -f grove_backup_tags_set)"
BACKFILL_LABELED=0
BACKFILL_PLAN=0
grove_backup_tags_set() {
  BACKFILL_LABELED=$((BACKFILL_LABELED + 1))
  [[ "$BACKFILL_PLAN" -eq 1 ]] && return 0
  backfill_orig_grove_backup_tags_set "$@"
}

# the bound's subjects, one line each: a kind (files or chain), a tab, and the subject
backfill_subjects_get() { # <list file>
  local key
  {
    while IFS=$'\t' read -r key _; do
      [[ "$key" == */date=*.tar.gz ]] && printf 'files\t%s\n' "$(grove_backup_key_unit "$key")"
    done <"$1"
    grove_backup_chain_units_of_keys "$1" | while IFS= read -r key; do printf 'chain\t%s\n' "$key"; done
  } | LC_ALL=C sort -u
}

backfill_main() {
  local mode=plan list subjects total i subject kind scratch real_dir before declined=0 labeled_subjects=0
  if [[ " $* " == *" help "* || " $* " == *" --help "* || " $* " == *" -h "* ]]; then help; return 0; fi
  while [[ $# -gt 0 ]]; do
    [[ "$1" =~ ^--(mode|skill|repo|role)$ && $# -lt 2 ]] && constraint "$1 needs a value" "see: rhx git.grove.backup.backfill --help"
    case "$1" in
      --mode) mode="${2:-}"; shift 2 ;;
      --skill|--repo|--role) shift 2 ;;
      --) shift ;;
      *) constraint "unknown argument '$1'" "see: rhx git.grove.backup.backfill --help" ;;
    esac
  done
  [[ "$mode" == plan || "$mode" == apply ]] || constraint "--mode takes plan or apply" "see: rhx git.grove.backup.backfill --help"

  grove_backup_reach_check yes || constraint "${GROVE_BACKUP_CAUSE:-the backup is not reachable}" "${GROVE_BACKUP_FIX:-see the setup}"

  scratch="$(mktemp -d)" && [[ -d "$scratch" ]] || malfunction "could not make a scratch dir" "check the disk and TMPDIR"
  # the path is baked in at set time: the local is gone when the trap fires
  trap "rm -rf '$scratch'" EXIT
  real_dir="$(grove_backup_state_dir)"

  if [[ "$mode" == apply ]]; then
    mkdir -p "$real_dir" 2>/dev/null
    exec 9>"$real_dir/run.lock"
    flock -n 9 || constraint "a pass is active on this box" "let it finish, then rerun the backfill"
  fi

  # plan: the converge writes its records, so it writes them into a copy
  if [[ "$mode" == plan ]]; then
    mkdir -p "$scratch/records" || malfunction "could not make the plan's scratch records" "check the disk and TMPDIR"
    [[ -d "$real_dir/tags" ]] && { cp -r "$real_dir/tags" "$scratch/records/tags" || malfunction "could not copy the tag records for the plan" "check the disk and the permissions of $real_dir"; }
    [[ -f "$real_dir/since.txt" ]] && { cp "$real_dir/since.txt" "$scratch/records/since.txt" || malfunction "could not copy the legacy marker for the plan" "check the disk and the permissions of $real_dir"; }
    grove_backup_state_dir() { printf '%s' "$scratch/records"; }
    BACKFILL_PLAN=1
  fi

  list="$scratch/list"
  grove_backup_s3_list "grove=$GROVE_BACKUP_GROVE/$GROVE_BACKUP_BOUND_INSIDE/" "$list" \
    || malfunction "could not list this grove's bound" "${GROVE_BACKUP_AWS_ERR:-aws gave no words}"

  subjects="$scratch/subjects"
  backfill_subjects_get "$list" >"$subjects"
  total="$(wc -l <"$subjects")"

  echo "🗄️ git.grove.backup.backfill --mode $mode"
  echo "   ├─ grove: $GROVE_BACKUP_GROVE"
  echo "   ├─ subjects: $total"
  BACKFILL_HEADER_OPEN=1

  GROVE_BACKUP_RETENTION_CAP=1000000
  GROVE_BACKUP_TAG_DECLINED=0
  GROVE_BACKUP_TAG_FAULT=0
  i=0
  while IFS=$'\t' read -r kind subject; do
    i=$((i + 1))
    before="$BACKFILL_LABELED"
    grove_backup_retention_subject_converge "$subject" "$kind"
    [[ "$BACKFILL_LABELED" -gt "$before" ]] && labeled_subjects=$((labeled_subjects + 1))
    [[ "$GROVE_BACKUP_TAG_DECLINED" -eq 1 ]] && { declined=1; break; }
    [[ $((i % BACKFILL_PROGRESS_EVERY)) -eq 0 ]] && echo "   │  … $i of $total subjects" >&2
  done <"$subjects"

  if [[ "$declined" -eq 1 ]]; then
    constraint "this grove's grant does not let it tag: the labels cannot land" \
      "$BACKFILL_LABELED snapshots were labeled before the denial" \
      "the grant is infra's: s3:PutObjectTagging on this grove's bound (see the infra dispatch)"
  fi
  if [[ "$GROVE_BACKUP_TAG_FAULT" -eq 1 ]]; then
    malfunction "a tag call faulted: ${GROVE_BACKUP_AWS_ERR:-aws gave no words}" \
      "$BACKFILL_LABELED snapshots were labeled; rerun, which labels only what is left"
  fi

  if [[ "$mode" == plan ]]; then
    echo "   └─ plan: would label $(grove_backup_plural "$BACKFILL_LABELED" snapshot) over $(grove_backup_plural "$labeled_subjects" subject); acts on naught"
    [[ "$BACKFILL_LABELED" -gt 0 ]] && echo "" && echo "🥥 write them: rhx git.grove.backup.backfill --mode apply"
    return 0
  fi
  # every subject was read against the bucket today: that is a drift read, so the day closes
  grove_backup_retention_drift_day_set
  echo "   └─ labeled $(grove_backup_plural "$BACKFILL_LABELED" snapshot) over $(grove_backup_plural "$labeled_subjects" subject)"
}

# run only when executed — a play sources this file and calls backfill_main itself
if [[ "${BASH_SOURCE[0]}" == "$0" ]]; then
  backfill_main "$@"
  exit $?
fi
