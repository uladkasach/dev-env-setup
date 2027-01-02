#!/usr/bin/env bash
######################################################################
# .what = `prove.brief-pointers-reach` fails on a dead pointer, and lets two kinds by: a path git ignores, and a
#   brief of a package that is not installed here
#
# .why  = each exemption is a hole in that play. so each is asked with its twin beside it, one step from it, that
#   must still fail: take the ignore line out, or install the package, and the same pointer is a fault
#
# guarantee:
#   - no network; each corpus is a git repo of its own, under one temp dir
######################################################################
set -u

HERE="$(cd "$(dirname "${BASH_SOURCE[0]}")/../.." && pwd)"
fixture="$(mktemp -d)"
trap 'rm -rf "$fixture"' EXIT

failed=0
claim() { # <name> <got> <want>
  [[ "$2" == "$3" ]] && { echo "   • $1 ✔"; return; }
  echo "   💥 MalfunctionError: $1 · got '$2', want '$3'" >&2
  failed=1
}

echo "🌲 prove.brief-pointers-reach-parts-each-case"

# the play reads this file too, as one of the repo: the dir's name in a variable keeps a made-up path out of its sight
b=briefs
role=.agent/repo=acme/role=guide
mod=.agent/repo=.mods/role=guide
package=node_modules/rhachet-roles-acme/dist/domain.roles/guide

# .what = a repo with one role and one brief, which a note points at; then whatever the case adds
corpus() {
  rm -rf "$fixture/repo"
  mkdir -p "$fixture/repo/.play/permanent" "$fixture/repo/$role/$b"
  cd "$fixture/repo" || exit 1
  git init -q
  cp "$HERE/.play/permanent/prove.brief-pointers-reach.play.sh" .play/permanent/
  printf '# waves\n' >"$role/$b/waves.md"
  printf 'read %s\n' "$role/$b/waves.md" >note.md
  printf 'node_modules/\n' >.gitignore
}
# .what = what the play says of that repo: its exit, and how many it let by
verdict() {
  # the play's own file is in no index: it cites paths of the real repo
  git add .gitignore note.md .agent && bash .play/permanent/prove.brief-pointers-reach.play.sh >"$fixture/out" 2>&1
  printf '%s · %s let by' "$?" "$(sed -n 's/^.*└─ \([0-9]*\) unplaceable.*$/\1/p' "$fixture/out")"
}
says() { grep -qF -- "$1" "$fixture/out" && echo yes || echo no; }

corpus
claim "each pointer reaches" "$(verdict)" "0 · 0 let by"

echo "   a path git ignores"
corpus
printf 'and %s\n' "$role/$b/per-box.md" >>note.md
claim "a file that is not there, and git does not ignore: a fault" "$(verdict)" "1 · 0 let by"
printf '%s\n' "$role/$b/per-box.md" >>.gitignore
claim "the same pointer, once .gitignore names the file: let by" "$(verdict)" "0 · 1 let by"
claim "and it says why" "$(says 'is git-ignored: each box makes its own')" yes

echo "   a mod's boot.yml, which may name a brief of the role it mods"
corpus
mkdir -p "$mod"
printf 'of: acme/guide@1.0.0\nalways:\n  %s:\n    ref:\n      - %s/tides.md\n' "$b" "$b" >"$mod/boot.yml"
claim "that package is not installed here: let by" "$(verdict)" "0 · 1 let by"
claim "and it says why" "$(says 'which is not installed here')" yes
mkdir -p "$package/$b"
claim "the same pointer, once it is installed, and has no such brief: a fault" "$(verdict)" "1 · 0 let by"
printf '# tides\n' >"$package/$b/tides.md"
claim "and once it has that brief: it reaches" "$(verdict)" "0 · 0 let by"

[[ "$failed" -ne 0 ]] && { echo "💥 MalfunctionError: a claim failed" >&2; exit 1; }
echo "🌲 all claims passed ✔"
exit 0
