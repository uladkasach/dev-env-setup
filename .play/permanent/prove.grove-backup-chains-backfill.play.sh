#!/usr/bin/env bash
######################################################################
# .what = `git.grove.backup.backfill --what chains` turns each old chain into one whole file, proven, and
#   no chain goes before each one has its own
#
# .why a chain is the one copy of what a crew said in a time that is past. a file that reads as done and
#   lays short would let that copy go
#
# .the case
#   the golden bucket has three chains the last chain writer put (engine v3): two of one `~/.claude`, one of
#   a tree's conversation. beside it, each dir as it stood when its chain ended, copied then with plain `cp`
#
# guarantee:
#   - no aws: the bucket is a dir
######################################################################
set -u

HERE="$(cd "$(dirname "${BASH_SOURCE[0]}")/../.." && pwd)"
# shellcheck source=/dev/null
source "$HERE/.agent/repo=.this/role=any/skills/git.grove.backup.backfill.sh"
GOLDEN="$HERE/.play/permanent/prove.grove-backup-chains-backfill.golden"

failed=0
claim() { # <name> <got> <want>
  if [[ "$2" == "$3" ]]; then echo "   • $1 ✔"; else echo "   💥 MalfunctionError: $1 · got '$2', want '$3'" >&2; failed=1; fi
}

echo "🌲 prove.grove-backup-chains-backfill"

ROOT="$(mktemp -d)"
trap 'rm -rf "$ROOT"' EXIT
BUCKET="$ROOT/bucket"
mkdir -p "$ROOT/as-of" "$ROOT/home"
tar -xzf "$GOLDEN/as-of.tar.gz" -C "$ROOT/as-of"

GROVE_BACKUP_DISK_FLOOR_KB=0
grove_backup_reach_check() { GROVE_BACKUP_GROVE=g; GROVE_BACKUP_BUCKET=bkt; }
grove_backup_state_dir() { printf '%s/recs' "$ROOT"; }
grove_backup_s3_list() {
  local f key
  : >"$2"
  while IFS= read -r f; do
    key="${f#"$BUCKET"/}"
    [[ "$key" == "$1"* ]] && printf '%s\t%s\tSTANDARD\t%s\n' "$key" "$(date -u -r "$f" +%FT%T+00:00)" "$(stat -c %s "$f")" >>"$2"
  done < <(find "$BUCKET" -type f -name '*.tar.gz' | sort)
  return 0
}
grove_backup_s3_head() {
  [[ -f "$BUCKET/$1" ]] || return 6
  printf '%s\tSTANDARD\tNone\n' "$(gzip -dc "$BUCKET/$1" | sha256sum | cut -c1-64)" >"$2"
}
PUT=ok        # ok · refused (from the put after PUTS_OK on) · dies (the put lands, and the run is cut there)
PUTS_OK=0
grove_backup_s3_put() {
  [[ "$PUT" == refused && "$(wc -l <"$ROOT/puts")" -ge "$PUTS_OK" ]] && { GROVE_BACKUP_AWS_ERR="AccessDenied: this put is refused"; return 3; }
  mkdir -p "$(dirname "$BUCKET/$2")" && cp "$1" "$BUCKET/$2" && echo "$2" >>"$ROOT/puts"
  [[ "$PUT" == dies ]] && exit 137
  return 0
}
GET=ok        # ok · fault (a segment does not come down) · torn (a whole file comes back with other bytes)
grove_backup_s3_get() {
  [[ "$GET" == fault && "$1" == */seg=0001.tar.gz ]] && { GROVE_BACKUP_AWS_ERR="the endpoint reset the connection"; return 5; }
  cp "$BUCKET/$1" "$2"
  [[ "$GET" == torn && "$1" == */date=* ]] || return 0
  rm -rf "$ROOT/torn"; mkdir -p "$ROOT/torn" && tar -xzf "$2" -C "$ROOT/torn"
  find "$ROOT/torn/projects" -name 'a.jsonl' -exec truncate -s 11 {} +
  tar -czf "$2" -C "$ROOT/torn" .
}
grove_backup_tag_get() { awk -F'\t' -v k="$1" '$1 == k { print $2 }' "$ROOT/tags" | tail -n 1 >"$2"; }
DENY=0
# the write the skill's own counter wraps, so a plan that writes is seen
backfill_orig_grove_backup_tag_set() { [[ "$DENY" -eq 1 ]] && return 3; printf '%s\t%s\n' "$1" "$2" >>"$ROOT/tags"; }

