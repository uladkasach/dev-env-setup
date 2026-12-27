#!/usr/bin/env bash
######################################################################
# .what = the tag seams, over a stub of the one aws call: what each sends, and where it stops
#
# .why a tag write reaches the bucket's expiry rules, so it is claimed before any grove runs it:
#   it writes `ttl` alone, it refuses a key outside the grove's bound, and a set of many stops
#   at the first fault, so a chain's base (last) never carries a tag its tail lacks [i001]
#
# guarantee:
#   - READ-ONLY, no aws: `grove_backup_aws` is replaced by a recorder
######################################################################

set -u

HERE="$(cd "$(dirname "${BASH_SOURCE[0]}")/../.." && pwd)"
# shellcheck source=/dev/null
source "$HERE/src/grove.provision/5.devtools/5.27.backup/grove.backup.sh"

failed=0
claim() { # <name> <got> <want>
  if [[ "$2" == "$3" ]]; then echo "   • $1 ✔"; else echo "   💥 MalfunctionError: $1 · got '$2', want '$3'" >&2; failed=1; fi
}

echo "🌲 prove.grove-backup-tag-seams"

GROVE_BACKUP_BUCKET=bkt
GROVE_BACKUP_GROVE=g
CALLS="$(mktemp)"
FAIL_ON=""
GROVE_BACKUP_TAG_ANSWER=""
grove_backup_aws() { # <verb> <out> <args...> — the recorder
  local verb="$1" out="$2"
  shift 2
  printf '%s\t%s\n' "$verb" "$*" >>"$CALLS"
  [[ -n "$FAIL_ON" && "$*" == *"$FAIL_ON"* ]] && return 5
  printf '%s\n' "$GROVE_BACKUP_TAG_ANSWER" >"$out"
  return 0
}

inside="grove=g/bound=inside"

echo "   tag_set · one key, one ttl"
: >"$CALLS"
grove_backup_tag_set "$inside/user=u/clone=r/date=2026-12-14.tar.gz" day; rc=$?
claim "it succeeds" "$rc" 0
claim "it is one PutObjectTagging call" "$(cut -f1 "$CALLS")" s3:PutObjectTagging
claim "it names ttl alone" "$(grep -c '"Key":"ttl"' "$CALLS")" 1
claim "it carries the value" "$(grep -c '"Value":"day"' "$CALLS")" 1

echo "   tag_set · a key outside the grove's bound is refused before any call"
: >"$CALLS"
grove_backup_tag_set "grove=other/bound=inside/user=u/clone=r/date=2026-12-14.tar.gz" day >/dev/null 2>&1; rc=$?
claim "another grove's key is refused, rc 7" "$rc" 7
grove_backup_tag_set "grove=g/user=u/clone=r/date=2026-12-14.tar.gz" day >/dev/null 2>&1; rc=$?
claim "a key outside bound=inside is refused, rc 7" "$rc" 7
claim "no aws call was made" "$(wc -l <"$CALLS" | tr -d ' ')" 0

echo "   tags_set · a snapshot's keys, in order, stopped at the first fault"
: >"$CALLS"
grove_backup_tags_set week "$inside/a/seg=0001.tar.gz" "$inside/a/seg=0002.tar.gz" "$inside/a/seg=0000.tar.gz"; rc=$?
claim "all three succeed" "$rc" 0
claim "three calls" "$(wc -l <"$CALLS" | tr -d ' ')" 3
claim "the base is last" "$(tail -n 1 "$CALLS" | grep -c 'seg=0000')" 1
: >"$CALLS"
FAIL_ON="seg=0002"
grove_backup_tags_set week "$inside/a/seg=0001.tar.gz" "$inside/a/seg=0002.tar.gz" "$inside/a/seg=0000.tar.gz"; rc=$?
FAIL_ON=""
claim "a fault returns its own rc" "$rc" 5
claim "the base is never called after a fault" "$(grep -c 'seg=0000' "$CALLS")" 0

echo "   tag_get · the value, and empty for no tag"
out="$(mktemp)"
GROVE_BACKUP_TAG_ANSWER="month"
grove_backup_tag_get "$inside/user=u/clone=r/date=2026-12-14.tar.gz" "$out"; rc=$?
claim "a tagged object reads its ttl" "$(cat "$out")" month
GROVE_BACKUP_TAG_ANSWER="None"
grove_backup_tag_get "$inside/user=u/clone=r/date=2026-12-14.tar.gz" "$out"
claim "an untagged object reads empty" "$(cat "$out")" ""
rm -f "$out" "$CALLS"

[[ "$failed" -ne 0 ]] && exit 1
echo "🌲 all claims passed ✔"
exit 0
