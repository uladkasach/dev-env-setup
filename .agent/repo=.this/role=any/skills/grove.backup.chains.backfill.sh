#!/usr/bin/env bash
######################################################################
# .what = turn each chain in the bucket into one whole file at its own last day, prove it, then let
#   the chains go
#
# .who loads it: `git.grove.backup.backfill --what chains`. it goes with `grove.backup.chains.sh`, once
#   the bucket reads zero chains
#
# .the receipts, one line per act, in the box's records dir (`chains.receipts.tsv`):
#   <verb> <subject> <stamp> <key> <sha> <at> <why>
#     began     about to put these bytes at this key: a run cut mid-put knows its own file by the hash
#     whole     the file is in the bucket, and lays the same as the chain
#     covered   that day has a newer file already, a pass's own
#     short     the chain has a break: what lays ahead of it is in the file; <why> names the break
#     none      the chain lays naught; <why> names the cause
#
# .load it after grove.backup.chains.sh and git.tree.operations.sh, which has `constraint` and `malfunction`
######################################################################

# .what = the receipts file, on this box
chains_receipts_file() { printf '%s/chains.receipts.tsv' "$(grove_backup_state_dir)"; }

######################################################################
# .what = each chain a list names, oldest first, with where it breaks
#   in:  "key<TAB>lastmod<TAB>class<TAB>size", on stdin
#   out: "stamp<TAB>subject<TAB>through<TAB>last<TAB>bytes<TAB>next"
#          through = the last segment before the first gap (-1 = no base) · last = its highest segment
#          next = the stamp of this subject's next chain, or `-`
# .why pure: a gap is a fact of the keys alone, so the plan names each one with no read of a segment
######################################################################
chains_of() {
  awk -F'\t' -v bound="$GROVE_BACKUP_BOUND_INSIDE/" '
    { k = $1; sub(/^grove=[^\/]*\//, "", k)
      if (index(k, bound) == 1) k = substr(k, length(bound) + 1); else if (k ~ /^bound=/) next
      if (k !~ /\/chain=[^\/]*\/seg=[0-9][0-9][0-9][0-9]\.tar\.gz$/) next
      at = match(k, /\/chain=/); subject = substr(k, 1, at - 1); rest = substr(k, at + 7)
      split(rest, part, "/"); id = part[1] "\t" subject; seg = substr(part[2], 5, 4) + 0
      seen[id, seg] = 1; ids[id] = 1; bytes[id] += $4
      if (!(id in last) || seg > last[id]) last[id] = seg }
    END { for (id in ids) { n = 0; while ((id, n) in seen) n++
      print id "\t" n - 1 "\t" last[id] "\t" bytes[id] + 0 } }' \
    | LC_ALL=C sort -t$'\t' -k2,2 -k1,1r \
    | awk -F'\t' '{ print $0 "\t" ($2 == subject ? next_at : "-"); subject = $2; next_at = $1 }' \
    | LC_ALL=C sort -t$'\t' -k1,1 -k2,2
}

# .what = each chain with a gap, from chains_of lines on stdin
chains_gaps_of() { awk -F'\t' '$3 != $4'; }

# .what = when one segment was put, from a list file
#   usage: chains_segment_at <list file> <subject> <stamp> <seg as an integer>
chains_segment_at() {
  awk -F'\t' -v tail="/$2/chain=$3/seg=$(printf '%04d' "$4").tar.gz" \
    'substr($1, length($1) - length(tail) + 1) == tail { print $2; exit }' "$1"
}

# .what = the day a chain's file stands at: the day of the last segment it lays
#   usage: chains_day_get <when that segment was put> <next chain's stamp|->
# .why no later than the next chain's start: a copy into the bound stamps a segment anew, so its
#   `lastmod` may name the day of the move
chains_day_get() {
  local day="${1:0:10}" limit="${2:0:10}"
  [[ "$2" != - && "$limit" < "$day" ]] && day="$limit"
  printf '%s' "$day"
}

# .what = may this chain's file be put at its day?
#   usage: chains_put_decision_get <sha> <sha there|""> <there put at> <chain's last put at> <ours yes|"">
#   out:   same (these bytes are there) · covered (a pass's newer file is there) · put
# .why "ours" is asked by hash: a file this backfill put for an earlier chain of that day carries
#   today's stamp, yet it is older than this chain
chains_put_decision_get() {
  local sha="$1" there="$2" there_at="$3" chain_at="$4" ours="$5"
  [[ -z "$there" ]] && { printf put; return 0; }
  [[ "$there" == "$sha" ]] && { printf same; return 0; }
  [[ -n "$ours" ]] && { printf put; return 0; }
  [[ "$there_at" > "$chain_at" ]] && { printf covered; return 0; }
  printf put
}

# .what = write one receipt
chains_receipt_set() { # <verb> <subject> <stamp> <key> <sha> <why>
  printf '%s\t%s\t%s\t%s\t%s\t%s\t%s\n' "$1" "$2" "$3" "$4" "$5" "$(grove_backup_now)" "$6" >>"$(chains_receipts_file)" \
    || malfunction "could not write a receipt to $(chains_receipts_file)" "check the disk and its permissions, then rerun"
}

# .what = the last receipt of one chain that is no `began`, or empty
chains_receipt_get() { # <subject> <stamp>
  [[ -f "$(chains_receipts_file)" ]] || return 0
  awk -F'\t' -v s="$1" -v c="$2" '$1 != "began" && $2 == s && $3 == c { line = $0 } END { if (line != "") print line }' "$(chains_receipts_file)"
}

# .what = did this backfill put these bytes at this key? rc 0 = yes
chains_sha_is_ours() { # <key> <sha>
  [[ -f "$(chains_receipts_file)" ]] || return 1
  awk -F'\t' -v k="$1" -v h="$2" '$4 == k && $5 == h { f = 1 } END { exit !f }' "$(chains_receipts_file)"
}

######################################################################
# .what = does the file at <key> lay the same as the chain laid at <laid>? rc 0 = yes
#   usage: chain_twin_is_equal <key> <laid dir> <its home>
#   sets CHAIN_LEFT_OUT (how many paths the pack rules leave out) and CHAIN_DIFF (what differs)
# .why it opens the file as the restore does: it proves the bytes in the bucket, never the ones on disk
# .why the paths the rules leave out go from the laid copy first: a rule may have widened since the chain
#   was written, so a credential it carried is cut now, and that is no loss
######################################################################
chain_twin_is_equal() {
  local key="$1" laid="$2" home="$3" rel
  CHAIN_LEFT_OUT=0
  CHAIN_DIFF=""
  grove_backup_lay_unit_open "$key" STANDARD files || { CHAIN_DIFF="it could not be opened: ${LAY_LINES[-1]:-no cause named}"; return 1; }
  while IFS= read -r -d '' rel; do
    grove_backup_unit_rel_is_valid "$rel" && [[ -e "$laid/$rel" || -L "$laid/$rel" ]] || continue
    rm -rf -- "${laid:?}/$rel"
    CHAIN_LEFT_OUT=$((CHAIN_LEFT_OUT + 1))
  done < <(jq -j '(.cut // [])[] | (., "\u0000")' "$UNIT_DIR/.grove-backup/meta.json"
           grove_backup_scope_excludes_in "$home" "$laid" | tr '\n' '\0'
           printf '.git\0')
  rm -rf -- "${UNIT_DIR:?}/.grove-backup"
  CHAIN_DIFF="$(diff -rq --no-dereference -- "$laid" "$UNIT_DIR" 2>&1 | sed -e "s#$laid#the chain#g" -e "s#$UNIT_DIR#the file#g" | head -n 3 | paste -sd';' -)"
  grove_backup_scratch_clear "$UNIT_DIR" "$LAY_WORK/obj.tar.gz"
  [[ -z "$CHAIN_DIFF" ]]
}

# .what = one subject's crew lock, for the span of one act
# .why it waits as long as it does: this runs for hours with no one beside it, and to end the run over one
#   heavy tree a pass packs would leave the rest unwritten
CHAINS_LOCK_WAIT_SECS=7200
chains_lock_set() { # <subject>
  grove_backup_crew_lock_set "$1" git.grove.backup.backfill "$CHAINS_LOCK_WAIT_SECS"
  case $? in
    1) malfunction "$1 has been under another act for two hours: $GROVE_BACKUP_CREW_LOCK_WHO" "once it ends, rerun: it begins where this one stopped" ;;
    2) malfunction "$1 · $GROVE_BACKUP_CREW_LOCK_WHY" "check the disk and its permissions, then rerun" ;;
  esac
}