b="grove=g/bound=inside/user=u"
home="$b/home=.claude"
talk="$b/org=acme/repo=widget/tree=widget/actors"
fresh() { # the bucket as the last chain writer left it, and a box with no receipt
  rm -rf "$BUCKET" "$ROOT/recs" "$ROOT/home"; mkdir -p "$BUCKET" "$ROOT/recs/chains" "$ROOT/home"
  tar -xzf "$GOLDEN/bucket.tar.gz" -C "$BUCKET"
  : >"$ROOT/tags"; : >"$ROOT/puts"; echo 2026-11-01 >"$ROOT/recs/since.txt"
  PUT=ok GET=ok DENY=0 PUTS_OK=0
}
run() { ( HOME="$ROOT/home"; backfill_main --what chains "$@" ) >"$ROOT/out" 2>&1; }
files() { (cd "$BUCKET" && find . -name 'date=*.tar.gz' -printf '%P\n' | sort | sed -e "s#^$b/##" | paste -sd' '); }
segs() { find "$BUCKET" -name 'seg=*.tar.gz' | wc -l; }
gone() { awk -F'\t' '$2 == "migrate"' "$ROOT/tags" | wc -l; }
age_receipts() { awk -F'\t' -v OFS='\t' '{ $6 -= 8 * 86400; print }' "$ROOT/recs/chains.receipts.tsv" >"$ROOT/aged" && mv "$ROOT/aged" "$ROOT/recs/chains.receipts.tsv"; }
# does the file at <key> have what <dir> of the golden copies has? compared with no code of ours
lays() { # <key> <as-of dir>
  rm -rf "$ROOT/laid"; mkdir -p "$ROOT/laid"
  tar -xzf "$BUCKET/$1" -C "$ROOT/laid" 2>/dev/null || { echo "no file"; return; }
  rm -rf "$ROOT/laid/.grove-backup"
  diff -r --no-dereference "$ROOT/as-of/$2" "$ROOT/laid" >"$ROOT/laid.diff" 2>&1 && echo same || echo differs
}
# shellcheck source=/dev/null
source "$HERE/.play/permanent/play.snap.operations.sh"
snapdir="$HERE/.play/permanent/prove.grove-backup-chains-backfill.snap"
# a gzip of another version makes a file a few bytes more or less
snap() { play_snap_verify dir="$snapdir" name="$1" actual="$(sed -E -e 's/ · [0-9]+ B\b/ · <size>/g' -e "s|$ROOT|<root>|g" -e "s|$HERE|<checkout>|g" "$ROOT/out")" || failed=1; }

echo "   plan"
fresh; run; rc=$?
claim "plan · exits 0" "$rc" 0
snap plan
claim "plan · puts no file, and tags naught" "$(files)$(cat "$ROOT/tags")" ""
claim "plan · writes no receipt" "$(cat "$ROOT/recs/chains.receipts.tsv" 2>/dev/null)" ""

echo "   apply: each chain is one whole file at its own last day"
run --mode apply; rc=$?
claim "apply · exits 0" "$rc" 0
snap apply
claim "apply · one file per chain, at the day of its last segment" "$(files)" \
  "home=.claude/date=2026-12-02.tar.gz home=.claude/date=2026-12-04.tar.gz org=acme/repo=widget/tree=widget/actors/date=2026-12-03.tar.gz"
claim "apply · the first lays the dir as it stood then: a tail joined, a file gone, a link" "$(lays "$home/date=2026-12-02.tar.gz" home.1)" same
claim "apply · the second lays the dir as it stood at its end" "$(lays "$home/date=2026-12-04.tar.gz" home.2)" same
claim "apply · the tree's conversation lays as it stood" "$(lays "$talk/date=2026-12-03.tar.gz" talk)" same
claim "apply · no chain goes" "$(segs) $(gone)" "7 0"
claim "apply · each file has its label" "$(grep 'home=.claude' "$ROOT/tags" | sed 's|.*/date=||; s|\.tar\.gz||' | tr '\t' ' ' | sort | paste -sd,)" "2026-12-02 day,2026-12-04 keep"
claim "apply · it leaves no scratch behind" "$(find "$ROOT/home/.cache/grove-backup" -mindepth 1 | wc -l)" 0

echo "   a rerun writes naught"
run --mode apply; rc=$?
claim "rerun · exits 0" "$rc" 0
snap rerun
claim "rerun · no further put" "$(wc -l <"$ROOT/puts")" 3

