#!/usr/bin/env bash
######################################################################
# .what = the tree-backup grain: the one-subject step the pass and `git.tree.backup` share
#
# .why one home for the step, since the timer pass and a by-hand backup of one tree must
#   run the same code. it loads after `ops`, so an edit here repacks no tree (the pack-rules
#   digest covers `ops` alone)
#
# .layer 4 of 4: it calls `ops` and `snapshots`, and no file of the agent. `grove.backup.sh`
#   loads it
######################################################################

# .what = the packed size past which a pass puts a subject once a day at most
# .why a live conversation moves every pass, and it goes up whole: a few of several GB each would take
#   the box's cores and wire all day, for hours of a day the next day's file carries anyway
GROVE_BACKUP_DAILY_PAST_BYTES=1073741824

######################################################################
# .what = one attempt at one unit
# rc: 0 put · 1 skipped (quiet, or the same bytes) · 2 failed, retry-worthy · 3 denied ·
#     4 its bytes do not fit the disk (named; a retry cannot cure it)
#
# .the order of the checks, cheapest first
#   1. quiet: its fingerprint matches its mark, and no file under it changed since
#      the mark — no pack, no further aws call. next to it, one that moved, whose object of
#      today weighs past GROVE_BACKUP_DAILY_PAST_BYTES, is named and left for tomorrow
#   2. the same bytes as its mark — no further aws call
#   both count a mark only while the bucket's index, read once per run, still has
#   the key the mark vouches for: a deleted object is put again, never trusted
#   3. the same bytes as its latest object (a mark lost with the agent dir) — one head
#   4. else, the put
######################################################################
grove_backup_unit_once() {
  local kind="$1" path="$2" unit="$3" tmp="$4" index="$5"
  local out="$tmp/unit.tar.gz" sha latest facts sha_latest rc key mark mark_checked mark_key checked kb stale why heavy
  mark="$(grove_backup_mark_file "$unit")"
  mkdir -p "$tmp/pack" && chmod 700 "$tmp/pack" || return 2

  # a mark counts only while the object it vouches for is still the unit's LATEST: a restore
  #   reads the latest, so a mark on any other object would skip a unit the restore never sees
  mark_key=""
  # the mark's snapshot as the index names it now: a mark from before the move names the old
  #   address, and its twin in the bound still vouches for it
  grove_backup_mark_is_in_bucket "$unit" "$index" \
    && mark_key="$(grove_backup_index_key_of "$index" "$(grove_backup_mark_get "$unit" key)")"
  latest="$(grove_backup_units_latest_field "$tmp/latest" "$unit" key)"
  [[ -n "$mark_key" && "$mark_key" != "$latest" ]] && mark_key=""

  # a latest object at the refresh age skips every shortcut and is put again, so a live
  #   unit never ages into the archive the grant locks camper out of (S8)
  stale=""
  [[ -n "$latest" ]] && grove_backup_key_is_stale "$latest" && { stale=true; mark_key=""; }

  # 1. quiet
  UNIT_BEGAN="$(grove_backup_now_precise)"
  UNIT_FP="$(grove_backup_unit_fingerprint "$kind" "$path")"
  mark_checked="$(grove_backup_mark_get "$unit" origin_checked)"
  if [[ -n "$mark_key" && "$(grove_backup_mark_get "$unit" fingerprint)" == "$UNIT_FP" && "$mark_checked" == true ]] \
     && ! grove_backup_unit_moved_since "$path" "${mark%.json}.stamp" "$(grove_backup_unit_class "$kind")"; then
    grove_backup_mark_set "$unit" "$UNIT_BEGAN" "$(grove_backup_mark_get "$unit" sha)" "$UNIT_FP" true "$mark_key"
    return 1
  fi

  # 1b. a heavy one that moved, already put today: named, and left for tomorrow
  if [[ -n "$latest" && "$(grove_backup_key_day "$latest")" == "$(grove_backup_today)" ]]; then
    heavy="$(grove_backup_units_latest_field "$tmp/latest" "$unit" size)"
    if [[ "${heavy:-0}" -gt "$GROVE_BACKUP_DAILY_PAST_BYTES" ]]; then
      echo "   · $unit · moved, and left for tomorrow: $(grove_backup_bytes_human "$heavy") went up today already"
      return 1
    fi
  fi

  # why the quiet check did not skip it: named once, journaled beside the put
  why="no mark"
  [[ -n "$mark_key" ]] && why="git facts or rules moved"
  [[ -n "$stale" ]] && why="latest object at the refresh age"
  if [[ -n "$mark_key" && "$(grove_backup_mark_get "$unit" fingerprint)" == "$UNIT_FP" && "$mark_checked" == true ]]; then
    why="moved: $(grove_backup_unit_moved_path "$path" "${mark%.json}.stamp" "$(grove_backup_unit_class "$kind")")"
  fi

  # the pack
  checked=true
  rm -f "$out.sha"
  # a file a freeze packed goes up as it is: it was proven before the crew's dir was taken
  if [[ "$kind" == packed ]]; then
    ln -sfT -- "$path" "$out" && gzip -dc -- "$path" 2>/dev/null | sha256sum | cut -c1-64 >"$out.sha" && [[ "${PIPESTATUS[0]}" -eq 0 ]] \
      || { GROVE_BACKUP_PACK_WHY="its packed file could not be read: $path"; return 2; }
  fi
  # a unit of plain files streams to one gz, then unpacks once for the admit: twice its
  #   bytes, at most, must leave the floor free
  if [[ "$kind" != packed ]] && grove_backup_unit_is_files "$kind"; then
    kb="$(du -sk "$path" 2>/dev/null | cut -f1)"
    grove_backup_disk_fits "$tmp" "$(( 2 * ${kb:-0} ))" \
      || { GROVE_BACKUP_PACK_WHY="disk · $GROVE_BACKUP_DISK_WHY"; return 4; }
    grove_backup_pack_home "$(grove_backup_seat_home)" "$path" "$out" "$kind" || return 2
  fi
  if ! grove_backup_unit_is_files "$kind"; then
    GROVE_BACKUP_ORIGIN_CHECKED=true
    grove_backup_pack_tree_settled "$kind" "$path" "$out" "$tmp"
    rc=$?
    [[ "$rc" -eq 4 ]] && return 4
    [[ "$rc" -eq 0 ]] || return 2
    checked="$GROVE_BACKUP_ORIGIN_CHECKED"
  fi
  sha="$(cat "$out.sha" 2>/dev/null)"
  [[ -n "$sha" ]] || { GROVE_BACKUP_PACK_WHY="the pack wrote no hash"; return 2; }

  # 2. the same bytes as its mark
  if [[ -n "$mark_key" && "$sha" == "$(grove_backup_mark_get "$unit" sha)" ]]; then
    grove_backup_mark_set "$unit" "$UNIT_BEGAN" "$sha" "$UNIT_FP" "$checked" "$mark_key"
    return 1
  fi

  # 3. the same bytes as its latest object, of any date short of the refresh age
  if [[ -n "$latest" && -z "$stale" ]]; then
    facts="$tmp/head"
    grove_backup_s3_head "$latest" "$facts"
    rc=$?
    [[ "$rc" -eq 3 ]] && return 3
    if [[ "$rc" -ne 0 && "$rc" -ne 6 ]]; then
      GROVE_BACKUP_PACK_WHY="its latest object could not be read: $GROVE_BACKUP_AWS_ERR"
      return 2
    fi
    sha_latest="$(cut -f1 "$facts" 2>/dev/null)"
    if [[ "$rc" -eq 0 && "$sha_latest" == "$sha" ]]; then
      grove_backup_mark_set "$unit" "$UNIT_BEGAN" "$sha" "$UNIT_FP" "$checked" "$latest"
      return 1
    fi
  fi

  # 4. the put — and its mark, the moment it lands
  key="$(grove_backup_key "$GROVE_BACKUP_GROVE" "$unit" "$(grove_backup_today)")"
  grove_backup_s3_put "$out" "$key" "$sha"
  rc=$?
  if [[ "$rc" -eq 0 ]]; then
    GROVE_BACKUP_UNIT_BYTES="$(stat -L -c %s "$out" 2>/dev/null || echo 0)"
    echo "   ↳ $unit · put because: $why"
    grove_backup_mark_set "$unit" "$UNIT_BEGAN" "$sha" "$UNIT_FP" "$checked" "$key"
    [[ "$checked" == false ]] && echo "   ⚠️ $unit · origin did not answer; packed against this box's view of origin, packs again next pass"
    return 0
  fi
  [[ "$rc" -eq 3 ]] && return 3
  GROVE_BACKUP_PACK_WHY="the put failed: $GROVE_BACKUP_AWS_ERR"
  return 2
}

