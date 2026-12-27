#!/usr/bin/env bash
######################################################################
# .what = the retention grain: the tags a snapshot carries, and the classes they name
#
# .why one home for the tag seams, the class transformers, the label step, the tag record,
#   the legacy marker, and the drift read. it loads after `ops` and `snapshots`, so an edit
#   here never moves the pack-rules digest and repacks no tree (the blueprint's file graph)
#
# .layer 3 of 4: it calls `ops` and `snapshots`, and no file below it. `grove.backup.sh`
#   loads it
######################################################################

######################################################################
# the tag seams — every tag call the backup makes, one function each
#
# .why each is its own function, as the s3 seam is: a play swaps them for a local record, so the
#   plan, the clock check, and the drift read all run for real. the one tag key is `ttl` (S20);
#   a tag write replaces the object's whole tag set, so each call names `ttl` alone
######################################################################

# .what = one object's `ttl` value into <out>: empty where the object carries no `ttl`
#   usage: grove_backup_tag_get <key> <out>      rc as grove_backup_aws (6 = the key is absent)
grove_backup_tag_get() {
  local key="$1" out="$2" raw rc
  raw="$(mktemp)" || return 1
  grove_backup_aws s3:GetObjectTagging "$raw" s3api get-object-tagging \
    --bucket "$GROVE_BACKUP_BUCKET" --key "$key" \
    --query "TagSet[?Key=='ttl'].Value | [0]" --output text
  rc=$?
  [[ "$rc" -eq 0 ]] && { sed 's/^None$//' "$raw" >"$out"; }
  rm -f "$raw"
  return "$rc"
}

# .what = a tag write's scope check: this grove's bound, or, on the admin form alone, the grove's
#   whole prefix (the old lane too)
# .why the admin tier lets go a grove with no box over its whole prefix; a box's own pass writes
#   the bound alone. the admin form sets GROVE_BACKUP_TAG_SCOPE=grove-prefix, and the scope reaches
#   tags only: a put and a copy keep the bound assert [i008]
grove_backup_assert_in_tag_scope() {
  [[ "${GROVE_BACKUP_TAG_SCOPE:-bound}" == grove-prefix && "$1" == "grove=$GROVE_BACKUP_GROVE/"* ]] && return 0
  grove_backup_assert_in_bound "$1"
}

# .what = set one object's `ttl`; the key is checked to sit in this grove's tag scope first
#   usage: grove_backup_tag_set <key> <ttl>
grove_backup_tag_set() {
  local key="$1" ttl="$2"
  grove_backup_assert_in_tag_scope "$key" || return
  grove_backup_aws s3:PutObjectTagging /dev/null s3api put-object-tagging \
    --bucket "$GROVE_BACKUP_BUCKET" --key "$key" \
    --tagging "$(jq -cn --arg v "$ttl" '{TagSet: [{Key: "ttl", Value: $v}]}')"
}

# .what = set one `ttl` on each key a snapshot has, in the order given, and stop at the first fault
#   usage: grove_backup_tags_set <ttl> <key>...        rc of the first failed call, else 0
# .why a chain is tagged whole, base last (snapshot_keys_get's order): a crash between two calls
#   leaves the base untagged, so the next pass reads the snapshot unlabeled and tags it again
grove_backup_tags_set() {
  local ttl="$1" key
  shift
  for key in "$@"; do
    grove_backup_tag_set "$key" "$ttl" || return
  done
}

######################################################################
# the class transformers — pure: dates and words in, one word out, no clock, no i/o
######################################################################

