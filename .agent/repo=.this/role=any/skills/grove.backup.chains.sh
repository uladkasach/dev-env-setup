#!/usr/bin/env bash
######################################################################
# .what = the last reader of a chain: the shape a conversation dir was backed up in before each
#   became one whole file
#
# .who loads it: the backfill (`git.grove.backup.backfill --what chains`), which turns each chain
#   into whole files, and the migrate verbs, which label what the bucket still has. no pass, no
#   restore, and no list reads a chain. once the bucket reads zero chains, this file goes
#
# .the shape: `<subject>/chain=<stamp>/seg=<NNNN>.tar.gz`, a base (0000), then one segment per change:
#   `whole/` members, `tail/` bytes appended at an offset, and a manifest that names tails, deletes,
#   and what was cut
#
# .load it after grove.backup.sh: it calls the engine's fetch, admit, and lay
######################################################################

GROVE_BACKUP_CHAIN_VERSION=1

# .what = is <key> a segment of a chain? rc 0 = yes
grove_backup_key_is_chain() { [[ "$1" == */chain=*/seg=*.tar.gz ]]; }

# .what = the chain unit id of each segment key in <keys file> (its first field): drop `grove=<slug>/`,
#   its lane, and `/chain=…/seg=NNNN.tar.gz`; a key that is no segment, or sits in another bound, prints naught
grove_backup_chain_units_of_keys() {
  awk -F'\t' -v bound="$GROVE_BACKUP_BOUND_INSIDE/" '{ k = $1; sub(/^grove=[^\/]*\//, "", k)
    if (index(k, bound) == 1) k = substr(k, length(bound) + 1); else if (k ~ /^bound=/) next
    if (k ~ /\/chain=[^\/]*\/seg=[0-9]+\.tar\.gz$/) { sub(/\/chain=.*$/, "", k); print k } }' "$1"
}