echo "   let go: its plan, then its own run"
run --let-go; rc=$?
claim "let go, plan · exits 0" "$rc" 0
snap let-go.plan
claim "let go, plan · tags naught" "$(gone)" 0
DENY=1; run --let-go --mode apply; rc=$?; DENY=0
claim "let go, no grant · exits 2" "$rc" 2
snap refuse.let-go.no-grant
claim "let go, no grant · the box's records stay" "$(test -d "$ROOT/recs/chains" && echo there)" there
run --let-go --mode apply; rc=$?
claim "let go · exits 0" "$rc" 0
snap let-go.apply
claim "let go · each segment is tagged, and no whole file is" "$(awk -F'\t' '$2 == "migrate" && $1 ~ /seg=/' "$ROOT/tags" | wc -l) $(awk -F'\t' '$2 == "migrate" && $1 !~ /seg=/' "$ROOT/tags" | wc -l)" "7 0"
claim "let go · a chain's base goes last" "$(awk -F'\t' '$2 == "migrate"' "$ROOT/tags" | grep '2026-12-01T0900Z' | grep -o 'seg=....' | paste -sd,)" "seg=0002,seg=0001,seg=0000"
claim "let go · the box's chain records are gone" "$(test -e "$ROOT/recs/chains" || echo gone)" gone

echo "   let go, one receipt short: no chain goes"
fresh; run --let-go --mode apply; rc=$?
claim "let go before any file · exits 2" "$rc" 2
snap refuse.let-go.no-receipt
run --mode apply
sed -i '/2026-12-03T0900Z/d' "$ROOT/recs/chains.receipts.tsv"
run --let-go --mode apply; rc=$?
claim "one receipt short · exits 2" "$rc" 2
snap refuse.let-go.one-short
claim "one receipt short · no chain goes" "$(gone)" 0
fresh; run --mode apply; rm "$BUCKET/$home/date=2026-12-02.tar.gz"
run --let-go --mode apply; rc=$?
claim "a receipt whose file is gone · exits 2" "$rc" 2
snap refuse.let-go.file-gone
claim "a receipt whose file is gone · no chain goes" "$(gone)" 0
# eight days on, that day's file was let go by its own label, and a newer one stands
age_receipts
run --let-go --mode apply; rc=$?
claim "a file its own label let go since · exits 0" "$rc" 0
fresh; run --mode apply; rm "$BUCKET/$home/date=2026-12-04.tar.gz"; age_receipts
run --let-go --mode apply; rc=$?
claim "the newest file gone, at any age · exits 2" "$rc" 2

echo "   a refused put ends the run there, and a rerun begins there"
fresh; PUT=refused PUTS_OK=1; run --mode apply; rc=$?
claim "refused put · exits 1" "$rc" 1
snap fault.put
claim "refused put · the chain before it is done, and no chain goes" "$(files) $(segs)" "home=.claude/date=2026-12-02.tar.gz 7"
PUT=ok; run --mode apply; rc=$?
claim "refused put, rerun · exits 0" "$rc" 0
snap rerun.after-fault
claim "refused put, rerun · puts what was left, each once" "$(wc -l <"$ROOT/puts")" 3

echo "   a run cut right after its put knows its own file"
fresh; PUT=dies; run --mode apply
claim "cut midway · one file, and no receipt but the first word" "$(files) $(cut -f1 "$ROOT/recs/chains.receipts.tsv")" "home=.claude/date=2026-12-02.tar.gz began"
PUT=ok; run --mode apply; rc=$?
claim "cut midway, rerun · exits 0" "$rc" 0
claim "cut midway, rerun · it is proven, never read as a pass's" "$(awk -F'\t' '$1 != "began" { print $1 }' "$ROOT/recs/chains.receipts.tsv" | paste -sd,)" "whole,whole,whole"
claim "cut midway, rerun · no second put of the same bytes" "$(wc -l <"$ROOT/puts")" 3

echo "   a file that does not lay as its chain does"
fresh; GET=torn; run --mode apply; rc=$?
claim "a difference · exits 1" "$rc" 1
snap fault.differs
claim "a difference · no receipt says whole" "$(grep -c '^whole' "$ROOT/recs/chains.receipts.tsv")" 0
GET=ok; run --mode apply; rc=$?
claim "a difference, rerun · exits 0" "$rc" 0

