#!/usr/bin/env bash
######################################################################
# .what = return a snapshot the retention rules let go, while its old version is still kept
#
# usage:
#   rhx git.tree.backup.recover --from grove-1 --subject <subject>                       # the days still recoverable (plan)
#   rhx git.tree.backup.recover --from grove-1 --subject <subject> --day 2026-12-01      # one day, plan
#   rhx git.tree.backup.recover --from grove-1 --subject <subject> --day 2026-12-01 --mode apply
#
# .why a snapshot the rules expire leaves as a delete marker over a noncurrent version, and that
#   version stays 3 days. the recover copies it back to its key: the key lists again, untagged,
#   and the next pass classes it by its day. the copy is a put: no delete verb is ever called (i006)
#
# 🛑 .it runs on that grove's own box
#   its copy writes under that grove's own grant. `--from` names another grove → ✋ that prints the
#   two lines that reach it
#
# guarantee:
#   - plan by default; apply needs --day
#   - a key already current converges: "already current", exit 0
#   - a day with no version left refuses, exit 2 (never a 🌙: the ask cannot be met)
#   - an archived version is thawed, never failed raw: 🌙 with the eta, rerun after
#   - the new current's sha is read back, apart from the copy, and must equal the version's
#   - exit 0 = recovered, current, or awaits a thaw · 1 = malfunction · 2 = constraint
######################################################################
set -uo pipefail

help() {
  echo "git.tree.backup.recover — return a snapshot the retention rules let go, within its 3 days"
  echo ""
  echo "usage:"
  echo "  rhx git.tree.backup.recover --from <grove> --subject <subject>                    the days still recoverable"
  echo "  rhx git.tree.backup.recover --from <grove> --subject <subject> --day <YYYY-MM-DD> [--mode plan|apply]"
  echo ""
  echo "options:"
  echo "  --from <grove>      the grove whose snapshot to return; run it on that grove's own box"
  echo "  --subject <text>    the subject, as 'rhx git.tree.backup.get --from <grove> --list' prints it"
  echo "  --day <YYYY-MM-DD>  the day to return (apply needs it)"
  echo "  --mode plan|apply   plan reads and acts on naught (default); apply copies the version back"
  echo ""
  echo "example:"
  echo "  rhx git.tree.backup.recover --from grove-1 --subject org=acme/repo=widget/tree=widget --day 2026-12-01 --mode apply"
}

REPO_ROOT="$(cd "$(dirname "$(realpath "${BASH_SOURCE[0]}")")/../../../.." && pwd)"
# shellcheck source=../../../../src/grove.provision/5.devtools/5.27.backup/grove.backup.sh
source "$REPO_ROOT/src/grove.provision/5.devtools/5.27.backup/grove.backup.sh" || {
  echo "💥 MalfunctionError: could not load grove.backup.sh under $REPO_ROOT" >&2; exit 1; }

# a refusal after the header closes its tree as the last `└─`, and its own lines hang one level in.
#   before the header, it stands alone at column 0
RECOVER_HEADER_OPEN=0
# a call that gave no answer changed naught, or what a rerun does again
RECOVER_AGAIN="once it answers, run this again"

constraint() {
  local lead="" pad="   "
  [[ "$RECOVER_HEADER_OPEN" -eq 1 ]] && { lead="   └─ "; pad="      "; }
  echo "${lead}✋ ConstraintError: $1" >&2
  shift
  local line
  local glyph left="$#"
  for line in "$@"; do left=$((left - 1)); glyph="├─"; [[ "$left" -eq 0 ]] && glyph="└─"; echo "$pad$glyph $line" >&2; done
  exit 2
}

malfunction() {
  local lead="" pad="   "
  [[ "$RECOVER_HEADER_OPEN" -eq 1 ]] && { lead="   └─ "; pad="      "; }
  echo "${lead}💥 MalfunctionError: $1" >&2
  shift
  local line
  local glyph left="$#"
  for line in "$@"; do left=$((left - 1)); glyph="├─"; [[ "$left" -eq 0 ]] && glyph="└─"; echo "$pad$glyph $line" >&2; done
  exit 1
}

# the version seams: the shared home beside the skills
# shellcheck source=grove.backup.s3.versions.sh
source "$(dirname "$(realpath "${BASH_SOURCE[0]}")")/grove.backup.s3.versions.sh" || {
  echo "💥 MalfunctionError: could not load grove.backup.s3.versions.sh" >&2; exit 1; }

######################################################################
# the transformers — pure
######################################################################

