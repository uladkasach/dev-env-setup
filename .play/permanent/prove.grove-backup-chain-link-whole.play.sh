#!/usr/bin/env bash
######################################################################
# .what = a symlink that ships whole lands under `whole/`, and the chain's own admit takes it
#
# .why the chain pack prefixes each whole path with `whole/` through a tar transform scoped to
#   member names (`flags=r`). a link must take the same prefix, with its target left as it is,
#   or the segment's own admit refuses its own pack on every pass
#
# guarantee:
#   - READ-ONLY outside a temp dir; no aws
######################################################################

set -u

HERE="$(cd "$(dirname "${BASH_SOURCE[0]}")/../.." && pwd)"
# shellcheck source=/dev/null
source "$HERE/src/grove.provision/5.devtools/5.27.backup/grove.backup.sh"

failed=0
claim() { # <name> <got> <want>
  if [[ "$2" == "$3" ]]; then echo "   • $1 ✔"; else echo "   💥 MalfunctionError: $1 · got '$2', want '$3'" >&2; failed=1; fi
}

echo "🌲 prove.grove-backup-chain-link-whole"

ROOT="$(mktemp -d)"
trap "rm -rf '$ROOT'" EXIT
mkdir -p "$ROOT/dir/projects" "$ROOT/stage/.grove-backup"
echo hello >"$ROOT/dir/projects/file"
ln -s file "$ROOT/dir/projects/link"
printf 'projects/file\0projects/link\0' >"$ROOT/whole.list"

echo "   a whole path that is a link"
LC_ALL=C tar --no-wildcards --no-recursion --sort=name --numeric-owner --transform='flags=r;s|^|whole/|' \
  -C "$ROOT/dir" -cf "$ROOT/seg.tar" --null -T "$ROOT/whole.list"
names="$(tar -tf "$ROOT/seg.tar" | tr '\n' ' ')"
claim "each member, the link too, lands under whole/" "$names" "whole/projects/file whole/projects/link "
claim "the link's target is left as written" "$(tar -tvf "$ROOT/seg.tar" | grep -c -- '-> file$')" 1

echo "   the chain's own admit"
tar -xf "$ROOT/seg.tar" -C "$ROOT/stage"
printf '%s' '{"kind":"chain","version":'"$GROVE_BACKUP_CHAIN_VERSION"',"tails":{},"deletes":[],"cut":[]}' >"$ROOT/stage/.grove-backup/meta.json"
grove_backup_chain_admit "$ROOT/stage" >/dev/null 2>&1; claim "a segment with a whole link is admitted" "$?" 0

[[ "$failed" -eq 0 ]] || exit 1
echo "🌲 all claims passed ✔"