# .what = the class of one snapshot, from the day it was put and the day its successor was
#   usage: grove_backup_retention_class_get <put day> <successor day|""> <storage class>
#   out:   keep · day · week · month        rc 2 = a day that reads as no date: unclassed
# .why a snapshot is classed by the span it covers, never by its age (i002, i003):
#   - no successor → `keep`: the newest is never dropped (i001)
#   - already in DEEP_ARCHIVE → `month`: s3 has archived it, and a restore waits on a thaw, so
#     a `day` or `week` tag would expire the one copy the archive made costly to lay
#   - the successor falls in a later month → `month`; else in a later iso week → `week`; else `day`
# .why the clock is never read: a re-run writes the same class, so a retag is a no-op (i003)
# "same week" is the iso week, monday first, in utc (F15)
grove_backup_retention_class_get() {
  local put="$1" successor="$2" storage="$3"
  [[ "$put" =~ ^[0-9]{4}-[0-9]{2}-[0-9]{2}$ ]] && date -u -d "$put" +%F >/dev/null 2>&1 || return 2
  [[ -z "$successor" ]] && { printf keep; return 0; }
  [[ "$successor" =~ ^[0-9]{4}-[0-9]{2}-[0-9]{2}$ ]] && date -u -d "$successor" +%F >/dev/null 2>&1 || return 2
  [[ "$storage" == DEEP_ARCHIVE ]] && { printf month; return 0; }
  [[ "$(date -u -d "$put" +%Y-%m)" != "$(date -u -d "$successor" +%Y-%m)" ]] && { printf month; return 0; }
  [[ "$(date -u -d "$put" +%G-W%V)" != "$(date -u -d "$successor" +%G-W%V)" ]] && { printf week; return 0; }
  printf day
}

# .what = the value a class writes into the `ttl` tag, by what the subject is
#   usage: grove_backup_retention_tag_value_get <class> <files|chain>
# .why a chain's `day` and `week` carry their own values (`day.chain`, `week.chain`): its objects
#   are put over up to 21 days and s3 counts an expiry from each put, so the chain's own tag
#   carries the margin and the files windows stay exact (S20)
grove_backup_retention_tag_value_get() {
  local class="$1" kind="$2"
  [[ "$kind" == chain && ( "$class" == day || "$class" == week ) ]] && { printf '%s.chain' "$class"; return 0; }
  printf '%s' "$class"
}

# .what = is this snapshot legacy: put before the grant's first tag landed? rc 0 = yes
#   usage: grove_backup_snapshot_is_legacy <known tag|""> <lastmod> <marker day|"">
# .why a legacy snapshot is the migrate's alone (F36): the label step never classes it. an
#   absent marker reads legacy, so the pass retains what it cannot place (i007)
grove_backup_snapshot_is_legacy() {
  local tag="$1" lastmod="$2" marker="$3" mod_day
  [[ -z "$tag" ]] || return 1
  [[ -n "$marker" ]] || return 0
  mod_day="$(date -u -d "$lastmod" +%F 2>/dev/null)" || return 0
  [[ "$mod_day" < "$marker" ]]
}

# .what = what to do with one snapshot's tag, from the bucket's tag and the planned one
#   usage: grove_backup_retention_tag_write_decision_get <bucket tag|""> <planned>
#   out:   skip (they agree) · adopt (the bucket's `migrate` stands) · write
# .why the bucket's tag wins where it says `migrate`: that value is a one-time release the
#   grant itself guards, so no pass rewrites it (i004's twin). any other disagreement is the
#   plan's to correct, by its dates (a stray `day` on a month snapshot is set to `month`)
grove_backup_retention_tag_write_decision_get() {
  local bucket="$1" planned="$2"
  [[ "$bucket" == "$planned" ]] && { printf skip; return 0; }
  [[ "$bucket" == migrate ]] && { printf adopt; return 0; }
  printf write
}