# .what = the one status of a key, from its version lines on stdin
#   out: current · ready <vid> <class> · archived <vid> <class> · gone · none · unknown <vid> <class>
# .why the orchestrator branches on this word alone
grove_backup_recover_version_get() {
  awk -F'\t' '
    { n++; if ($4 == "true") { latest_kind = $3 }
      if ($3 == "version" && (best == "" || $5 > best_mod)) { best = $2; best_mod = $5; best_class = $7 } }
    END {
      if (n == 0) { print "none"; exit }
      if (latest_kind == "version") { print "current"; exit }
      if (best == "") { print "gone"; exit }
      if (best_class ~ /^(STANDARD|STANDARD_IA|ONEZONE_IA|INTELLIGENT_TIERING|GLACIER_IR)$/) { print "ready " best " " best_class; exit }
      if (best_class ~ /^(DEEP_ARCHIVE|GLACIER)$/) { print "archived " best " " best_class; exit }
      print "unknown " best " " best_class
    }'
}

# .what = two sha values are the same, and neither is empty
grove_backup_recover_sha_is_equal() {
  [[ -n "$1" && "$1" != None && "$1" == "$2" ]]
}

# .what = whole days left in the 3-day window, from the marker's own `lastmod`
#   usage: grove_backup_recover_days_left_get <lastmod> <now epoch>
grove_backup_recover_days_left_get() {
  local lastmod="$1" now="$2" at left
  at="$(date -u -d "$lastmod" +%s 2>/dev/null)" || { printf '?'; return 0; }
  left=$(( GROVE_BACKUP_RECOVER_WINDOW_DAYS - (now - at) / 86400 ))
  [[ "$left" -lt 0 ]] && left=0
  printf '%s' "$left"
}

# .what = the lastmod of a key's newest delete marker, from its version lines on stdin
grove_backup_recover_marker_mod_get() {
  awk -F'\t' '$3 == "marker" && $5 > m { m = $5 } END { print m }'
}

######################################################################
# the run
######################################################################
recover_days_list() {
  local subject="$1" prefix keys key st vid cls mod left found=0 now
  prefix="$(grove_backup_key "$GROVE_BACKUP_GROVE" "$subject" "")"
  prefix="${prefix%.tar.gz}"
  grove_backup_s3_versions_get "$prefix" "$RC_TMP/all" || malfunction "could not read the versions of ${subject#user=*/}" "${GROVE_BACKUP_AWS_ERR:-aws gave no words}" "$RECOVER_AGAIN"
  now="$(date -u +%s)"
  keys="$(awk -F'\t' '{ print $1 }' "$RC_TMP/all" | LC_ALL=C sort -u)"
  echo "🗄️ git.tree.backup.recover --from $GROVE_BACKUP_GROVE --subject ${subject#user=*/}"
  RECOVER_HEADER_OPEN=1
  while IFS= read -r key; do
    local day="$(grove_backup_key_day "$key")"
    [[ -n "$day" ]] || continue
    awk -F'\t' -v k="$key" '$1 == k' "$RC_TMP/all" >"$RC_TMP/one"
    st="$(grove_backup_recover_version_get <"$RC_TMP/one")"
    case "$st" in
      ready*|archived*)
        read -r _ vid cls <<<"$st"
        mod="$(grove_backup_recover_marker_mod_get <"$RC_TMP/one")"
        left="$(grove_backup_recover_days_left_get "$mod" "$now")"
        echo "   ├─ $day · $cls · $left days left"
        found=$((found + 1)) ;;
    esac
  done <<<"$keys"
  if [[ "$found" -eq 0 ]]; then
    echo "   └─ no day of this subject is recoverable: none was let go inside its 3 days"
    return 0
  fi
  echo "   └─ $(grove_backup_plural "$found" day) recoverable"
  echo ""
  echo "🥥 return one: rhx git.tree.backup.recover --from $GROVE_BACKUP_GROVE --subject ${subject#user=*/} --day <day> --mode apply"
}

# .what = the words a restore names this subject by
recover_restore_words() { # <subject>
  local unit="$1" org
  org="$(grove_backup_unit_field "$unit" org)"
  case "$(grove_backup_unit_kind "$unit")" in
    home)     printf -- '--home %s' "$(grove_backup_unit_field "$unit" home)" ;;
    orphan)   printf -- '--orphan %s/%s' "$org" "$(grove_backup_unit_field "$unit" orphan)" ;;
    setaside) printf -- '--of %s/%s --setaside %s' "$org" "$(grove_backup_unit_field "$unit" repo)" "$(grove_backup_unit_field "$unit" setaside)" ;;
    # a conversation lays with its tree
    *)        printf -- '--of %s/%s --tree %s' "$org" "$(grove_backup_unit_field "$unit" repo)" "$(grove_backup_unit_field "$unit" tree)" ;;
  esac
}

