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

######################################################################
# .what = one attempt at one unit
# rc: 0 put · 1 skipped (quiet, or the same bytes) · 2 failed, retry-worthy · 3 denied ·
#     4 its bytes do not fit the disk (named; a retry cannot cure it)
#
# .the order of the checks, cheapest first
#   1. quiet: its fingerprint matches its mark, and no file under it changed since
#      the mark — no pack, no further aws call
#   2. the same bytes as its mark — no further aws call
#   both count a mark only while the bucket's index, read once per run, still has
#   the key the mark vouches for: a deleted object is put again, never trusted
#   3. the same bytes as its latest object (a mark lost with the agent dir) — one head
#   4. else, the put
######################################################################
grove_backup_unit_once() {
  local kind="$1" path="$2" unit="$3" tmp="$4" index="$5"
  local out="$tmp/unit.tar.gz" sha latest facts sha_latest rc key mark mark_checked mark_key checked kb stale why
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
  # a unit of plain files streams to one gz, then unpacks once for the admit: twice its
  #   bytes, at most, must leave the floor free
  if grove_backup_unit_is_files "$kind"; then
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
    GROVE_BACKUP_UNIT_BYTES="$(stat -c %s "$out" 2>/dev/null || echo 0)"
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
# .what = name one unit's or one chain's outcome, with its bytes, and add its bytes to the pass
# usage: grove_backup_pass_note <name> <rc> <bytes> <label> <failures file>
# rc 0 = put · 1 = skipped · 2 = failed (named, in failures) · 3 = denied: the pass stops
# .why the bytes beside each put: a count alone read as health for weeks while each pass
#   moved ~11 GB; the bytes make the next waste read at a glance
######################################################################
grove_backup_pass_note() {
  local name="$1" rc="$2" bytes="${3:-0}" label="$4" failures="$5"
  case "$rc" in
    0)
      GROVE_BACKUP_PASS_BYTES=$(( ${GROVE_BACKUP_PASS_BYTES:-0} + bytes ))
      echo "   + $name · ${label:+$label · }$(grove_backup_bytes_human "$bytes")"
      [[ -n "${GROVE_BACKUP_PASS_PUTS:-}" ]] && printf '%s\t%s\n' "$bytes" "$name" >>"$GROVE_BACKUP_PASS_PUTS"
      return 0 ;;
    1) return 1 ;;
    3) return 3 ;;
  esac
  echo "   ✗ $name · $GROVE_BACKUP_PACK_WHY" >&2
  jq -nc --arg unit "$name" --arg kind "$([[ "$rc" -eq 4 ]] && echo disk || echo unit)" --arg why "$GROVE_BACKUP_PACK_WHY" \
    '{ unit: $unit, kind: $kind, why: $why }' >>"$failures"
  return 2
}

######################################################################
# .what = the chain of one unit, if it has one: one segment of what moved, one retry
# rc: as grove_backup_chain_once; 1 also where the unit has no chain
# .why after the unit: a restore lays the tree, then its chain, so the tree lands first
######################################################################
grove_backup_chain_step() {
  local kind="$1" path="$2" unit="$3" tmp="$4" index="$5" line cu dir attempt rc=1 root=""
  line="$(grove_backup_unit_chain "$kind" "$unit" "$path")"
  [[ -n "$line" ]] || return 1
  IFS=$'\t' read -r cu dir <<<"$line"
  GROVE_BACKUP_CHAIN_UNIT="$cu"
  # a tree's chain skips each path git tracks: that is work, and rides in the tree unit (F8)
  [[ "$kind" == clone || "$kind" == worktree ]] && root="$path"
  for attempt in 1 2; do
    GROVE_BACKUP_PACK_WHY=""
    grove_backup_chain_once "$cu" "$dir" "$tmp" "$index" "$root"
    rc=$?
    [[ "$rc" -ne 2 ]] && break
    [[ "$attempt" -eq 1 ]] && echo "   ↻ $cu · $GROVE_BACKUP_PACK_WHY · retry once"
  done
  return "$rc"
}