######################################################################
# .what = back up one half of a subject, one retry, its fault named; its bytes join the pass's
# usage: grove_backup_half_step <kind> <path> <subject> <tmp> <index>
# rc 0 = put (its bytes in GROVE_BACKUP_UNIT_BYTES) · 1 = skipped · 2 = failed (named in
#   <tmp>/failures.json) · 3 = denied: the pass stops
# .why the bytes beside each put: a count alone read as health for weeks while each pass
#   moved ~11 GB; the bytes make the next waste read at a glance
######################################################################
grove_backup_half_step() {
  local kind="$1" path="$2" unit="$3" tmp="$4" index="$5" attempt rc
  for attempt in 1 2; do
    GROVE_BACKUP_PACK_WHY=""
    GROVE_BACKUP_UNIT_BYTES=0
    grove_backup_unit_once "$kind" "$path" "$unit" "$tmp" "$index"
    rc=$?
    [[ "$rc" -ne 2 ]] && break
    [[ "$attempt" -eq 1 ]] && echo "   ↻ $unit · $GROVE_BACKUP_PACK_WHY · retry once"
  done
  grove_backup_scratch_clear "$tmp/unit.tar.gz" "$tmp"/unit.tar.gz.* "$tmp/pack"
  case "$rc" in
    0)
      GROVE_BACKUP_PASS_BYTES=$(( ${GROVE_BACKUP_PASS_BYTES:-0} + GROVE_BACKUP_UNIT_BYTES ))
      [[ -n "${GROVE_BACKUP_PASS_PUTS:-}" ]] && printf '%s\t%s\n' "$GROVE_BACKUP_UNIT_BYTES" "$unit" >>"$GROVE_BACKUP_PASS_PUTS"
      return 0 ;;
    1) return 1 ;;
    3) return 3 ;;
  esac
  echo "   ✗ $unit · $GROVE_BACKUP_PACK_WHY" >&2
  jq -nc --arg unit "$unit" --arg kind "$([[ "$rc" -eq 4 ]] && echo disk || echo unit)" --arg why "$GROVE_BACKUP_PACK_WHY" \
    '{ unit: $unit, kind: $kind, why: $why }' >>"$tmp/failures.json"
  return 2
}

