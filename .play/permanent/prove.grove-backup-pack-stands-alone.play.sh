#!/usr/bin/env bash
######################################################################
# .what = each rule that decides what a pack carries sits in the one file whose hash repacks trees
#
# .why  a quiet tree is packed again only where that hash moves. a rule the pack leaned on from
#   any other file could widen a cut, and each quiet tree would keep the old file, under a ✓
#
# .the claims
#   1. the file, sourced alone, declares every function and every list its functions name
#   2. alone, it packs a tree and a dir of files, and its own admit takes both
#   3. what git ignores and a build makes again never rides, at any depth, in a nested repo too; a
#      `node_modules` a repo tracks or does not ignore does. the change checks pass the same paths
#   4. a call to a function that sits elsewhere is caught, by name (the check bites)
#
# guarantee: writes only inside its own mktemp dir, removed on exit
######################################################################
set -u

HERE="$(cd "$(dirname "${BASH_SOURCE[0]}")/../.." && pwd)"
PACK="$HERE/src/grove.provision/5.devtools/5.27.backup/grove.backup.pack.sh"

fixture="$(mktemp -d)"
trap 'rm -rf "$fixture"' EXIT

failed=0
pass() { echo "   • $1 ✔"; }
fail() { echo "   💥 MalfunctionError: $1" >&2; failed=1; }
claim() { local label="$1"; shift; if "$@"; then pass "$label"; else fail "$label"; fi; }

echo "🌲 prove.grove-backup-pack-stands-alone"

# .what = the names of ours the file's functions use and the file does not declare, one per line
# .why in a shell of its own: this play's names must not stand in for one the file lacks
# .note GROVE_BACKUP_RULES_DIGEST is a cache of the hash itself, set by the agent: no rule
absent_names() {
  bash -c '
    source "$1" || exit 1
    bodies="$(declare -F | sed "s/^declare -f //" | grep "^grove_backup_" | while read -r f; do declare -f "$f"; done)"
    grep -oE "\bgrove_backup_[a-z0-9_]+" <<<"$bodies" | sort -u | while read -r f; do declare -F "$f" >/dev/null || echo "$f"; done
    grep -oE "\bGROVE_BACKUP_[A-Z0-9_]+" <<<"$bodies" | sort -u | while read -r v; do
      [[ "$v" == GROVE_BACKUP_RULES_DIGEST ]] && continue
      declare -p "$v" >/dev/null 2>&1 || grep -qE "\b$v=" <<<"$bodies" || echo "$v"
    done
  ' _ "$1" </dev/null
}

######################################################################
# 1. each name it uses, it declares
######################################################################
absent="$(absent_names "$PACK")"; rc=$?
claim "alone · it loads" test "$rc" -eq 0
claim "alone · it declares each function and each list its functions name${absent:+ (absent: ${absent//$'\n'/, })}" test -z "$absent"

######################################################################
# 2. alone, it packs
######################################################################
tree="$fixture/tree"
gx() { git -c user.name=t -c user.email=t@example.com -c init.defaultBranch=main "$@"; }
gx init -q "$tree"
printf 'node_modules/\n' >"$tree/.gitignore"
printf 'one\n' >"$tree/a.txt"
gx -C "$tree" add . && gx -C "$tree" commit -qm one
printf 'two\n' >"$tree/a.txt"
printf 'new\n' >"$tree/b.txt"
mkdir -p "$fixture/home/.rhachet" "$fixture/work" && printf '1\n' >"$fixture/home/.rhachet/uses"

alone() { bash -c 'set -uo pipefail; source "$1"; GROVE_BACKUP_DISK_FLOOR_KB=0; shift; "$@"' _ "$PACK" "$@" >"$fixture/out" 2>&1; }
claim "alone · it packs a tree, and admits it" alone grove_backup_pack_tree clone "$tree" "$fixture/tree.tar.gz" "$fixture/work" true
claim "alone · the edit and the new file ride" \
  bash -c 'l="$(tar -tzf "$1")"; grep -qx a.txt <<<"$l" && grep -qx b.txt <<<"$l"' _ "$fixture/tree.tar.gz"