# .what = the pass's exit and status word, from the facts the loop collected
#   usage: grove_backup_run_verdict_get <backups failed 0|1> <tag fault 0|1> <clock off 0|1> <declined 0|1> <declined days> <tags landed once 0|1>
#   out:   "<exit><TAB><glyph><TAB><causes>"  causes: comma-joined, in the order named
# .why one site picks the exit (F45): 💥 exit 1 (a backup failed, or a tag call faulted) over
#   ✋ exit 2 (the box clock is off; or a decline past 7 days after a tag has landed once) over
#   🌙 exit 0 (a decline within its window, or none ever landed: the red window) over ✓ exit 0.
#   every backup still lands: a retention cause may fail the unit, never a backup
grove_backup_run_verdict_get() {
  local failed="$1" fault="$2" clock="$3" declined="$4" days="$5" landed="$6" causes=""
  [[ "$failed" -eq 1 ]] && causes="backup"
  [[ "$fault" -eq 1 ]] && causes="${causes:+$causes,}fault"
  [[ -n "$causes" ]] && { printf '1\t💥\t%s' "$causes"; return 0; }
  [[ "$clock" -eq 1 ]] && causes="clock"
  [[ "$declined" -eq 1 && "$landed" -eq 1 && "$days" -gt 7 ]] && causes="${causes:+$causes,}decline"
  [[ -n "$causes" ]] && { printf '2\t✋\t%s' "$causes"; return 0; }
  [[ "$declined" -eq 1 ]] && { printf '0\t🌙\tdecline'; return 0; }
  printf '0\t✓\t'
}

# .what = each put key whose key day differs from its `lastmod` day, past the midnight edge
#   usage: grove_backup_clock_skew_keys_get <file of the keys this step put>   (list lines on stdin)
# .why a put's key day comes from the box clock and its `lastmod` from s3's: a clock ahead or
#   behind shows as a day apart. the edge: a put within 10 minutes of a utc midnight may differ
#   by a day with a true clock, so it is never named
grove_backup_clock_skew_keys_get() {
  local puts="$1" key lastmod class key_day mod_day secs
  while IFS=$'\t' read -r key lastmod class; do
    grep -qxF -- "$key" "$puts" 2>/dev/null || continue
    key_day="$(grove_backup_key_day "$key")"
    mod_day="$(date -u -d "$lastmod" +%F 2>/dev/null)" || continue
    [[ "$key_day" == "$mod_day" ]] && continue
    secs="$(( $(date -u -d "$lastmod" +%s) % 86400 ))"
    [[ "$secs" -lt 600 || "$secs" -gt $(( 86400 - 600 )) ]] && continue
    printf '%s\n' "$key"
  done
}

######################################################################
# the label step — each snapshot of a subject carries the class its dates earn
######################################################################

# .what = the tag record of one subject: "<when><TAB><ttl>" per snapshot the bucket is known to carry
# .why a skip sends no tag call (F41): a snapshot whose recorded tag equals its planned tag is never
#   read or written again. the record is a cache, never the truth: a drift read corrects it
grove_backup_retention_record_file() { printf '%s/tags/%s.tsv' "$(grove_backup_state_dir)" "$(grove_backup_mark_id "$1")"; }

# .what = one tag into the record of a subject: the record names what the bucket is known to carry
#   usage: grove_backup_retention_record_set <subject> <when> <ttl>
# .why the one write into the record outside the label step: the migrate tags a legacy snapshot, and
#   the next pass must read the new tag, never the `legacy` it recorded before
grove_backup_retention_record_set() {
  local record
  record="$(grove_backup_retention_record_file "$1")"
  mkdir -p "$(dirname "$record")" \
    && printf '%s\t%s\n' "$2" "$3" >>"$record" \
    || { echo "💥 MalfunctionError: could not write the tag record $record" >&2; return 1; }
}

# .what = the day the grant's first tag landed, or empty: the legacy line (i007)
grove_backup_retention_marker_get() { cat "$(grove_backup_state_dir)/since.txt" 2>/dev/null; }

# .what = say the first tag landed today, once: the line that splits legacy from labeled (i007)
# .why a failed write names its path, since an absent marker reads every older snapshot legacy
grove_backup_retention_marker_set() {
  local file
  file="$(grove_backup_state_dir)/since.txt"
  [[ -s "$file" ]] && return 0
  mkdir -p "$(dirname "$file")" \
    && date -u +%F >"$file" \
    || { echo "💥 MalfunctionError: could not write the legacy marker $file" >&2; return 1; }
}

# .what = the last day the daily drift read ran, or empty
grove_backup_retention_drift_day_get() { cat "$(grove_backup_state_dir)/tags/drift-day.txt" 2>/dev/null; }