recover_one() {
  local subject="$1" day="$2" mode="$3" key st vid cls sha_old sha_new restore rc mod left size
  key="$(grove_backup_key "$GROVE_BACKUP_GROVE" "$subject" "$day")"
  grove_backup_s3_versions_get "$key" "$RC_TMP/all" || malfunction "could not read the versions of $key" "${GROVE_BACKUP_AWS_ERR:-aws gave no words}" "$RECOVER_AGAIN"
  awk -F'\t' -v k="$key" '$1 == k' "$RC_TMP/all" >"$RC_TMP/one"
  st="$(grove_backup_recover_version_get <"$RC_TMP/one")"
  read -r st vid cls <<<"$st"

  echo "🗄️ git.tree.backup.recover --from $GROVE_BACKUP_GROVE --subject ${subject#user=*/} --day $day --mode $mode"
  RECOVER_HEADER_OPEN=1
  case "$st" in
    current)
      echo "   └─ already current, naught to recover"
      return 0 ;;
    none|gone)
      constraint "no snapshot to recover at this key: never put, or past its 3-day window" \
        "list the days still recoverable: rhx git.tree.backup.recover --from $GROVE_BACKUP_GROVE --subject ${subject#user=*/}" \
        "the newest snapshot still restores: rhx git.tree.backup.restore --from $GROVE_BACKUP_GROVE $(recover_restore_words "$subject")" ;;
    unknown)
      malfunction "the version behind the marker sits in a storage class this recover does not know: $cls" \
        "a class is never guessed; read it: rhx git.tree.backup.get --from $GROVE_BACKUP_GROVE --list" ;;
  esac

  mod="$(grove_backup_recover_marker_mod_get <"$RC_TMP/one")"
  left="$(grove_backup_recover_days_left_get "$mod" "$(date -u +%s)")"
  size="$(awk -F'\t' -v v="$vid" '$2 == v { print $6 }' "$RC_TMP/one")"

  if [[ "$mode" == plan ]]; then
    echo "   ├─ the version behind the marker: $cls, $left days left in its window"
    [[ "$st" == archived ]] && echo "   ├─ archived: apply asks s3 to thaw it first, then you rerun (eta 12–48h)"
    echo "   └─ plan: acts on naught; apply copies it back to its key"
    return 0
  fi

  [[ "${size:-0}" -gt 5368709120 ]] && constraint "the version is $size bytes, past the 5 GB a copy-object takes" \
    "the admin tier copies it by multipart; no act was made"

  grove_backup_s3_version_head_get "$key" "$vid" "$RC_TMP/head" \
    || malfunction "could not read the version's head" "${GROVE_BACKUP_AWS_ERR:-aws gave no words}" "$RECOVER_AGAIN"
  IFS=$'\t' read -r sha_old _ restore <"$RC_TMP/head"

  if [[ "$st" == archived && "$restore" != *'ongoing-request="false"'* ]]; then
    if [[ "$restore" == *'ongoing-request="true"'* ]]; then
      echo "   └─ 🌙 a thaw is under way, eta 12–48h from its request; rerun this recover then"
      return 0
    fi
    grove_backup_s3_version_thaw "$key" "$vid"; rc=$?
    [[ "$rc" -eq 3 ]] && constraint "this grant may not thaw an archived version" "the admin tier thaws it: rhx git.grove.backup.thaw --grove $GROVE_BACKUP_GROVE --key $key --version-id $vid"
    [[ "$rc" -eq 0 || "${GROVE_BACKUP_AWS_ERR:-}" == *RestoreAlreadyInProgress* ]] \
      || malfunction "the thaw request failed" "${GROVE_BACKUP_AWS_ERR:-aws gave no words}" "$RECOVER_AGAIN"
    echo "   └─ 🌙 thaw requested, eta 12–48h; rerun this recover then"
    return 0
  fi

  grove_backup_s3_version_current_set "$key" "$vid"; rc=$?
  [[ "$rc" -eq 3 ]] && constraint "this grant may not copy the version back" "ask ahbode/infrastructure to grant s3:GetObjectVersion on this grove's bound"
  [[ "$rc" -eq 0 ]] || malfunction "the copy failed" "${GROVE_BACKUP_AWS_ERR:-aws gave no words}" "$RECOVER_AGAIN"

  grove_backup_s3_head "$key" "$RC_TMP/head2" \
    || malfunction "could not read the recovered key back" "${GROVE_BACKUP_AWS_ERR:-aws gave no words}" \
      "the copy was made, and no one has checked it. once it answers, lay it: rhx git.tree.backup.restore --from $GROVE_BACKUP_GROVE --day $day $(recover_restore_words "$subject")"
  IFS=$'\t' read -r sha_new _ <"$RC_TMP/head2"
  grove_backup_recover_sha_is_equal "$sha_old" "$sha_new" \
    || malfunction "the recovered key's sha256 differs from its version's: '$sha_new' vs '$sha_old'" \
      "the copy is not trusted; read both: rhx git.grove.backup.thaw --grove $GROVE_BACKUP_GROVE --key $key --read, then the same with --version-id $vid"

  echo "   ├─ recovered: $day, sha256 equal"
  echo "   ├─ it lands untagged; the next pass classes it by its day, so it can expire again"
  echo "   └─ lay it now: rhx git.tree.backup.restore --from $GROVE_BACKUP_GROVE --day $day $(recover_restore_words "$subject")"
}