######################################################################
# .what = back up one subject: its unit, then its chain, one retry each, the outcome named
# usage: grove_backup_unit_step <kind> <path> <subject> <tmp> <index>
# rc: 0 put (the unit or its chain) · 1 skipped (both) · 2 failed (named in <tmp>/failures.json) ·
#     3 denied: the pass stops
# .why one function, so the timer pass and `git.tree.backup` run the same step
# .why a subject counts ONCE, its chain with it: put if either put, skipped if both did, so
#   put + skipped + failed still sums to the subjects the walk named
######################################################################
grove_backup_unit_step() {
  local kind="$1" path="$2" unit="$3" tmp="$4" index="$5"
  local failures="$tmp/failures.json" attempt rc u_out=1 c_out=1

  # a unit the restore would refuse is no backup: name it now, never ✓ over it
  if ! grove_backup_unit_is_valid "$unit"; then
    GROVE_BACKUP_PACK_WHY="its dir name is outside what a restore reads ([A-Za-z0-9._@+-]); rename the dir"
    echo "   ✗ $unit · $GROVE_BACKUP_PACK_WHY" >&2
    jq -nc --arg unit "$unit" --arg why "$GROVE_BACKUP_PACK_WHY" '{ unit: $unit, kind: "name", why: $why }' >>"$failures"
    return 2
  fi

  # `~/.claude` rides as a chain alone: no files unit beside it
  if ! grove_backup_unit_rides_as_chain "$unit"; then
    for attempt in 1 2; do
      GROVE_BACKUP_PACK_WHY=""
      GROVE_BACKUP_UNIT_BYTES=0
      grove_backup_unit_once "$kind" "$path" "$unit" "$tmp" "$index"
      rc=$?
      [[ "$rc" -ne 2 ]] && break
      [[ "$attempt" -eq 1 ]] && echo "   ↻ $unit · $GROVE_BACKUP_PACK_WHY · retry once"
    done
    grove_backup_scratch_clear "$tmp/unit.tar.gz" "$tmp"/unit.tar.gz.* "$tmp/pack"

    # a tree whose origin did not answer is named and counted, put or skipped alike
    if [[ "$rc" -le 1 && "$(grove_backup_mark_get "$unit" origin_checked)" == false ]]; then
      GROVE_BACKUP_ORIGIN_UNCHECKED=$((GROVE_BACKUP_ORIGIN_UNCHECKED + 1))
      [[ "$rc" -eq 1 ]] && echo "   ⚠️ $unit · origin did not answer; packs again next pass"
    fi
    grove_backup_pass_note "$unit" "$rc" "$GROVE_BACKUP_UNIT_BYTES" "" "$failures"
    u_out=$?
    [[ "$u_out" -eq 3 ]] && return 3
  fi

  # its chain, after it: the conversations of a tree, or `~/.claude` itself
  GROVE_BACKUP_CHAIN_UNIT=""
  grove_backup_chain_step "$kind" "$path" "$unit" "$tmp" "$index"
  rc=$?
  if [[ -n "$GROVE_BACKUP_CHAIN_UNIT" ]]; then
    grove_backup_pass_note "$GROVE_BACKUP_CHAIN_UNIT" "$rc" "$GROVE_BACKUP_CHAIN_BYTES" "$GROVE_BACKUP_CHAIN_LABEL" "$failures"
    c_out=$?
    [[ "$c_out" -eq 3 ]] && return 3
  fi

  # label its subject, the last act: the put just made turns the prior newest into a class (F41).
  # a tag fault or a denied grant never fails the backup; the pass verdict names it
  # off unless the pass opts in: a play that swaps the s3 seam for a local dir never reaches a tag call
  if [[ "${GROVE_BACKUP_RETENTION:-0}" -eq 1 ]]; then
    grove_backup_unit_rides_as_chain "$unit" || grove_backup_retention_subject_converge "$unit" files
    [[ -n "$GROVE_BACKUP_CHAIN_UNIT" ]] && grove_backup_retention_subject_converge "$GROVE_BACKUP_CHAIN_UNIT" chain
  fi

  [[ "$u_out" -eq 2 || "$c_out" -eq 2 ]] && return 2
  [[ "$u_out" -eq 0 || "$c_out" -eq 0 ]] && return 0
  return 1
}