# .what = say the drift read ran today; the pass calls it once its subjects all converged
# .why a pass that ended short of its subjects (a decline, a fault) leaves the day unwritten, so the next pass reads again
grove_backup_retention_drift_day_set() {
  mkdir -p "$(grove_backup_state_dir)/tags" \
    && date -u +%F >"$(grove_backup_state_dir)/tags/drift-day.txt" \
    || { echo "💥 MalfunctionError: could not write the drift day under $(grove_backup_state_dir)/tags" >&2; return 1; }
}

# .what = the lifecycle rules of the bucket, as the ids infra has on, into <out>; rc as grove_backup_aws
grove_backup_s3_lifecycle_get() {
  local out="$1"
  grove_backup_aws s3:GetLifecycleConfiguration "$out" s3api get-bucket-lifecycle-configuration \
    --bucket "$GROVE_BACKUP_BUCKET" \
    --query "Rules[?Status=='Enabled' && (Filter.Tag.Key=='ttl' || Filter.And.Tags[?Key=='ttl'])].ID" --output text
}

# .what = did the lifecycle read name an enabled retention rule? (the read's text on <file>; `None` or blank is no rule)
grove_backup_lifecycle_rules_are_on() {
  [[ -n "$(tr -d '[:space:]' <"$1" | sed 's/^None$//')" ]]
}

# .what = set GROVE_BACKUP_RULES_ON from an answered lifecycle read, and write the answer to <file>
#   usage: grove_backup_rules_on_record_set <lifecycle read file> <answer file>
grove_backup_rules_on_record_set() {
  GROVE_BACKUP_RULES_ON=false
  grove_backup_lifecycle_rules_are_on "$1" && GROVE_BACKUP_RULES_ON=true
  mkdir -p "$(dirname "$2")" \
    && printf '%s\n' "$GROVE_BACKUP_RULES_ON" >"$2" \
    || { echo "💥 MalfunctionError: could not write the rules answer $2" >&2; return 1; }
}

# .what = learn whether the retention rules are on, once a drift day; write `tags/rules-on.txt` only from a read that answered
# .why a read that could not answer (a denied grant, a fault) never writes false: `get` reads the last answer, so it never flips by time of day
#   out: GROVE_BACKUP_RULES_ON = true · false · null (the last answer, or null with none)
grove_backup_retention_rules_on_converge() {
  local file raw rc
  file="$(grove_backup_state_dir)/tags/rules-on.txt"
  GROVE_BACKUP_RULES_ON="$(cat "$file" 2>/dev/null)"
  [[ -n "$GROVE_BACKUP_RULES_ON" ]] || GROVE_BACKUP_RULES_ON=null
  [[ "$(grove_backup_retention_drift_day_get)" == "$(date -u +%F)" ]] && return 0
  raw="$(mktemp)" || { echo "💥 MalfunctionError: could not make a temp file for the lifecycle read" >&2; return 1; }
  grove_backup_s3_lifecycle_get "$raw"; rc=$?
  [[ "$rc" -eq 0 ]] && grove_backup_rules_on_record_set "$raw" "$file"
  rm -f "$raw"
  return 0
}

# .what = the retention facts of this pass into status.json, as one `retention` object
#   usage: grove_backup_retention_status_set <declined since day|"">
# .why status is a per-pass view: the durable facts (declined since, rules on) live in their own files and are read in each pass
grove_backup_retention_status_set() {
  local status next
  status="$(grove_backup_state_dir)/status.json"
  [[ -s "$status" ]] || return 0
  next="$(mktemp)" || { echo "💥 MalfunctionError: could not make a temp file for status.json" >&2; return 1; }
  jq --argjson labeled "${GROVE_BACKUP_RET_LABELED:-0}" --argjson corrected "${GROVE_BACKUP_RET_CORRECTED:-0}" \
     --argjson adopted "${GROVE_BACKUP_RET_ADOPTED:-0}" --argjson retired "${GROVE_BACKUP_RET_RETIRED:-0}" \
     --arg since "$1" --arg rules "${GROVE_BACKUP_RULES_ON:-null}" \
     '. + { retention: { labeled: $labeled, corrected: $corrected, adopted: $adopted, retired: $retired,
        declined_since: (if $since == "" then null else $since end), rules_on: ($rules | if . == "true" then true elif . == "false" then false else null end) } }' \
     "$status" >"$next" || { rm -f "$next"; echo "💥 MalfunctionError: could not write the retention facts into status.json" >&2; return 1; }
  mv -f "$next" "$status"
}