######################################################################
# .what = one chain into one whole file, proven, with its receipt
#   usage: chains_backfill_one <list file> <subject> <stamp> <next>
#   a fault ends the run (exit 1): the chain stays, and a rerun begins at it
######################################################################
chains_backfill_one() {
  local list="$1" subject="$2" stamp="$3" next="$4"
  local box="$LAY_WORK/box" dir kind rc at day key sha out="$LAY_WORK/whole.tar.gz" there there_at ours="" why="" verb=whole decision kb line lock
  kind="$(grove_backup_unit_kind "$subject")"
  dir="$box/$(grove_backup_unit_field "$subject" home)"
  [[ "$kind" == conversation ]] && dir="$box/tree/$GROVE_BACKUP_CONVERSATION_DIR_REL"
  grove_backup_scratch_clear "$box" && mkdir -p "$dir" || malfunction "could not make a scratch dir under $LAY_WORK" "check its disk and permissions, then rerun"

  # lay it, alone: the chain reader takes the newest chain among the keys it is given
  awk -F'\t' -v p="/$subject/chain=$stamp/" 'index($1, p)' "$list" >"$LAY_WORK/keys"
  LAY_LINES=()
  restore_chain "$subject" "$dir" "$subject"; rc=$?
  [[ "$rc" -eq 2 ]] && { RESTORE_CHAIN_THROUGH=-1; RESTORE_CHAIN_UNREAD=0; RESTORE_CHAIN_WHY="it has no base (seg 0000)"; }
  if [[ "$RESTORE_CHAIN_UNREAD" -eq 1 ]]; then
    for line in "${LAY_LINES[@]}"; do echo "   │  $line" >&2; done
    malfunction "a segment of $subject at chain $stamp could not be read" "rerun: each chain with a receipt is skipped, so it begins at this one"
  fi
  if [[ "$RESTORE_CHAIN_THROUGH" -lt 0 ]]; then
    chains_receipt_set none "$subject" "$stamp" - - "naught of it lays: $RESTORE_CHAIN_WHY"
    echo "   ├─ ✋ $subject · chain $stamp · naught of it lays: $RESTORE_CHAIN_WHY"
    return 0
  fi
  at="$(chains_segment_at "$LAY_WORK/keys" "$subject" "$stamp" "$RESTORE_CHAIN_THROUGH")"
  day="$(chains_day_get "$at" "$next")"
  [[ "$rc" -ne 0 ]] && { verb=short; why="$RESTORE_CHAIN_WHY; lost from ${at:0:16}Z on"; }

  # pack it whole, by the pass's own pack. inert first, as the file is once it is opened below
  # each dir takes the chain's own time, never now: a rerun packs the same bytes, so it knows its own file
  grove_backup_lay_unit_defuse "$dir" && find "$dir" -type d -exec touch -d "$at" {} + \
    || malfunction "$subject at chain $stamp could not be laid inert" "read the disk and its permissions, then rerun"
  kb="$(du -sk "$dir" | cut -f1)"
  grove_backup_disk_fits "$LAY_WORK" "$(( 2 * ${kb:-0} ))" || constraint "no room to pack $subject at chain $stamp: $GROVE_BACKUP_DISK_WHY" "free space on the disk that has $HOME, then rerun"
  grove_backup_pack_home "$box" "$dir" "$out" "$kind" || malfunction "$subject at chain $stamp could not be packed: $GROVE_BACKUP_PACK_WHY" "rerun; if it returns, read that path"
  sha="$(cat "$out.sha")"
  key="$(grove_backup_key "$GROVE_BACKUP_GROVE" "$subject" "$day")"

  # the ask what that day has, and the put, are one act: a pass may put a file of the same day
  chains_lock_set "$subject"
  lock="$GROVE_BACKUP_CREW_LOCK_FD"
  grove_backup_s3_head "$key" "$LAY_WORK/there"; rc=$?
  [[ "$rc" -eq 0 || "$rc" -eq 6 ]] || malfunction "the file at that day could not be asked for: $GROVE_BACKUP_AWS_ERR" "rerun: it begins at this chain"
  there="" there_at=""
  if [[ "$rc" -eq 0 ]]; then
    there="$(cut -f1 "$LAY_WORK/there")"
    grove_backup_s3_list "$key" "$LAY_WORK/there.list" || malfunction "the file at that day could not be listed: $GROVE_BACKUP_AWS_ERR" "rerun: it begins at this chain"
    there_at="$(head -n 1 "$LAY_WORK/there.list" | cut -f2)"
    chains_sha_is_ours "$key" "$there" && ours=yes
  fi
  decision="$(chains_put_decision_get "$sha" "$there" "$there_at" "$at" "$ours")"
  if [[ "$decision" == put ]]; then
    chains_receipt_set began "$subject" "$stamp" "$key" "$sha" ""
    grove_backup_s3_put "$out" "$key" "$sha" || malfunction "the put of $key failed: ${GROVE_BACKUP_AWS_ERR:-the bucket refused it}" \
      "its chain stays as it was, and passes go on" "rerun: it begins at this chain"
  fi
  grove_backup_crew_lock_del "$lock"

  if [[ "$decision" == covered ]]; then
    chains_receipt_set covered "$subject" "$stamp" "$key" "$there" "$why"
    echo "   ├─ ✓ $subject · chain $stamp · $day has a newer file already"
    return 0
  fi

  LAY_LINES=()
  chain_twin_is_equal "$key" "$dir" "$box" || malfunction "$key does not lay as its chain does: $CHAIN_DIFF" \
    "its chain stays as it was, and passes go on" "rerun: it writes that file again"
  chains_receipt_set "$verb" "$subject" "$stamp" "$key" "$sha" "$why"
  line="   ├─ $([[ "$verb" == short ]] && echo ✋ || echo ✓) $subject · chain $stamp → $day · $(grove_backup_bytes_human "$(stat -c %s "$out")")"
  [[ "$CHAIN_LEFT_OUT" -gt 0 ]] && line+=" · less $(grove_backup_plural "$CHAIN_LEFT_OUT" path) no backup carries"
  [[ -n "$why" ]] && line+=" · $why"
  echo "$line"
}