claim "alone · it packs a dir of files, and admits it" alone grove_backup_pack_home "$fixture/home" "$fixture/home/.rhachet" "$fixture/home.tar.gz" home
claim "alone · its hash is read" alone grove_backup_pack_rules_digest

######################################################################
# 3. what a tree never carries: git is asked of each path, and no name alone cuts one
######################################################################
deep="$fixture/deep"
gx init -q "$deep"
printf 'node_modules/\n*.bc\nkept/\nwarm/\n.artifact/\n' >"$deep/.gitignore"
put() { mkdir -p "$(dirname "$deep/$1")" && printf 'x\n' >"$deep/$1"; }
put vendored/node_modules/tracked.js
gx -C "$deep" add .gitignore && gx -C "$deep" add -f vendored && gx -C "$deep" commit -qm one
printf 'edited\n' >"$deep/vendored/node_modules/tracked.js"
put node_modules/top.js
put 'app/[id]/node_modules/glob.js'; put 'app/[id]/page.ts'
put pkg/node_modules/new-dir.js; put pkg/index.ts
put pkg/deep/lib.bc; put src/a.bc; put src/a.ts
put kept/notes.md; put kept/node_modules/in-kept.js; put kept/sub/b.jsc; put kept/dist/out.txt
put .artifact/big.bin
gx init -q "$deep/sub"
printf 'node_modules/\n' >"$deep/sub/.gitignore"; put sub/node_modules/nested.js; put sub/work.ts
gx init -q "$deep/open"; put open/node_modules/no-ignore.js

claim "never carried · it packs" alone grove_backup_pack_tree clone "$deep" "$fixture/deep.tar.gz" "$fixture/work" true
tar -tzf "$fixture/deep.tar.gz" | grep -v '^\.grove-backup' >"$fixture/deep.list"
rides() { grep -qxF "$1" "$fixture/deep.list"; }
cut_out() { ! rides "$1"; }
for rel in node_modules/top.js 'app/[id]/node_modules/glob.js' pkg/node_modules/new-dir.js pkg/deep/lib.bc src/a.bc \
           kept/node_modules/in-kept.js kept/sub/b.jsc .artifact/big.bin sub/node_modules/nested.js; do
  claim "never carried · $rel" cut_out "$rel"
done
for rel in vendored/node_modules/tracked.js 'app/[id]/page.ts' pkg/index.ts src/a.ts kept/notes.md kept/dist/out.txt \
           sub/work.ts open/node_modules/no-ignore.js; do
  claim "carried · $rel" rides "$rel"
done

# the change checks pass the same paths: a rebuild moves none, and work moves the tree
stamp="$fixture/stamp"
moved() { alone grove_backup_unit_moved_path "$deep" "$stamp" tree; cat "$fixture/out"; }
touch "$stamp"; sleep 0.05
for rel in 'app/[id]/node_modules/glob.js' src/a.bc kept/sub/b.jsc sub/node_modules/nested.js; do printf 'again\n' >"$deep/$rel"; done
claim "quiet · a rebuild moves no path a pack carries" test -z "$(moved)"
printf 'again\n' >"$deep/vendored/node_modules/tracked.js"
claim "moved · an edit to a tracked file under node_modules is named" test "$(moved)" == "$deep/vendored/node_modules/tracked.js"

######################################################################
# 4. the check bites
######################################################################
sed 's/^grove_backup_dir_is_rebuilt() {$/&\n  grove_backup_rule_from_elsewhere; : "$GROVE_BACKUP_LIST_FROM_ELSEWHERE"/' "$PACK" >"$fixture/planted.sh"
planted="$(absent_names "$fixture/planted.sh")"
claim "bites · a function that sits elsewhere is named" grep -qx grove_backup_rule_from_elsewhere <<<"$planted"
claim "bites · a list that sits elsewhere is named" grep -qx GROVE_BACKUP_LIST_FROM_ELSEWHERE <<<"$planted"

if [[ "$failed" -ne 0 ]]; then
  sed 's/^/      │ /' "$fixture/out" >&2
  echo "💥 MalfunctionError: a claim failed" >&2
  exit 1
fi
echo "🌲 all claims pass ✔"
