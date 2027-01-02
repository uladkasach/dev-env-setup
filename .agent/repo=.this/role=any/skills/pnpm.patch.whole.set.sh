#!/usr/bin/env bash
######################################################################
# .what = write a pnpm patch that swaps each named file whole: delete, then create
#
# .why
#   - a package can ship a file read-only (0555). pnpm's applier patches a file
#     in place, so its write throws EACCES, and pnpm reports it as a bare
#     ERR_PNPM_PATCH_FAILED, with no word on permissions
#   - a delete needs only a writable dir, and a create lays a fresh 0755 file,
#     so a whole-file swap applies where a hunk cannot. it also breaks any
#     hardlink into the pnpm store, so the store's copy stays pristine
#   - `pnpm patch-commit` writes hunks only, and no paved path wrote a swap
#
# usage:
#   rhx pnpm.patch.whole.set --package <name@version> --edit <dir> \
#     --path <file in the package> [--path …] [--mode plan|apply]
#
#   --edit is the dir `pnpm patch` handed out, with the files already edited
#   --path is package-relative, e.g. dist/x/y.sh
#
# guarantee:
#   - reads the pristine file from node_modules/.pnpm/<name@version>_* (never a
#     _patch_hash= dir); refuses if zero or two pristine dirs match
#   - writes patches/<name@version>.patch (a scoped name's `/` reads `__`), upserted whole; plan by default
#   - reads whether pnpm.patchedDependencies names the package, and says so loud when it does not:
#     pnpm applies a registered patch only, so an unregistered file written applies naught
#   - refuses a --path that is absent from either side, or identical on both
#   - never runs pnpm; the human's next step is `pnpm install`
######################################################################
set -uo pipefail

if [[ " $* " == *" help "* || " $* " == *" --help "* || " $* " == *" -h "* ]]; then
  echo "pnpm.patch.whole.set — write a pnpm patch that swaps each file whole"
  echo ""
  echo "usage:"
  echo "  rhx pnpm.patch.whole.set --package <name@version> --edit <dir> --path <file> [--path …] [--mode plan|apply]"
  echo ""
  echo "  --package   e.g. rhachet-roles-ehmpathy@1.43.0"
  echo "  --edit      the dir \`pnpm patch\` handed out, already edited"
  echo "  --path      a package-relative file to swap; repeat per file"
  echo "  --mode      plan (default) shows the sections; apply writes the patch"
  exit 0
fi

fail() {
  echo "✋ ConstraintError: $1" >&2
  echo "   └─ $2" >&2
  exit 2
}

ROOT="$(git rev-parse --show-toplevel 2>/dev/null)" || fail "no git repo here" "run it from the repo whose package.json pins the package"

PKG="" EDIT="" MODE="plan"
PATHS=()
while [[ $# -gt 0 ]]; do
  [[ "$1" =~ ^--(package|edit|path|mode|skill|repo|role)$ && $# -lt 2 ]] && fail "$1 needs a value" "see: rhx pnpm.patch.whole.set --help"
  case "$1" in
    --package) PKG="$2"; shift 2 ;;
    --edit) EDIT="$2"; shift 2 ;;
    --path) PATHS+=("$2"); shift 2 ;;
    --mode) MODE="$2"; shift 2 ;;
    --skill|--repo|--role) shift 2 ;;
    --) shift ;;
    *) fail "unknown argument '$1'" "see: rhx pnpm.patch.whole.set --help" ;;
  esac
done

[[ "$PKG" == ?*@?* ]] || fail "--package must read <name@version>, got '$PKG'" "e.g. --package rhachet-roles-ehmpathy@1.43.0"
[[ -d "$EDIT" ]] || fail "--edit '$EDIT' is not a dir" "run \`pnpm patch $PKG --edit-dir <dir>\` first"
[[ "${#PATHS[@]}" -gt 0 ]] || fail "name at least one --path" "see: rhx pnpm.patch.whole.set --help"
[[ "$MODE" == "plan" || "$MODE" == "apply" ]] || fail "--mode must be plan or apply, got '$MODE'" "drop --mode for a plan"

# find the one pristine dir; a _patch_hash= dir carries a prior patch, never the source
# pnpm spells a scoped name `@scope+name@version` in node_modules/.pnpm, so its dir key swaps `/` for `+`;
# its patch file swaps `/` for `__` (what `pnpm patch-commit` writes)
NAME="${PKG%@*}"
DIR_KEY="${PKG//\//+}"
PATCH_REL="patches/${PKG//\//__}.patch"
PRISTINE=()
for d in "$ROOT"/node_modules/.pnpm/"$DIR_KEY"_* "$ROOT"/node_modules/.pnpm/"$DIR_KEY"; do
  [[ -d "$d/node_modules/$NAME" && "$d" != *_patch_hash=* ]] && PRISTINE+=("$d/node_modules/$NAME")
done
[[ "${#PRISTINE[@]}" -eq 1 ]] || fail "found ${#PRISTINE[@]} pristine dirs for $PKG under node_modules/.pnpm" "run \`pnpm install\` so exactly one unpatched copy sits there"
SRC="${PRISTINE[0]}"

WORK="$(mktemp -d)"
trap 'rm -rf "$WORK"' EXIT

