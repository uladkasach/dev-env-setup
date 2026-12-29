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

# .what = each unit's LATEST daily object, from list lines on stdin
#   in:  "key<TAB>lastmod<TAB>class<TAB>size" (as grove_backup_s3_list writes)
#   out: "unit<TAB>key<TAB>class<TAB>size", one per unit; an absent class reads STANDARD
# 🛑 .why latest ranks by PUT DATE (grove_backup_put_date_get: the earlier of the key day and the
#   `lastmod` day), then `lastmod`, then the key. a key dated ahead (a wrong clock) never wins by
#   text, and a recover's copy, whose `lastmod` is now and whose key day is old, never outranks the
#   real newest [i001]
# .why a key that names no day's snapshot is no subject: a probe or a stray key in the bound lists
#   as naught [i009]
grove_backup_units_latest() {
  local kind lane unit day key lastmod class size
  grove_backup_key_parse | while IFS=$'\t' read -r kind lane _ unit day key lastmod class size; do
    [[ "$kind" == daily && "$lane" != else ]] || continue
    printf '%s\t%s\t%s\t%s\t%s\t%s\n' "$unit" "$(grove_backup_put_date_get "$day" "$lastmod")" "$lastmod" "$key" "${class:-STANDARD}" "${size:-0}"
  done | LC_ALL=C sort -t$'\t' -k1,1 -k2,2 -k3,3 -k4,4 \
    | awk -F'\t' '{ latest[$1] = $1 "\t" $4 "\t" $5 "\t" $6 } END { for (u in latest) print latest[u] }' \
    | sort -t$'\t' -k1,1
}

# .what = every unit a human may restore, from list lines on stdin: each unit's latest object
#   (grove_backup_units_latest), less each conversation whose tree is listed
#   out: as grove_backup_units_latest, sorted by unit
# .why one list for `get` and the restore alike: a tree's conversation lists beside it and lays right
#   after it, never apart; one whose tree never landed still lists, and lays alone
grove_backup_units_listed() { grove_backup_units_latest | grove_backup_units_less_beside; }

# .what = units_latest lines on stdin, less each conversation whose tree is among them
grove_backup_units_less_beside() {
  awk -F'\t' '
    { line[NR] = $0; unit[NR] = $1; seen[$1] = 1 }
    END { for (i = 1; i <= NR; i++) { tree = unit[i]
      if (tree ~ /\/tree=[^\/]+\/actors$/) { sub(/\/actors$/, "", tree); if (tree in seen) continue }
      print line[i] } }'
}

# .what = one field of one unit's entry in a units_latest file: key, class, or size
# .why the column order lives here, beside grove_backup_units_latest, which writes it
grove_backup_units_latest_field() {
  local file="$1" unit="$2" col
  case "$3" in key) col=2 ;; class) col=3 ;; size) col=4 ;; *) return 2 ;; esac
  awk -F'\t' -v u="$unit" -v c="$col" '$1 == u { print $c }' "$file"
}

######################################################################
# the retention windows — how long each class stays in the bucket, in days
#
# .why the numbers live here, beside the reads that show them: `get --list` hides a snapshot
#   past its class window, and the infra dispatch carries the same numbers into the rules
#   (the parity claim against infra's rules is owed with the infra dispatch, phase 11, F52)
######################################################################
declare -gA GROVE_BACKUP_CLASS_WINDOW_DAYS=([day]=7 [week]=31)

# .what = days a snapshot that left view stays recoverable (i005): the noncurrent window of every class
GROVE_BACKUP_RECOVER_WINDOW_DAYS=3

# .what = does this key name a snapshot? rc 0 = yes
# .why a dot prefix names a record the backup keeps beside its snapshots (the migration
#   receipt, `.proof/`), never a snapshot: no list, no keeper read, and no count takes it
grove_backup_key_is_snapshot() { [[ "$1" != */.* ]]; }

# .what = how many days' snapshots of the bound a list file names (a dot path, such as the receipt, is no
#   snapshot; a key of the old lane is outside the bound and uncounted)
#   usage: grove_backup_bound_snapshot_count_get <list file>
# .why the one count the migration receipt writes and the forest read compares: the bound alone, so a
#   purge of the old lane never moves it
grove_backup_bound_snapshot_count_get() {
  grove_backup_key_parse <"$1" | awk -F'\t' '$1 == "daily" && $2 == "in" { n++ } END { print n + 0 }'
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
# usage: grove_backup_put_date_get <key day> <lastmod>
# .why the earlier of two days: a box clock AHEAD writes a key day past its `lastmod`, so
#   `lastmod` wins; a recover's copy stamps a `lastmod` past its key day, so the key wins
######################################################################
grove_backup_put_date_get() {
  local key_day="$1" lastmod="$2" mod_day
  mod_day="$(date -u -d "$lastmod" +%F 2>/dev/null)" || { printf '%s' "$key_day"; return 0; }
  [[ "$mod_day" < "$key_day" ]] && printf '%s' "$mod_day" || printf '%s' "$key_day"
}

######################################################################
# .what = the key of ONE day's snapshot of one subject, or empty
# usage: grove_backup_snapshot_key_get <subject> <day>   (list lines on stdin)
# .why the one place "the object of one snapshot" is derived: the label step, the migrate,
#   the recover, and the proof each compose it
######################################################################
grove_backup_snapshot_key_get() {
  grove_backup_key_parse | awk -F'\t' -v s="$1" -v d="$2" '$1 == "daily" && $2 != "else" && $4 == s && $5 == d && !f { print $6; f = 1 }'
}

# .what = the newest snapshot of one subject at or before a day, or empty
# usage: grove_backup_snapshot_key_by <subject> <day>   (list lines on stdin)
# .why at or before: a file goes up only on a day its subject changed, so what stood on a day is in the
#   newest one up to it. a tree and its conversation change on days of their own
grove_backup_snapshot_key_by() {
  grove_backup_key_parse | awk -F'\t' -v s="$1" -v d="$2" '
    $1 == "daily" && $2 != "else" && $4 == s && $5 <= d && $5 > top { top = $5; key = $6 }
    END { if (key != "") print key }'
}