# .what = the snapshots of one subject, from list lines on stdin → "<when><TAB><put day><TAB><lastmod><TAB><class>"
#   in the restore's own rank, the last line the restore's newest (i001). a files subject names its
#   day and ranks as grove_backup_units_latest does: put day, then `lastmod`, then the key. a chain
#   names its stamp and ranks by stamp, as grove_backup_chain_segs does, and counts only if its base
#   (seg=0000) landed
grove_backup_retention_snapshots_get() {
  local subject="$1" key lastmod storage when put rank
  while IFS=$'\t' read -r key lastmod storage; do
    grove_backup_key_is_snapshot "$key" || continue
    when=""; rank=""
    [[ "$key" == */"$subject"/date=*.tar.gz ]] && { when="${key##*/date=}"; when="${when%.tar.gz}"; }
    [[ "$key" == */"$subject"/chain=*/seg=0000.tar.gz ]] && { when="${key#*/"$subject"/chain=}"; when="${when%%/*}"; }
    [[ -n "$when" ]] || continue
    put="$(grove_backup_put_date_get "$key" "$lastmod")"
    if [[ "$when" == *T* ]]; then rank="$when"; else rank="$put $lastmod $when"; fi
    printf '%s\t%s\t%s\t%s\t%s\n' "$rank" "$when" "$put" "$lastmod" "${storage:-STANDARD}"
  done | LC_ALL=C sort -t$'\t' -k1,1 | cut -f2-
}

# .what = the keys of <list> put today or yesterday, whose key day is the day of their own put (the clock check reads these)
# .why a files key is put on its key day, and a chain's base (seg=0000) is put at its stamp. a later
#   segment of a chain is put days after the stamp, so its key day is no sign of the box clock
grove_backup_retention_recent_keys_get() {
  awk -F'\t' -v d1="$(date -u +%F)" -v d2="$(date -u -d yesterday +%F)" \
    'index($1, "date=" d1) || index($1, "date=" d2) || ($1 ~ /\/seg=0000\.tar\.gz$/ && (index($1, "chain=" d1) || index($1, "chain=" d2))) { print $1 }' "$1"
}

# .what = the tag a record file last names for <when>, or blank
#   usage: grove_backup_retention_known_tag_get <when> <record file>
grove_backup_retention_known_tag_get() {
  awk -F'\t' -v w="$1" '$1 == w { print $2 }' "$2" | tail -n 1
}

# .what = how many distinct whens the record names that the live file does not
#   usage: grove_backup_retention_retired_count_get <live file> <record file>
grove_backup_retention_retired_count_get() {
  awk -F'\t' 'NR == FNR { live[$1] = 1; next } !($1 in live) && !($1 in seen) { seen[$1] = 1; n++ } END { print n + 0 }' "$1" "$2"
}

# .what = the record lines whose when the live file names
#   usage: grove_backup_retention_record_live_get <live file> <record file>
grove_backup_retention_record_live_get() {
  awk -F'\t' 'NR == FNR { live[$1] = 1; next } $1 in live' "$1" "$2"
}