# .what = one git diff section, with its paths cut to a/<rel> and b/<rel> and no index line
# .why  = pnpm reads a package-relative path; the index hashes name a repo it never sees
diff_section() {
  local from="$1" to="$2" rel="$3" out="$4" line drc=0
  # git diff --no-index answers 0 (same) or 1 (differs); any other answer is a fault, never an empty patch
  git diff --no-index --output="$out.raw" -- "$from" "$to" || drc=$?
  (( drc <= 1 )) || { echo "💥 MalfunctionError: git diff failed (rc $drc) for '$rel', so no patch section was cut" >&2; echo "   └─ check that $WORK is writable and has room, then rerun" >&2; exit 1; }
  # only the lines before a file's first `@@` are header lines; a body line that reads `--- a/…` or `+++ b/…`
  #   is content, and copies through as it stands. a new file section (`diff --git`) opens its header again
  local in_header=1
  while IFS= read -r line || [[ -n "$line" ]]; do
    if [[ "$in_header" -eq 0 ]]; then printf '%s\n' "$line"; continue; fi
    case "$line" in
      "diff --git "*) printf 'diff --git a/%s b/%s\n' "$rel" "$rel" ;;
      "index "*) ;;
      "--- a/"*) printf -- '--- a/%s\n' "$rel" ;;
      "+++ b/"*) printf '+++ b/%s\n' "$rel" ;;
      "@@ "*) in_header=0; printf '%s\n' "$line" ;;
      *) printf '%s\n' "$line" ;;
    esac
  done <"$out.raw" >"$out"
}

i=0
for rel in "${PATHS[@]}"; do
  [[ -f "$SRC/$rel" ]] || fail "'$rel' is absent from the pristine package" "name a path relative to $SRC"
  [[ -f "$EDIT/$rel" ]] || fail "'$rel' is absent from the edit dir" "name a path relative to $EDIT"
  cmp -s "$SRC/$rel" "$EDIT/$rel" && fail "'$rel' is unchanged in the edit dir" "edit it, or drop its --path"
  diff_section "$SRC/$rel" /dev/null "$rel" "$WORK/$i.del"
  diff_section /dev/null "$EDIT/$rel" "$rel" "$WORK/$i.new"
  i=$((i + 1))
done

OUT="$ROOT/$PATCH_REL"
for ((j = 0; j < i; j++)); do cat "$WORK/$j.del" "$WORK/$j.new"; done >"$WORK/patch"

# pnpm applies a patch only when the package is REGISTERED: `pnpm.patchedDependencies` in package.json
#   (or `patchedDependencies` in pnpm-workspace.yaml) names it. a written file alone applies naught
registered=0
if [[ -f "$ROOT/package.json" ]] && jq -e --arg k "$PKG" --arg v "$PATCH_REL" '.pnpm.patchedDependencies[$k] == $v' "$ROOT/package.json" >/dev/null 2>&1; then
  registered=1
elif [[ -f "$ROOT/pnpm-workspace.yaml" ]] && awk -v k="$PKG" -v v="$PATCH_REL" '
    # the entry `<pkg>: <patch>` (either side may be quoted) under the top-level `patchedDependencies:` key alone
    function unq(s) { gsub(/^[ \t]+|[ \t]+$/, "", s); gsub(/^["\047]|["\047]$/, "", s); return s }
    /^patchedDependencies:[ \t]*$/ { inblock = 1; next }
    /^[^ \t#]/ { inblock = 0 }
    inblock && /^[ \t]+[^ \t#]/ {
      line = $0; sub(/^[ \t]+/, "", line)
      # the key ends at the last colon followed by a space: a quoted key carries no such colon
      pos = match(line, /:[ \t]+[^ \t]/)
      if (pos > 0 && unq(substr(line, 1, pos - 1)) == k && unq(substr(line, pos + 1)) == v) found = 1
    }
    END { exit !found }' "$ROOT/pnpm-workspace.yaml"; then
  registered=1
fi

echo "🐢 righteous"
echo ""
echo "🐚 pnpm.patch.whole.set --package $PKG --mode $MODE"
echo "   ├─ pristine: ${SRC#"$ROOT"/}"
echo "   ├─ patch: $PATCH_REL ($(wc -l <"$WORK/patch") lines)"
if [[ "$registered" -eq 1 ]]; then
  echo "   ├─ registered: yes, pnpm applies it on install"
else
  echo "   ├─ registered: NO — pnpm applies a patch only when package.json names it"
  echo "   │  └─ add \"$PKG\": \"$PATCH_REL\" under pnpm.patchedDependencies in package.json"
fi
echo "   ├─ swaps"
for ((j = 0; j < i; j++)); do
  glyph='├─'; [[ $j -eq $((i - 1)) ]] && glyph='└─'
  echo "   │  $glyph ${PATHS[$j]}"
done
if [[ "$MODE" == "plan" ]]; then
  echo "   └─ plan only; rerun with --mode apply to write it"
  exit 0
fi
mkdir -p "$ROOT/patches" || { echo "💥 MalfunctionError: could not make $ROOT/patches" >&2; exit 1; }
cp "$WORK/patch" "$OUT" || { echo "💥 MalfunctionError: could not write ${OUT#"$ROOT"/}" >&2; exit 1; }
if [[ "$registered" -eq 1 ]]; then
  echo "   └─ written; next: pnpm install"
else
  echo "   └─ written, and NOT applied until it is registered; next: register it as above, then pnpm install"
fi