recover_main() {
  local from="" subject="" day="" mode=plan
  if [[ " $* " == *" help "* || " $* " == *" --help "* || " $* " == *" -h "* ]]; then help; return 0; fi
  while [[ $# -gt 0 ]]; do
    [[ "$1" =~ ^--(from|subject|day|mode|skill|repo|role)$ && $# -lt 2 ]] \
      && constraint "$1 needs a value" "see: rhx git.tree.backup.recover --help"
    case "$1" in
      --from) from="${2:-}"; shift 2 ;;
      --subject) subject="${2:-}"; shift 2 ;;
      --day) day="${2:-}"; shift 2 ;;
      --mode) mode="${2:-}"; shift 2 ;;
      --skill|--repo|--role) shift 2 ;;
      --) shift ;;
      *) constraint "unknown argument '$1'" "see: rhx git.tree.backup.recover --help" ;;
    esac
  done
  [[ -n "$from" ]] || constraint "--from is absent: name the grove" "see: rhx git.tree.backup.recover --help"
  [[ -n "$subject" ]] || constraint "--subject is absent: name the subject" "list them: rhx git.tree.backup.get --from $from --list"
  [[ "$mode" == plan || "$mode" == apply ]] || constraint "--mode takes plan or apply" "see: rhx git.tree.backup.recover --help"
  [[ -z "$day" ]] || { [[ "$day" =~ ^[0-9]{4}-[0-9]{2}-[0-9]{2}$ ]] && date -u -d "$day" +%F >/dev/null 2>&1; } \
    || constraint "--day takes a day as YYYY-MM-DD" "e.g.: --day 2026-12-01"
  [[ "$mode" == apply && -z "$day" ]] && constraint "apply names the day it returns" \
    "list the days: rhx git.tree.backup.recover --from $from --subject $subject"

  # the subject as get prints it has no seat: this seat's own is the one laid
  [[ "$subject" == user=* ]] || subject="user=$(id -un)/$subject"
  grove_backup_unit_is_valid "$subject" || constraint "'$subject' is no subject shape a pass writes" \
    "copy one from: rhx git.tree.backup.get --from $from --list"

  grove_backup_reach_check yes || constraint "${GROVE_BACKUP_CAUSE:-the backup is not reachable}" "${GROVE_BACKUP_FIX:-see the setup}"
  [[ "$from" == "$GROVE_BACKUP_GROVE" ]] || constraint "this box is $GROVE_BACKUP_GROVE, and $from's recover runs on $from's own box" \
    "rhx git.grove.wake $from" \
    "rhx git.grove.send --repo .this --role any $from --reply --what 'rhx git.tree.backup.recover --from $from --subject $subject${day:+ --day $day} --mode $mode'"

  RC_TMP="$(mktemp -d)" && [[ -d "$RC_TMP" ]] || malfunction "could not make a scratch dir" "check the disk and TMPDIR"
  trap 'rm -rf "$RC_TMP"' EXIT

  if [[ -z "$day" ]]; then recover_days_list "$subject"; return 0; fi
  recover_one "$subject" "$day" "$mode"
}

# run only when executed — a play sources this file and calls recover_main itself
if [[ "${BASH_SOURCE[0]}" == "$0" ]]; then
  recover_main "$@"
  exit $?
fi