# .what = the chains of <chains file> whose receipt says a part was lost, one line each
chains_lost_get() { # <chains file>
  local stamp subject _ receipt
  while IFS=$'\t' read -r stamp subject _; do
    receipt="$(chains_receipt_get "$subject" "$stamp")"
    [[ "$receipt" == short$'\t'* || "$receipt" == none$'\t'* ]] && printf '%s · chain %s · %s\n' "$subject" "$stamp" "$(cut -f7 <<<"$receipt")"
  done <"$1"
}

######################################################################
# .what = is the file a receipt names still there to stand in for its chain? rc 0 = yes
#   usage: chains_receipt_stands <list file> <receipt line>
# .why an absent file may stand too: `--let-go` waits on a grant and a human, and in that time the
#   retention lets an old day's file go, by design. so a receipt older than the shortest window, whose
#   subject has a newer file, is a day that was let go; a younger one, or a subject with none, is a loss
######################################################################
chains_receipt_stands() {
  local list="$1" verb subject key at
  IFS=$'\t' read -r verb subject _ key _ at _ <<<"$2"
  [[ "$verb" == none ]] && return 0
  awk -F'\t' -v k="$key" '$1 == k { f = 1 } END { exit !f }' "$list" && return 0
  [[ $(( $(grove_backup_now) - at )) -gt $(( GROVE_BACKUP_CLASS_WINDOW_DAYS[day] * 86400 )) ]] || return 1
  [[ -n "$(grove_backup_retention_snapshots_get "$subject" <"$list" | awk -F'\t' -v d="$(grove_backup_key_day "$key")" '$1 > d')" ]]
}