echo "   a segment that does not come down is a fault, never a gap"
fresh; GET=fault; run --mode apply; rc=$?
claim "an unread segment · exits 1" "$rc" 1
snap fault.unread
claim "an unread segment · no receipt, no file" "$(files)$(cat "$ROOT/recs/chains.receipts.tsv" 2>/dev/null)" ""

echo "   a gap: what lays ahead of it is kept, and the loss has a name and an hour"
fresh; rm "$BUCKET/$home/chain=2026-12-01T0900Z/seg=0001.tar.gz"
run; claim "a gap · the plan names it" "$(grep -c 'seg 0001 is absent: lost from 2026-12-01T09:00Z on' "$ROOT/out")" 1
snap plan.gap
run --mode apply; rc=$?
claim "a gap · exits 2" "$rc" 2
snap refuse.gap
claim "a gap · its file stands at the day it lays through; each other is done" "$(files)" \
  "home=.claude/date=2026-12-01.tar.gz home=.claude/date=2026-12-04.tar.gz org=acme/repo=widget/tree=widget/actors/date=2026-12-03.tar.gz"
claim "a gap · that file has the base's lines" "$(tar -xzOf "$BUCKET/$home/date=2026-12-01.tar.gz" ./projects/p/a.jsonl)" '{"line":1}'
claim "a gap · no chain goes" "$(segs) $(gone)" "6 0"
run --mode apply; rc=$?
claim "a gap, rerun · still exits 2: the loss stands until a human lets it go" "$rc" 2
run --let-go --mode apply; rc=$?
claim "a gap, let go on the human's word · exits 0" "$rc" 0
snap let-go.gap

echo "   a chain with no base lays naught"
fresh; rm "$BUCKET/$home/chain=2026-12-01T0900Z/seg=0000.tar.gz"
run --mode apply; rc=$?
claim "no base · exits 2" "$rc" 2
snap refuse.no-base

echo "   the day has a file already"
fresh; mkdir -p "$ROOT/newer" && printf 'a pass wrote this\n' >"$ROOT/newer/note.txt"
tar -czf "$BUCKET/$home/date=2026-12-04.tar.gz" -C "$ROOT/newer" . && touch -d '2026-12-04T18:00Z' "$BUCKET/$home/date=2026-12-04.tar.gz"
run --mode apply; rc=$?
claim "a newer file · exits 0" "$rc" 0
snap covered
claim "a newer file · it stands as it was" "$(tar -xzOf "$BUCKET/$home/date=2026-12-04.tar.gz" ./note.txt)" "a pass wrote this"
fresh; tar -czf "$BUCKET/$home/date=2026-12-04.tar.gz" -C "$ROOT/newer" . && touch -d '2026-12-04T03:00Z' "$BUCKET/$home/date=2026-12-04.tar.gz"
run --mode apply
claim "an older file · the chain, which ends later, is written over it" "$(lays "$home/date=2026-12-04.tar.gz" home.2)" same

echo "   two chains of one day: the later one's end is that day's file"
# a copy into the bound stamps each segment anew, so the first chain reads as put after the second began
fresh; touch -d '2026-12-06T00:00Z' "$BUCKET/$home/chain=2026-12-01T0900Z"/*
run --mode apply; rc=$?
claim "one day · exits 0" "$rc" 0
claim "one day · one file, the later chain's" "$(files | tr ' ' '\n' | grep -c 'home=.claude') $(lays "$home/date=2026-12-04.tar.gz" home.2)" "1 same"

echo "   a second backfill at once is refused"
fresh; exec 7>"$ROOT/recs/chains.lock"; flock -n 7
run --mode apply; rc=$?; exec 7>&-
claim "a backfill active already · exits 2" "$rc" 2
snap refuse.lock

echo "   a bucket with no chain"
fresh; find "$BUCKET" -name 'seg=*' -delete
run --mode apply; rc=$?
claim "no chain · exits 0" "$rc" 0
snap none

echo "   refusals"
run --what tails; rc=$?
claim "a bad step · exits 2" "$rc" 2
snap refuse.bad-what
( backfill_main --let-go ) >"$ROOT/out" 2>&1; rc=$?
claim "--let-go over the labels · exits 2" "$rc" 2
snap refuse.let-go.labels
( backfill_main --help ) >"$ROOT/out" 2>&1; snap help

[[ "$failed" -ne 0 ]] && { sed 's/^/      │ /' "$ROOT/out" >&2; echo "💥 MalfunctionError: a claim failed" >&2; exit 1; }
echo "🌲 all claims passed ✔"