######################################################################
# .what = back up one subject: a tree's contribution, then its conversation; or a unit of plain files
# usage: grove_backup_unit_step <kind> <path> <subject> <tmp> <index>
# rc: 0 put (either half) · 1 skipped (both) · 2 failed (named in <tmp>/failures.json) ·
#     3 denied: the pass stops
#   sets GROVE_BACKUP_STEP_SAID: what went up, in words, for a caller that prints a line of its own
# .why one function, so the timer pass and `git.tree.backup` run the same step
# .why a tree counts ONCE, its conversation with it, on one line: put if either put, skipped if both
#   did, so put + skipped + failed still sums to the subjects the walk named
######################################################################
grove_backup_unit_step() {
  local kind="$1" path="$2" unit="$3" tmp="$4" index="$5" half_a=1 half_b=1 said="" label=""
  local talk="$unit/actors" has_talk="" talk_kind=conversation talk_path="$path/$GROVE_BACKUP_CONVERSATION_DIR_REL"

  # a unit the restore would refuse is no backup: name it now, never ✓ over it
  if ! grove_backup_unit_is_valid "$unit"; then
    GROVE_BACKUP_PACK_WHY="its dir name is outside what a restore reads ([A-Za-z0-9._@+-]); rename the dir"
    echo "   ✗ $unit · $GROVE_BACKUP_PACK_WHY" >&2
    jq -nc --arg unit "$unit" --arg why "$GROVE_BACKUP_PACK_WHY" '{ unit: $unit, kind: "name", why: $why }' >>"$tmp/failures.json"
    return 2
  fi
  grove_backup_unit_is_files "$kind" || { label="contribution "; grove_backup_tree_has_conversation "$path" && has_talk=yes; }
  # a crew at cold: its two halves are two files already
  if [[ "$kind" == packed ]]; then
    label="contribution " talk_kind=packed talk_path="$path/conversation.tar.gz" path="$path/contribution.tar.gz"
    [[ -f "$talk_path" ]] && has_talk=yes
  fi

  grove_backup_half_step "$kind" "$path" "$unit" "$tmp" "$index"
  half_a=$?
  [[ "$half_a" -eq 0 ]] && said=" · $label$(grove_backup_bytes_human "$GROVE_BACKUP_UNIT_BYTES")"
  # a tree whose origin did not answer is named and counted, put or skipped alike
  if [[ "$half_a" -le 1 && "$(grove_backup_mark_get "$unit" origin_checked)" == false ]]; then
    GROVE_BACKUP_ORIGIN_UNCHECKED=$((GROVE_BACKUP_ORIGIN_UNCHECKED + 1))
    [[ "$half_a" -eq 1 ]] && echo "   ⚠️ $unit · origin did not answer; packs again next pass"
  fi

  if [[ -n "$has_talk" && "$half_a" -ne 3 ]]; then
    grove_backup_half_step "$talk_kind" "$talk_path" "$talk" "$tmp" "$index"
    half_b=$?
    [[ "$half_b" -eq 0 ]] && said="$said · conversation $(grove_backup_bytes_human "$GROVE_BACKUP_UNIT_BYTES")"
  fi
  [[ -n "$said" ]] && echo "   + $unit$said"
  GROVE_BACKUP_STEP_SAID="${said# · }"
  [[ "$half_a" -eq 3 || "$half_b" -eq 3 ]] && return 3

  # label its subject, the last act: the put just made turns the prior newest into a class (F41).
  # a tag fault or a denied grant never fails the backup; the pass verdict names it
  # off unless the pass opts in: a play that swaps the s3 seam for a local dir never reaches a tag call
  if [[ "${GROVE_BACKUP_RETENTION:-0}" -eq 1 ]]; then
    grove_backup_retention_subject_converge "$unit"
    [[ -n "$has_talk" ]] && grove_backup_retention_subject_converge "$talk"
  fi

  [[ "$half_a" -eq 2 || "$half_b" -eq 2 ]] && return 2
  [[ "$half_a" -eq 0 || "$half_b" -eq 0 ]] && return 0
  return 1
}