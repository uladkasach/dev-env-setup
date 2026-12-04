#!/usr/bin/env bash
######################################################################
# .what = drive claude.scroll.patch.mjs over fixture text shaped like
#         claude's embedded js, and read each verdict it returns
#
# .why  = the patch edits a minified binary, and a pin bump renames every
#         minified name. the patch must match the code's SHAPE, so a rename
#         still reads `unpatched` and still patches — and a real change to
#         the logic must read `unknown`, never a silent miss or a wrong edit
#
# .the arms — the last one must go red, or this play is blind (term=bite)
#   2.1.330 text         the real snippet → unpatched; gen → patched, same length
#   renamed names        every minified name moved → unpatched; gen → patched
#   prior patch form     `if(!co)co.repin…` → patched (the first form shipped)
#   patched twice        gen on a patched copy → refused, exit 2
#   logic moved          the repin call reshaped → unknown, exit 2
#   half patched         one edit patched, one not → unknown, exit 2
#   bite                 a literal-name matcher over the renamed text MUST
#                        miss, so the renamed arm proves the shape match
#
# .the fixtures quote claude's own minified names (onUserRowLanded,
#   rowLanded); those are its identifiers, never this repo's words
#
# .it writes a temp dir; a trap removes it
#
# usage:
#   rhx play.run --play prove.claude-scroll-patch-survives-renames
######################################################################
set -uo pipefail

REPO="${GROVE_SRC:-$PWD/src}"
PATCH="$REPO/grove.provision/5.devtools/5.3.brains/claude.scroll.patch.mjs"
TMPD="$(mktemp -d)"
FAILED=0
trap 'rm -rf "$TMPD"' EXIT

# the two call sites, as they read in 2.1.330, inside a little filler
SNIP_330='x;if(!En)co.repin(!1,"onSubmit");y;onUserRowLanded(T){if(T||!this.#c)this.repin(!1,T?"ownSubmitLanded":"rowLanded")}z'
# the same two sites after a pin bump renamed every minified name
SNIP_RENAMED='x;if(!Qz9)$b.repin(!1,"onSubmit");y;onUserRowLanded(kk){if(kk||!this.#r2)this.repin(!1,kk?"ownSubmitLanded":"rowLanded")}z'
# the first patched form this repo shipped, with today's padded second edit
SNIP_PRIOR='x;if(!co)co.repin(!1,"onSubmit");y;onUserRowLanded(T){if(0||!this.#c)this.repin(!1,T?"ownSubmitLanded":"rowLanded")}z'
# the repin call reshaped: a third arg, so the shape no longer fits
SNIP_MOVED='x;if(!En)co.repin(!1,"onSubmit",1);y;onUserRowLanded(T){if(T||!this.#c)this.repin(!1,T?"ownSubmitLanded":"rowLanded",1)}z'
# one edit patched, one not
SNIP_HALF='x;if(!1 )co.repin(!1,"onSubmit");y;onUserRowLanded(T){if(T||!this.#c)this.repin(!1,T?"ownSubmitLanded":"rowLanded")}z'

# one verdict from the patch executable, as "stdout:exitcode"
verdict() {
  local out code
  out="$(node "$PATCH" "$@" 2>/dev/null)"
  code=$?
  printf '%s:%s' "$out" "$code"
}

# one arm: name, want, got
expect() {
  if [[ "$3" == "$2" ]]; then
    echo "   ├─ ✔ $1 → $3"
    return 0
  fi
  echo "   ├─ ✋ $1 → $3 (want $2)"
  FAILED=1
}

echo "🐢 prove.claude-scroll-patch-survives-renames"
echo "   ├─ patch: $PATCH"

# each arm a fresh fixture
for name in 330 renamed prior moved half; do
  var="SNIP_${name^^}"
  printf '%s' "${!var}" > "$TMPD/$name.exe"
done

# 2.1.330: unpatched, then gen → patched at the same length
expect '2.1.330 text reads' 'unpatched:0' "$(verdict get "$TMPD/330.exe")"
expect '2.1.330 gen' 'patched:0' "$(verdict gen "$TMPD/330.exe" "$TMPD/330.out")"
expect '2.1.330 copy length' "$(wc -c < "$TMPD/330.exe")" "$(wc -c < "$TMPD/330.out")"
expect '2.1.330 copy reads' 'patched:0' "$(verdict get "$TMPD/330.out")"

# renamed: the shape still fits
expect 'renamed text reads' 'unpatched:0' "$(verdict get "$TMPD/renamed.exe")"
expect 'renamed gen' 'patched:0' "$(verdict gen "$TMPD/renamed.exe" "$TMPD/renamed.out")"
expect 'renamed copy length' "$(wc -c < "$TMPD/renamed.exe")" "$(wc -c < "$TMPD/renamed.out")"

# prior form, and a second gen
expect 'prior patch form reads' 'patched:0' "$(verdict get "$TMPD/prior.exe")"
expect 'gen on a patched copy' ':2' "$(verdict gen "$TMPD/330.out" "$TMPD/twice.out")"

# moved logic and half patched read unknown
expect 'logic moved reads' 'unknown:2' "$(verdict get "$TMPD/moved.exe")"
expect 'half patched reads' 'unknown:2' "$(verdict get "$TMPD/half.exe")"

# bite: a literal-name matcher, as the first version shipped, misses the renamed text
if [[ "$SNIP_RENAMED" == *'if(!En)co.repin(!1,"onSubmit")'* ]]; then
  echo "   ├─ ✋ bite: the renamed fixture carries the 2.1.330 names, so it proves no shape match"
  FAILED=1
else
  echo "   ├─ ✔ bite: a literal-name matcher misses the renamed text"
fi

if (( FAILED )); then
  echo "   └─ ✋ the scroll patch does not survive a rename"
  exit 2
fi
echo "   └─ ✔ the scroll patch matches by shape and reads unknown when the logic moves"