######################################################################
# .what = the segments of a chain unit's newest chain whose base landed, from an index
#   ("key<TAB>lastmod<TAB>class") → "<stamp><TAB><seg NNNN><TAB><key>", in seg order
#
# .why the newest chain WHOSE BASE LANDED: a rotation whose base put failed leaves a stamp with
#   no seg 0000; a restore must read the prior chain whole, never a chain with no base
######################################################################
grove_backup_chain_segs() {
  local index="$1" cu="$2" newest
  awk -F'\t' -v cu="$cu" -v bound="$GROVE_BACKUP_BOUND_INSIDE/" '
    { k = $1; sub(/^grove=[^\/]*\//, "", k)
      if (index(k, bound) == 1) k = substr(k, length(bound) + 1); else if (k ~ /^bound=/) next
      p = cu "/chain="
      if (index(k, p) != 1) next
      r = substr(k, length(p) + 1)
      if (split(r, a, "/") != 2) next
      if (a[1] !~ /^[0-9][0-9][0-9][0-9]-[0-9][0-9]-[0-9][0-9]T[0-9][0-9][0-9][0-9]Z$/) next
      if (a[2] !~ /^seg=[0-9][0-9][0-9][0-9]\.tar\.gz$/) next
      print a[1] "\t" substr(a[2], 5, 4) "\t" $1 }' "$index" | LC_ALL=C sort -t$'\t' -k1,1 -k2,2 >"$index.chain.$$"
  newest="$(awk -F'\t' '$2 == "0000" { print $1 }' "$index.chain.$$" | tail -n 1)"
  [[ -n "$newest" ]] && awk -F'\t' -v s="$newest" '$1 == s' "$index.chain.$$"
  rm -f "$index.chain.$$"
  return 0
}

######################################################################
# .what = the admit of an unpacked chain segment: only `.grove-backup`, `whole/`, and `tail/`;
#   each member and each path the manifest names may lay inside its dir. rc 0 = yes
# .why a segment is untrusted input, as a unit is: a tail or a delete that named `../` would
#   reach outside the chain dir
######################################################################
grove_backup_chain_admit() {
  local u="$1" rel top meta
  [[ -d "$u" ]] || { GROVE_BACKUP_UNIT_WHY="it did not unpack"; return 1; }
  grove_backup_unit_members_are_plain "$u/.grove-backup" || return 1
  meta="$u/.grove-backup/meta.json"
  [[ -f "$meta" ]] || { GROVE_BACKUP_UNIT_WHY="it holds no manifest"; return 1; }
  [[ "$(jq -r '.kind // ""' "$meta" 2>/dev/null)" == chain ]] || { GROVE_BACKUP_UNIT_WHY="its manifest is no chain's"; return 1; }
  [[ "$(jq -r '.version // ""' "$meta")" == "$GROVE_BACKUP_CHAIN_VERSION" ]] \
    || { GROVE_BACKUP_UNIT_WHY="its manifest is a chain version this restore does not read"; return 1; }
  jq -e '(.tails | type == "object") and (.tails | all(.[]; type == "number" and . >= 0 and . == floor))
         and (.deletes | type == "array") and (.cut | type == "array")' "$meta" >/dev/null 2>&1 \
    || { GROVE_BACKUP_UNIT_WHY="its manifest's tails, deletes, or cuts are not of the shape a pass writes"; return 1; }
  while IFS= read -r -d '' rel; do
    grove_backup_unit_rel_is_valid "$rel" || { GROVE_BACKUP_UNIT_WHY="a tail or a delete it names leaves its dir"; return 1; }
  done < <(jq -j '(.tails | keys[]), .deletes[] | (., "\u0000")' "$meta")
  while IFS= read -r -d '' rel; do
    rel="${rel#./}"
    top="${rel%%/*}"
    [[ "$top" == .grove-backup ]] && continue
    [[ "$top" == whole || "$top" == tail ]] || { GROVE_BACKUP_UNIT_WHY="it holds a member outside whole/ and tail/"; return 1; }
    [[ "$rel" == "$top" ]] && continue
    grove_backup_unit_rel_is_valid "${rel#*/}" || { GROVE_BACKUP_UNIT_WHY="a file it lays leaves its dir, or its name holds a newline"; return 1; }
    [[ -L "$u/$rel" ]] && [[ "$top" == tail ]] && { GROVE_BACKUP_UNIT_WHY="a tail is a link"; return 1; }
  done < <(cd "$u" && find . -mindepth 1 -print0)
  return 0
}

# .what = is <path> here at all, as a file, a dir, or a link (a link that dangles included)? rc 0 = yes
restore_path_is_present() { [[ -e "$1" || -L "$1" ]]; }

# is <key> a member of the associative array named <set>? (a path the chain laid, or named short)
restore_set_has() { local -n _set="$1"; [[ -n "${_set[$2]:-}" ]]; }

# grove_backup_lay_path answers 3 for a dir on the way that is a link here: kept, never laid through
restore_rc_is_dir_a_link() { [[ "$1" -eq 3 ]]; }

# the chain laid fewer bytes than a segment's tail starts at: the tail does not fit
restore_tail_is_short_of() { local laid="$1" start="$2"; [[ "$laid" -lt "$start" ]]; }

# the segment number, as a count (its zero-padded digits read as base 10)
restore_seg_count() { echo "$((10#$1))"; }

# a segment is a gap when its number is not the one the chain expects next
restore_seg_is_a_gap() { local seg="$1" expect="$2"; [[ "$(restore_seg_count "$seg")" -ne "$expect" ]]; }

# .what = <name> as a line prints it: each byte that is no printable character shows as `?`, never raw
restore_as_printable() { printf '%s' "${1//[^[:print:]]/?}"; }

######################################################################
# the chain — a tree's conversations, or `~/.claude`
#
# .the lay, segment by segment, from the base: each `whole` member replaces a file THIS chain
#   laid, or lands where none sits; each tail appends at its offset onto a file this chain laid;
#   each delete removes a file this chain laid. a file the box already had is kept, and named
#
# 🛑 .why a chain that does not lay whole is never a quiet ✓: a gap, a torn segment, or a
#   tail whose file is shorter than its offset leaves conversations SHORT. each is named, the
#   rest lays, and the caller reads rc 1
######################################################################

# .what = the paths one unpacked segment touches (whole members and tails), NUL-separated
restore_chain_seg_paths() {
  local u="$1"
  [[ -d "$u/whole" ]] && (cd "$u/whole" && find . -mindepth 1 \( -type f -o -type l \) -printf '%P\0')
  jq -j '(.tails // {}) | keys[] | (., "\u0000")' "$u/.grove-backup/meta.json" 2>/dev/null
  return 0
}

######################################################################
# .what = lay the newest chain of <chain unit> whose base landed into <target>
# usage: restore_chain <chain unit> <target dir> <label>
# rc 0 = laid whole · 1 = short or a fault, each named (the caller counts it) · 2 = no chain
# sets RESTORE_CHAIN_THROUGH the last segment laid (-1 = none) · RESTORE_CHAIN_WHY what made it short ·
#   RESTORE_CHAIN_UNREAD 1 where a segment could not be fetched, which a rerun may cure
######################################################################
restore_chain() {
  local cu="$1" target="$2" label="$3"
  RESTORE_CHAIN_THROUGH=-1 RESTORE_CHAIN_WHY="" RESTORE_CHAIN_UNREAD=0
  local line stamp seg segp key class expect=0 n=0 u rel off len broke="" laid_through=-1 rc i files=0
  local -A laid=() short=() keptset=()
  local -a lines=() kept=() cuts=() skipped=()
  # each kept path is named once, however many segments touch it
  keep_once() { [[ -n "${keptset[$1]:-}" ]] && return 0; keptset["$1"]=1; kept+=("$1${2:+ ($2)}"); }
  mapfile -t lines < <(grove_backup_chain_segs "$LAY_WORK/keys" "$cu")
  [[ "${#lines[@]}" -gt 0 ]] || return 2
  mkdir -p -- "$target" || { grove_backup_lay_say "💥 MalfunctionError: could not make $target"; return 1; }

  # past a break: read what a later segment touched, so each short file is named; a file a later
  #   segment deletes is no longer owed, so it is never named short
  past_break() {
    local unread=" · a later segment could not be read, so the files it touched are not named"
    grove_backup_lay_fetch "$1" STANDARD "$LAY_WORK/chain.tar.gz" >/dev/null 2>&1 || { [[ "$broke" != *"$unread" ]] && broke+="$unread"; return 0; }
    u="$(grove_backup_lay_unpack "$LAY_WORK/chain.tar.gz" 2>/dev/null)" || { [[ "$broke" != *"$unread" ]] && broke+="$unread"; return 0; }
    while IFS= read -r -d '' rel; do short["$rel"]="short: last laid at seg $(printf '%04d' "$laid_through")"; done \
      < <(restore_chain_seg_paths "$u")
    while IFS= read -r -d '' rel; do unset 'short[$rel]'; done \
      < <(jq -j '(.deletes // [])[] | (., "\u0000")' "$u/.grove-backup/meta.json" 2>/dev/null)
    grove_backup_scratch_clear "$u" "$LAY_WORK/chain.tar.gz"
  }

  for line in "${lines[@]}"; do
    IFS=$'\t' read -r stamp seg key <<<"$line"
    segp="$(printf '%04d' "$((10#$seg))")"
    n=$((n + 1))
    if [[ -n "$broke" ]]; then past_break "$key"; continue; fi
    if restore_seg_is_a_gap "$seg" "$expect"; then
      broke="seg $(printf '%04d' "$expect") is absent"
      # this segment is past the gap: name what it touched too
      past_break "$key"
      continue
    fi
    class="$(awk -F'\t' -v k="$key" '$1 == k { print $3; exit }' "$LAY_WORK/keys")"
    grove_backup_lay_fetch "$key" "${class:-STANDARD}" "$LAY_WORK/chain.tar.gz"; rc=$?
    [[ "$rc" -eq 0 ]] || { broke="seg $segp could not be read"; RESTORE_CHAIN_UNREAD=1; continue; }
    u="$(grove_backup_lay_unpack "$LAY_WORK/chain.tar.gz")" || { broke="seg $segp will not unpack (a torn object)"; continue; }
    grove_backup_chain_admit "$u" || { broke="seg $segp names what no pass writes ($GROVE_BACKUP_UNIT_WHY); naught of it laid"; continue; }
    grove_backup_lay_unit_defuse "$u" || { broke="seg $segp could not be laid inert"; continue; }

    # whole members
    while IFS= read -r -d '' rel; do
      if grove_backup_name_is_secret_shaped "$rel"; then skipped+=("$rel"); continue; fi
      if ! restore_set_has laid "$rel" && restore_path_is_present "$target/$rel"; then keep_once "$rel"; continue; fi
      restore_set_has laid "$rel" && rm -f -- "$target/$rel"
      grove_backup_lay_path "$u/whole" "$target" "$rel"; rc=$?
      restore_rc_is_dir_a_link "$rc" && { keep_once "$rel" "its dir here is a link"; continue; }
      [[ "$rc" -eq 0 ]] || { short["$rel"]="could not be laid"; continue; }
      laid["$rel"]=1
      unset 'short[$rel]'
    done < <([[ -d "$u/whole" ]] && cd "$u/whole" && find . -mindepth 1 \( -type f -o -type l \) -printf '%P\0' | sort -z)

    # tails, each onto a file this chain laid, at its offset
    while IFS=$'\t' read -r -d '' off rel; do
      restore_set_has short "$rel" && continue
      if ! restore_set_has laid "$rel"; then
        # a tail onto this box's own copy: the copy is kept whole, never appended to
        restore_path_is_present "$target/$rel" && { keep_once "$rel"; continue; }
        short["$rel"]="seg $segp names a tail for a file the chain never laid"
        continue
      fi
      len="$(stat -c %s -- "$target/$rel" 2>/dev/null || echo 0)"
      if restore_tail_is_short_of "$len" "$off"; then
        short["$rel"]="seg $segp expects $off bytes, the chain laid $len"
        [[ "$(restore_seg_count "$seg")" -gt 0 ]] && short["$rel"]+="; laid through seg $(printf '%04d' $(( $(restore_seg_count "$seg") - 1 )))"
        continue
      fi
      grove_backup_lay_path_crosses_a_link "$target" "$rel" && { short["$rel"]="its dir here is a link"; continue; }
      # its time is the last append's, as the tail has it: a list of conversations sorts by it
      { truncate -s "$off" -- "$target/$rel" && cat -- "$u/tail/$rel" >>"$target/$rel" && touch -r "$u/tail/$rel" -- "$target/$rel"; } \
        || short["$rel"]="its tail could not be appended"
    done < <(jq -j '(.tails // {}) | to_entries[] | "\(.value)\t\(.key)\u0000"' "$u/.grove-backup/meta.json")

    # deletes, of a file this chain laid alone
    while IFS= read -r -d '' rel; do
      restore_set_has laid "$rel" || continue
      rm -f -- "$target/$rel"
      unset 'laid[$rel]'
      grove_backup_lay_dirs_prune_empty "$target" "$rel"
    done < <(jq -j '(.deletes // [])[] | (., "\u0000")' "$u/.grove-backup/meta.json")

    mapfile -t -O "${#cuts[@]}" cuts < <(jq -r '(.cut // [])[] | strings' "$u/.grove-backup/meta.json" | tr -c '[:print:]\n' '?')
    laid_through="$(restore_seg_count "$seg")"
    expect=$((expect + 1))
    grove_backup_scratch_clear "$u" "$LAY_WORK/chain.tar.gz"
  done

  files="${#laid[@]}"
  RESTORE_CHAIN_THROUGH="$laid_through"
  RESTORE_CHAIN_WHY="$broke"
  [[ -z "$broke" && "${#short[@]}" -gt 0 ]] && RESTORE_CHAIN_WHY="$(grove_backup_plural "${#short[@]}" file) came back short"
  local whole=0
  [[ -z "$broke" && "${#short[@]}" -eq 0 ]] && whole=1
  # naught laid: every file the chain names is already here, kept and named below
  [[ "$whole" -eq 1 && "$files" -eq 0 ]] && grove_backup_lay_say "= $label · chain $stamp · base + $(( n - 1 )) segments · naught laid"
  [[ "$whole" -eq 1 && "$files" -gt 0 ]] && grove_backup_lay_say "+ $label · chain $stamp · base + $(( n - 1 )) segments · $(grove_backup_plural "$files" file)"
  if [[ "$whole" -eq 0 ]]; then
    # a break at the base lays naught of the chain: no segment came before it to name
    [[ -n "$broke" && "$laid_through" -ge 0 ]] && grove_backup_lay_say "💥 MalfunctionError: $label · chain $stamp · $broke; laid through seg $(printf '%04d' "$laid_through")"
    [[ -n "$broke" && "$laid_through" -lt 0 ]] && grove_backup_lay_say "💥 MalfunctionError: $label · chain $stamp · $broke"
    [[ -z "$broke" ]] && grove_backup_lay_say "💥 MalfunctionError: $label · chain $stamp · $(grove_backup_plural "${#short[@]}" file) came back short"
    local -a shortlist=()
    mapfile -t shortlist < <(printf '%s\n' "${!short[@]}" | sed '/^$/d' | sort)
    for i in "${!shortlist[@]}"; do
      [[ "$i" -ge 8 ]] && { grove_backup_lay_say "   └─ … and $(( ${#shortlist[@]} - 8 )) more"; break; }
      rel="${shortlist[$i]}"
      grove_backup_lay_say "   $(grove_backup_tree_glyph "$i" "$(( ${#shortlist[@]} > 9 ? 9 : ${#shortlist[@]} ))") $(restore_as_printable "$rel")  (${short[$rel]})"
    done
  fi
  for i in "${!kept[@]}"; do
    [[ "$i" -ge 8 ]] && { grove_backup_lay_say "= … and $(( ${#kept[@]} - 8 )) more, each kept as this box has it"; break; }
    grove_backup_lay_say "= $label/$(restore_as_printable "${kept[$i]}") (kept: this box's copy)"
  done
  for rel in "${skipped[@]}"; do grove_backup_lay_say "🌙 $label/$(restore_as_printable "$rel") not laid: a backup never carries a credential, so this copy is no backup's"; done
  if [[ "${#cuts[@]}" -gt 0 ]]; then
    grove_backup_lay_say "🌙 $(grove_backup_plural "${#cuts[@]}" file) of $label cut as a credential never left $LAY_FROM; re-derive $(grove_backup_lay_each_or_it "${#cuts[@]}") here"
  fi
  [[ -z "$broke" && "${#short[@]}" -eq 0 ]] && return 0
  return 1
}