# .what = the class each snapshot of a subject earns, from its snapshots file (grove_backup_retention_snapshots_get's lines)
#   out: "<when><TAB><lastmod><TAB><class>", one per snapshot that earns a class
# .why a snapshot's class reads its successor's put day, so the successor read lives here, beside
#   grove_backup_retention_class_get, and the converge reads each entry by name
grove_backup_retention_snapshot_classes_get() {
  local when put lastmod storage next_put class i
  local -a snaps=()
  mapfile -t snaps <"$1"
  for (( i = 0; i < ${#snaps[@]}; i++ )); do
    IFS=$'\t' read -r when put lastmod storage <<<"${snaps[$i]}"
    IFS=$'\t' read -r _ next_put _ <<<"${snaps[$((i + 1))]:-}"
    class="$(grove_backup_retention_class_get "$put" "$next_put" "$storage")" || continue
    printf '%s\t%s\t%s\n' "$when" "$lastmod" "$class"
  done
}

# .what = label each snapshot of one subject with its class, from the bucket's own list
#   usage: grove_backup_retention_subject_converge <subject> <files|chain>
#   env:   GROVE_BACKUP_TAG_DECLINED=1 once a tag call was denied (set here, read by the pass);
#          GROVE_BACKUP_TAG_FAULT=1 on a fault; GROVE_BACKUP_TAG_LANDED=1 once a tag was written
# .why the last act of the step (F41): the put that just landed turns the prior newest from `keep`
#   into a class, so each step labels its own subject and a crash between the two converges at the
#   next step. never the newest: it has no successor, so it is `keep` and carries no expiry (i001)
# .why a denied call stops the pass's tag calls: the grant is the bucket's, and the pass retries it
#   once, never once per subject. every backup still lands: a tag fault never fails a put
GROVE_BACKUP_RETENTION_CAP=50
grove_backup_retention_subject_converge() {
  local subject="$1" kind="$2" tmp list snaps record marker when put lastmod storage succ class planned known bucket decision keys n=0 rc
  [[ "${GROVE_BACKUP_TAG_DECLINED:-0}" -eq 1 ]] && return 0
  local drift=0
  [[ "$(grove_backup_retention_drift_day_get)" != "$(date -u +%F)" ]] && drift=1
  tmp="$(mktemp -d)" || { GROVE_BACKUP_TAG_FAULT=1; return 1; }
  list="$tmp/list"; snaps="$tmp/snaps"; record="$(grove_backup_retention_record_file "$subject")"
  # no tag has landed yet: today is the line, so a snapshot put today is the first the pass labels
  marker="$(grove_backup_retention_marker_get)"
  [[ -n "$marker" ]] || marker="$(date -u +%F)"

  # a list denied (rc 3) is the decline, any other fault is a fault: never an empty live set
  grove_backup_s3_list "grove=$GROVE_BACKUP_GROVE/$GROVE_BACKUP_BOUND_INSIDE/$subject/" "$list"; rc=$?
  if [[ "$rc" -ne 0 ]]; then
    [[ "$rc" -eq 3 ]] && GROVE_BACKUP_TAG_DECLINED=1 || GROVE_BACKUP_TAG_FAULT=1
    rm -rf "$tmp"
    return 1
  fi
  grove_backup_retention_snapshots_get "$subject" <"$list" >"$snaps"
  mkdir -p "$(dirname "$record")" && : >>"$record" \
    || { echo "💥 MalfunctionError: could not open the tag record $record" >&2; GROVE_BACKUP_TAG_FAULT=1; rm -rf "$tmp"; return 1; }

  # the clock check: a snapshot put in the last two days whose key day differs from s3's lastmod day
  #   names a box clock that is off; the verdict reads the flag (F45)
  local recent="$tmp/recent"
  grove_backup_retention_recent_keys_get "$list" >"$recent"
  [[ -n "$(grove_backup_clock_skew_keys_get "$recent" <"$list")" ]] && GROVE_BACKUP_CLOCK_OFF=1

  local classes="$tmp/classes" recorded
  grove_backup_retention_snapshot_classes_get "$snaps" >"$classes"

  while IFS=$'\t' read -r -u 3 when lastmod class; do
    planned="$(grove_backup_retention_tag_value_get "$class" "$kind")"
    known="$(grove_backup_retention_known_tag_get "$when" "$record")"
    # on a drift day the bucket's tag is read again, so a tag set out of band is adopted or corrected
    [[ "$known" == "$planned" && "$drift" -eq 0 ]] && continue
    # a legacy snapshot read once stays the migrate's: its record says so, and the migrate's own tag write replaces it
    [[ "$known" == legacy && "$drift" -eq 0 ]] && continue
    [[ "$n" -ge "$GROVE_BACKUP_RETENTION_CAP" ]] && break

    # a malformed chain stays unlabeled, which keeps it: the cause is named, never dropped
    keys="$(grove_backup_snapshot_keys_get "$subject" "$when" <"$list" 2>"$tmp/keys.err")" \
      || { echo "🌙 $subject at $when stays unlabeled: $(head -n 1 "$tmp/keys.err")" >&2; continue; }
    bucket=""
    # the cap counts each snapshot whose tag calls begin, a read or a write alike (the daily drift read too)
    n=$((n + 1))
    # the last key is the base of a chain, tagged last: its tag says the whole snapshot was tagged
    grove_backup_tag_get "$(tail -n 1 <<<"$keys")" "$tmp/bucket"; rc=$?
    [[ "$rc" -eq 0 ]] && bucket="$(cat "$tmp/bucket")"
    [[ "$rc" -eq 3 ]] && { GROVE_BACKUP_TAG_DECLINED=1; break; }
    # the lifecycle expired the key after the list: the drift read retires it, so it is no fault
    [[ "$rc" -eq 6 ]] && continue
    [[ "$rc" -ne 0 ]] && { GROVE_BACKUP_TAG_FAULT=1; continue; }

    # a legacy snapshot is the migrate's alone: untagged and put before the first tag landed
    if grove_backup_snapshot_is_legacy "$bucket" "$lastmod" "$marker"; then
      [[ "$known" != legacy ]] && { grove_backup_retention_record_set "$subject" "$when" legacy || { GROVE_BACKUP_TAG_FAULT=1; continue; }; }
      continue
    fi
    decision="$(grove_backup_retention_tag_write_decision_get "$bucket" "$planned")"
    [[ "$decision" == adopt ]] && GROVE_BACKUP_RET_ADOPTED=$(( ${GROVE_BACKUP_RET_ADOPTED:-0} + 1 ))
    if [[ "$decision" == write ]]; then
      [[ -n "$bucket" ]] && GROVE_BACKUP_RET_CORRECTED=$(( ${GROVE_BACKUP_RET_CORRECTED:-0} + 1 ))
      [[ -z "$bucket" ]] && GROVE_BACKUP_RET_LABELED=$(( ${GROVE_BACKUP_RET_LABELED:-0} + 1 ))
      mapfile -t keyarr <<<"$keys"
      grove_backup_tags_set "$planned" "${keyarr[@]}"; rc=$?
      [[ "$rc" -eq 3 ]] && { GROVE_BACKUP_TAG_DECLINED=1; break; }
      [[ "$rc" -ne 0 ]] && { GROVE_BACKUP_TAG_FAULT=1; continue; }
      GROVE_BACKUP_TAG_LANDED=1
      grove_backup_retention_marker_set || { GROVE_BACKUP_TAG_FAULT=1; continue; }
    fi
    recorded="$planned"
    [[ "$decision" == adopt ]] && recorded="$bucket"
    [[ "$known" != "$recorded" ]] && { grove_backup_retention_record_set "$subject" "$when" "$recorded" || { GROVE_BACKUP_TAG_FAULT=1; continue; }; }
  done 3<"$classes"
  # a drift day also retires each recorded snapshot the bucket no longer lists (the lifecycle expired it)
  if [[ "$drift" -eq 1 && "${GROVE_BACKUP_TAG_FAULT:-0}" -eq 0 ]]; then
    cut -f1 "$snaps" >"$tmp/live"
    local gone
    gone="$(grove_backup_retention_retired_count_get "$tmp/live" "$record")"
    if [[ "$gone" -gt 0 ]]; then
      grove_backup_retention_record_live_get "$tmp/live" "$record" >"$tmp/record.next" \
        && cat "$tmp/record.next" >"$record"
      GROVE_BACKUP_RET_RETIRED=$(( ${GROVE_BACKUP_RET_RETIRED:-0} + gone ))
    fi
  fi
  rm -rf "$tmp"
  return 0
}