######################################################################
# .what = let every chain go: tag each segment `migrate`, its base last, then clear the box's records
#   usage: chains_migrate_set <plan|apply> <list file> <chains file>
# .why all or none: one chain with no receipt, or whose file is gone, stops it before the first tag
######################################################################
chains_migrate_set() {
  local mode="$1" list="$2" chains="$3" stamp subject _ receipt key rc n=0 total old=0
  local -a owed=()
  total="$(wc -l <"$chains")"
  while IFS=$'\t' read -r stamp subject _; do
    receipt="$(chains_receipt_get "$subject" "$stamp")"
    [[ -z "$receipt" ]] && { owed+=("$subject · chain $stamp · no receipt: it has no whole file yet"); continue; }
    chains_receipt_stands "$list" "$receipt" || owed+=("$subject · chain $stamp · $(cut -f4 <<<"$receipt") is not in the bucket")
  done <"$chains"
  if [[ "${#owed[@]}" -gt 0 ]]; then
    [[ "${#owed[@]}" -gt 8 ]] && owed=("${owed[@]:0:8}" "… and $(( ${#owed[@]} - 8 )) more")
    constraint "no chain goes until each one has its whole file" "${owed[@]}" "write them: rhx git.grove.backup.backfill --what chains --mode apply"
  fi

  [[ "$mode" == plan ]] && BACKFILL_PLAN=1
  while IFS=$'\t' read -r stamp subject _; do
    while IFS= read -r key; do
      # the old address is the migrate's to let go: this box tags its bound alone
      [[ "$key" == "grove=$GROVE_BACKUP_GROVE/$GROVE_BACKUP_BOUND_INSIDE/"* ]] || { old=$((old + 1)); continue; }
      grove_backup_tag_set "$key" migrate; rc=$?
      [[ "$rc" -eq 3 ]] && constraint "this grove's grant does not let it tag: no chain can go" \
        "$(grove_backup_plural "$BACKFILL_LABELED" segment) asked before the denial; a rerun begins again" \
        "the grant is infra's: the tag write on this grove's bound (see the infra dispatch)"
      [[ "$rc" -ne 0 ]] && malfunction "a tag call faulted: ${GROVE_BACKUP_AWS_ERR:-aws gave no words}" "rerun: a segment tagged already is tagged the same"
    done < <(awk -F'\t' -v p="/$subject/chain=$stamp/" 'index($1, p) { print $1 }' "$list" | LC_ALL=C sort -r)
    n=$((n + 1))
  done <"$chains"

  chains_lost_get "$chains" >"$LAY_WORK/lost"
  while IFS= read -r key; do echo "   ├─ ✋ it goes with its loss: $key"; done <"$LAY_WORK/lost"
  [[ "$old" -gt 0 ]] && echo "   ├─ 🌙 $(grove_backup_plural "$old" segment) at the old address: rhx git.grove.backup.migrate lets those go"
  if [[ "$mode" == plan ]]; then
    echo "   └─ plan: would let $(grove_backup_plural "$total" chain) go, $(grove_backup_plural "$BACKFILL_LABELED" segment); acts on naught"
    echo ""
    echo "🥥 let them go: rhx git.grove.backup.backfill --what chains --let-go --mode apply"
    return 0
  fi
  grove_backup_scratch_clear "$(grove_backup_state_dir)/chains"
  echo "   └─ let $(grove_backup_plural "$n" chain) go: the bucket drops $(grove_backup_plural "$BACKFILL_LABELED" segment) within days"
}

