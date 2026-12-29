#!/usr/bin/env bash
######################################################################
# .what = one function writes a snapshot's key, and one reads it; no other code spells `date=`
#
# .why a second reader of the key drifts from the first: the day a subject gains a shape, one lister
#   counts it and the other skips it, and a snapshot that is in the bucket reads as absent. so the
#   shape is spelled in `grove_backup_key` and `grove_backup_key_parse` alone, and each lister asks
#
# guarantee:
#   - READ-ONLY: it reads the checkout, and writes one scratch dir of its own
######################################################################
set -u

HERE="$(cd "$(dirname "${BASH_SOURCE[0]}")/../.." && pwd)"
ENGINE="$HERE/src/grove.provision/5.devtools/5.27.backup"
SKILLS="$HERE/.agent/repo=.this/role=any/skills"

failed=0
claim() { # <name> <got> <want>
  if [[ "$2" == "$3" ]]; then echo "   • $1 ✔"; else echo "   💥 MalfunctionError: $1 · got '$2', want '$3'" >&2; failed=1; fi
}

echo "🌲 prove.grove-backup-one-key-parse"

scratch="$(mktemp -d)"
trap 'rm -rf "$scratch"' EXIT

# the functions of <files…> that spell the key's day field, each named once. a comment is skipped, and so
#   is a line a human reads (an example key in a help text)
key_spellers() {
  awk '
    FNR == 1 { fn = "top of " FILENAME; sub(/.*\//, "", fn) }
    /^[a-z_][a-z0-9_]*\(\)/ { fn = $0; sub(/\(\).*/, "", fn) }
    /^[[:space:]]*#/ { next }
    /^[[:space:]]*echo / { next }
    /date=/ { print fn }' "$@" | sort -u | paste -sd,
}

mapfile -t files < <(find "$ENGINE" -type f; find "$SKILLS" -maxdepth 1 -type f \( -name 'git.*backup*.sh' -o -name 'grove.backup*.sh' \))
claim "the engine and its skills are read" "$([[ "${#files[@]}" -ge 15 ]] && echo yes || echo "${#files[@]} files")" yes
claim "only the key's writer and its one reader spell the day field" "$(key_spellers "${files[@]}")" "grove_backup_key,grove_backup_key_parse"

# the read bites: a lister that spells it by hand is named
printf 'some_lister() {\n  [[ "$1" == */date=*.tar.gz ]]\n}\n# a comment may say date=\necho "an example: date=2026-12-10"\n' >"$scratch/second.sh"
claim "a second reader is named" "$(key_spellers "$scratch/second.sh")" some_lister

# the pair agrees: each shape the writer makes, the reader takes apart into what went in
# shellcheck source=/dev/null
source "$ENGINE/grove.backup.sh"
pair_of() { grove_backup_key grove-1 "$1" 2026-12-10 | grove_backup_key_parse | cut -f1-5 | tr '\t' ' '; }
for unit in user=u/home=.claude user=u/org=o/orphan=x user=u/org=o/repo=r/setaside=s user=u/org=o/repo=r/tree=t user=u/org=o/repo=r/tree=t/actors; do
  claim "written, then read back · $unit" "$(pair_of "$unit")" "daily in grove-1 $unit 2026-12-10"
done

[[ "$failed" -ne 0 ]] && { echo "💥 MalfunctionError: a claim failed" >&2; exit 1; }
echo "🌲 all claims passed ✔"
