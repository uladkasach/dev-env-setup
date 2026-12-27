#!/usr/bin/env bash
######################################################################
# .what = the read side of the backup: which object is a subject's newest
#
# .why one home for "which object", since seven readers need it (the restore, `get`, the
#   migrate, the recover, the tree compare, the proof, the label step) and only the label
#   step needs the tags. it loads after `ops`, so an edit here never moves the pack-rules
#   digest and repacks no tree (the blueprint's file graph)
#
# .layer 2 of 4: it calls `ops` and no file below it. `grove.backup.sh` loads it
######################################################################

# .what = the storage class of one key, from a list or index file ("key<TAB>lastmod|unit<TAB>class"; the class is the third column): STANDARD where it names none
#   usage: grove_backup_key_class_get <key> <file>
grove_backup_key_class_get() {
  awk -F'\t' -v k="$1" '$1 == k { print ($3 == "" ? "STANDARD" : $3); exit }' "$2"
}

# .what = each unit's LATEST object, from list lines on stdin
#   in:  "key<TAB>lastmod<TAB>class" (as grove_backup_s3_list writes)
#   out: "unit<TAB>key<TAB>class", one per unit; an absent class reads STANDARD
# 🛑 .why latest ranks by PUT DATE (grove_backup_put_date_get: the earlier of the key day and the
#   `lastmod` day), then `lastmod`, then the key. a key dated ahead (a wrong clock) never wins by
#   text, and a recover's copy, whose `lastmod` is now and whose key day is old, never outranks the
#   real newest [i001]
# .why a chain segment is no unit: its key has no `/date=`, and read as one, each segment
#   would list as a unit of its own (grove_backup_chain_segs reads chains)
grove_backup_units_latest() {
  local key lastmod class
  while IFS=$'\t' read -r key lastmod class; do
    grove_backup_key_is_chain "$key" && continue
    # a key that names no snapshot (`/date=<day>.tar.gz`) is no subject: a probe or a stray key in the bound lists as naught [i009]
    [[ "$key" == */date=*.tar.gz ]] || continue
    printf '%s\t%s\t%s\t%s\t%s\n' "$(grove_backup_key_unit "$key")" "$(grove_backup_put_date_get "$key" "$lastmod")" "$lastmod" "$key" "${class:-STANDARD}"
  done | LC_ALL=C sort -t$'\t' -k1,1 -k2,2 -k3,3 -k4,4 \
    | awk -F'\t' '{ latest[$1] = $1 "\t" $4 "\t" $5 } END { for (u in latest) print latest[u] }' \
    | sort -t$'\t' -k1,1
}

# .what = every unit a human may restore, from list lines on stdin: each unit's latest object
#   (grove_backup_units_latest), plus each unit that rides as a chain alone (`~/.claude`), its
#   key the last segment of its newest chain whose base landed
#   out: "unit<TAB>key<TAB>class", sorted by unit
# .why one list for `get` and the restore alike: a unit with no unit object still lists, and
#   `--all` lays it in its rank; a tree's own chain never lists apart from its tree
grove_backup_units_listed() {
  local tmp cu last
  tmp="$(mktemp)" || return 1
  cat >"$tmp"
  {
    grove_backup_units_latest <"$tmp"
    grove_backup_chain_units_of_keys "$tmp" \
      | sort -u | while IFS= read -r cu; do
          grove_backup_unit_rides_as_chain "$cu" || continue
          last="$(grove_backup_chain_segs "$tmp" "$cu" | tail -n 1)"
          [[ -n "$last" ]] || continue
          printf '%s\t%s\t%s\n' "$cu" "$(cut -f3 <<<"$last")" \
            "$(awk -F'\t' -v k="$(cut -f3 <<<"$last")" '$1 == k { print ($3 == "" ? "STANDARD" : $3); exit }' "$tmp")"
        done
  } | sort -t$'\t' -k1,1
  rm -f "$tmp"
}

# .what = one field of one unit's entry in a units_latest file: key or class
# .why the column order lives here, beside grove_backup_units_latest, which writes it
grove_backup_units_latest_field() {
  local file="$1" unit="$2" col
  case "$3" in key) col=2 ;; class) col=3 ;; *) return 2 ;; esac
  awk -F'\t' -v u="$unit" -v c="$col" '$1 == u { print $c }' "$file"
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
# the retention windows — how long each class stays in the bucket, in days
#
# .why the numbers live here, beside the reads that show them: `get --list` hides a snapshot
#   past its class window, and the infra dispatch carries the same numbers into the rules
#   (the parity claim against infra's rules is owed with the infra dispatch, phase 11, F52)
# .why a chain carries a window of its own: a chain's objects are put over up to 21 days, and
#   s3 counts an expiry from each object's put, so the chain's tag carries the margin and the
#   human's 7 days and 1 month stay exact (S20)
######################################################################
declare -gA GROVE_BACKUP_CLASS_WINDOW_DAYS=([day]=7 [week]=31 [day.chain]=28 [week.chain]=52)