######################################################################
# .what = the whole step: plan, apply, or let go. see `git.grove.backup.backfill --help`
#   usage: chains_backfill <plan|apply> <let-go yes|"">
######################################################################
chains_backfill() {
  local mode="$1" let_go="$2" list chains total owed bytes stamp subject through last size next n=0 what=chains
  [[ -n "$let_go" ]] && what="chains --let-go"
  mkdir -p "$HOME/.cache/grove-backup" "$(grove_backup_state_dir)" 2>/dev/null
  LAY_WORK="$(mktemp -d "$HOME/.cache/grove-backup/chains.XXXXXX")" && [[ -d "$LAY_WORK" ]] \
    || malfunction "could not make a scratch dir under $HOME/.cache/grove-backup" "check its disk and permissions"
  trap "grove_backup_scratch_clear '$LAY_WORK'" EXIT
  LAY_FROM="$GROVE_BACKUP_GROVE"
  exec 8>"$(grove_backup_state_dir)/chains.lock"
  flock -n 8 || constraint "a backfill of the chains is active on this box" "let it finish, then rerun"

  list="$LAY_WORK/list"; chains="$LAY_WORK/chains"
  grove_backup_s3_list_grove "$GROVE_BACKUP_GROVE" "$list" || malfunction "could not list this grove's backup" "${GROVE_BACKUP_AWS_ERR:-aws gave no words}"
  chains_of <"$list" >"$chains"
  total="$(wc -l <"$chains")"

  echo "🗄️ git.grove.backup.backfill --what $what --mode $mode"
  echo "   ├─ grove: $GROVE_BACKUP_GROVE"
  VERB_HEADER_OPEN=1
  [[ "$total" -eq 0 ]] && { echo "   └─ the bucket has no chain; naught to do"; return 0; }
  echo "   ├─ chains: $total over $(grove_backup_plural "$(cut -f2 "$chains" | sort -u | wc -l)" subject) · $(grove_backup_bytes_human "$(awk -F'\t' '{ n += $5 } END { print n + 0 }' "$chains")")"
  [[ -n "$let_go" ]] && { chains_migrate_set "$mode" "$list" "$chains"; return; }

  # what is left: each chain with no receipt
  owed="$LAY_WORK/owed"; : >"$owed"
  while IFS=$'\t' read -r stamp subject through last size next; do
    [[ -n "$(chains_receipt_get "$subject" "$stamp")" ]] && continue
    printf '%s\t%s\t%s\t%s\t%s\t%s\n' "$stamp" "$subject" "$through" "$last" "$size" "$next" >>"$owed"
  done <"$chains"
  bytes="$(awk -F'\t' '{ n += $5 } END { print n + 0 }' "$owed")"
  [[ "$(wc -l <"$owed")" -lt "$total" ]] && echo "   ├─ done before: $(( total - $(wc -l <"$owed") ))"

  if [[ "$mode" == plan ]]; then
    while IFS=$'\t' read -r stamp subject through last size next; do
      [[ "$through" -lt 0 ]] && { echo "   ├─ ✋ $subject · chain $stamp · it has no base, so naught of it lays"; continue; }
      echo "   ├─ ✋ $subject · chain $stamp · seg $(printf '%04d' $((through + 1))) is absent: lost from $(chains_segment_at "$list" "$subject" "$stamp" "$through" | cut -c1-16)Z on"
    done < <(chains_gaps_of <"$owed")
    # each chain comes down, goes up whole, and comes down once more to be proven; 40 MB a second
    echo "   ├─ estimate: $(( bytes * 3 / 41943040 / 60 + 1 )) min at most"
    echo "   └─ plan: would write $(grove_backup_plural "$(wc -l <"$owed")" "whole file"); acts on naught"
    [[ -s "$owed" ]] && echo "" && echo "🥥 write them: rhx git.grove.backup.backfill --what chains --mode apply"
    return 0
  fi

  while IFS=$'\t' read -r -u 3 stamp subject through last size next; do
    chains_backfill_one "$list" "$subject" "$stamp" "$next"
    n=$((n + 1))
  done 3<"$owed"

  # their classes, once, by the pass's own label step
  GROVE_BACKUP_RETENTION_CAP=1000000 GROVE_BACKUP_TAG_DECLINED=0 GROVE_BACKUP_TAG_FAULT=0
  while IFS= read -r subject; do
    chains_lock_set "$subject"
    grove_backup_retention_subject_converge "$subject"
    grove_backup_crew_lock_del "$GROVE_BACKUP_CREW_LOCK_FD"
  done < <(cut -f2 "$chains" | sort -u)
  [[ "$GROVE_BACKUP_TAG_DECLINED" -eq 1 || "$GROVE_BACKUP_TAG_FAULT" -eq 1 ]] \
    && echo "   ├─ 🌙 their labels did not all land; the passes label what is left"

  chains_lost_get "$chains" >"$LAY_WORK/lost"
  if [[ -s "$LAY_WORK/lost" ]]; then
    local -a lost=()
    mapfile -t lost <"$LAY_WORK/lost"
    constraint "$(grove_backup_plural "${#lost[@]}" "chain lost" "chains lost") a part; each other one has its whole file" "${lost[@]}" \
      "each old chain stays until you say so: rhx git.grove.backup.backfill --what chains --let-go"
  fi
  echo "   └─ wrote $(grove_backup_plural "$n" "whole file"); each chain has its receipt, and none was let go"
  echo ""
  echo "🥥 let the chains go, on your word: rhx git.grove.backup.backfill --what chains --let-go"
}