# .what = days a snapshot that left view stays recoverable (i005): the noncurrent window of every class
GROVE_BACKUP_RECOVER_WINDOW_DAYS=3

# .what = does this key name a snapshot? rc 0 = yes
# .why a dot prefix names a record the backup keeps beside its snapshots (the migration
#   receipt, `.proof/`), never a snapshot: no list, no keeper read, and no count takes it
grove_backup_key_is_snapshot() { [[ "$1" != */.* ]]; }

# .what = how many snapshot keys of the bound a list file names (a dot path, such as the receipt, is no
#   snapshot; a key of the old lane is outside the bound and uncounted)
#   usage: grove_backup_bound_snapshot_count_get <list file>
# .why the one count the migration receipt writes and the forest read compares: the bound alone, so a
#   purge of the old lane never moves it
grove_backup_bound_snapshot_count_get() {
  local key n=0
  while IFS=$'\t' read -r key _; do
    grove_backup_key_is_snapshot "$key" && grove_backup_key_is_in_bound "$key" && n=$((n + 1))
  done <"$1"
  echo "$n"
}

# .what = each key that has a current version, from a versions file (columns as grove_backup_version_current_size_get reads)
#   usage: grove_backup_versions_current_keys_get <versions file>
grove_backup_versions_current_keys_get() {
  awk -F'\t' '$3 == "version" && $4 == "true" { print $1 }' "$1"
}

# .what = the size of a key's current version, from a versions file ("key<TAB>vid<TAB>kind<TAB>is-current<TAB>lastmod<TAB>size<TAB>class")
#   usage: grove_backup_version_current_size_get <key> <versions file>
grove_backup_version_current_size_get() {
  awk -F'\t' -v k="$1" '$1 == k && $3 == "version" && $4 == "true" { print $6 }' "$2" | tail -n 1
}

######################################################################
# .what = the day a snapshot was put, as a utc `YYYY-MM-DD`
# usage: grove_backup_put_date_get <key> <lastmod>
# .why the earlier of two days: a box clock AHEAD writes a key day past its `lastmod`, so
#   `lastmod` wins; a recover's copy stamps a `lastmod` past its key day, so the key wins.
#   a chain's day is its stamp's day, the order the restore reads
######################################################################
grove_backup_put_date_get() {
  local key="$1" lastmod="$2" key_day mod_day
  key_day="$(grove_backup_key_day "$key")"
  grove_backup_key_is_chain "$key" && { printf '%s' "$key_day"; return 0; }
  mod_day="$(date -u -d "$lastmod" +%F 2>/dev/null)" || { printf '%s' "$key_day"; return 0; }
  [[ "$mod_day" < "$key_day" ]] && printf '%s' "$mod_day" || printf '%s' "$key_day"
}

######################################################################
# .what = the keys of ONE snapshot of one subject, in write order
# usage: grove_backup_snapshot_keys_get <subject> <day|stamp>   (list lines on stdin)
#   in:  "key<TAB>lastmod<TAB>class"
#   out: a files subject (a day): its one key. a chain (a stamp): its segments, then its
#        base, `seg=0000`, last
# rc 2 = a chain with no base, or a gap in its segments: named on stderr, no key out
# .why the one place "the objects of one snapshot" is derived: the label step, the migrate,
#   the recover, `restore --day`, and the proof each compose it
######################################################################
grove_backup_snapshot_keys_get() {
  local subject="$1" when="$2" keys last count
  if [[ "$when" != *T* ]]; then
    awk -F'\t' -v p="/$subject/date=$when.tar.gz" 'substr($1, length($1) - length(p) + 1) == p { print $1 }' | head -n 1
    return 0
  fi
  keys="$(awk -F'\t' -v p="/$subject/chain=$when/seg=" 'index($1, p) { print substr($1, index($1, p) + length(p), 4) "\t" $1 }' | LC_ALL=C sort)"
  [[ -n "$keys" ]] || { echo "✋ ConstraintError: no segment of $subject at chain $when" >&2; return 2; }
  [[ "$(head -n 1 <<<"$keys" | cut -f1)" == 0000 ]] || { echo "✋ ConstraintError: chain $when of $subject has no base (seg=0000)" >&2; return 2; }
  last="$(tail -n 1 <<<"$keys" | cut -f1)"
  count="$(wc -l <<<"$keys")"
  [[ "$((10#$last + 1))" -eq "$count" ]] || { echo "✋ ConstraintError: chain $when of $subject has a gap in its segments" >&2; return 2; }
  tail -n +2 <<<"$keys" | cut -f2
  head -n 1 <<<"$keys" | cut -f2
}
