#!/usr/bin/env bash
######################################################################
# .what = the shared half of the `testbound` family — the opt-out marker's path,
#         the election reader, and the converge read, all from the bundle
#
# .why  = three verbs over one file is three chances to name it three ways.
#         the family SOURCES `1.6.8.testbound/_.sh`, which declares the marker
#         and the one reader its upsert and verify both call — so a verb here can
#         never mark a path the bundle never reads
#
# 🛑 .it never drives `grove.provision`
#   this family sets the ELECTION; the bundle converges the box to it. a verb
#   that did both would be a second path to the installed artifacts
#   (`rule.require.grove-provision-as-the-only-entrypoint`). every verb that moves
#   the marker names the one command that converges
######################################################################

# the bundle that owns the declaration, found by this file's own location, so a
# worktree and the main checkout each read their own tree
_testbound_bundle() {
  local root
  root="$(cd -- "$(dirname "${BASH_SOURCE[0]}")/../../../.." && pwd)" || return 1
  printf '%s\n' "$root/src/grove.provision/1.system/1.6.procs/1.6.8.testbound/_.sh"
}

_TESTBOUND_BUNDLE="$(_testbound_bundle)"
if [[ ! -r "$_TESTBOUND_BUNDLE" ]]; then
  echo "💥 MalfunctionError: the testbound bundle is unreadable, so the marker path has no declaration" >&2
  echo "   looked for: $_TESTBOUND_BUNDLE" >&2
  echo "   fix: run this from a complete checkout of dev-env-setup" >&2
  exit 1
fi

# .what = the checkout's `src` dir, the parent of the bundle tree: `<checkout>/src`
_testbound_src_root() { printf '%s\n' "${_TESTBOUND_BUNDLE%/grove.provision/*}"; }

# `_.sh` only assigns and defines; it drives no phase, so a source is inert
# GROVE_SRC lets its bundle_dir reader name the checkout's preload
GROVE_SRC="$(_testbound_src_root)"
# shellcheck source=/dev/null
source "$_TESTBOUND_BUNDLE" || {
  echo "💥 MalfunctionError: could not read the testbound declaration at $_TESTBOUND_BUNDLE" >&2
  exit 1
}
[[ -n "${GROVE_TESTBOUND_OPTOUT:-}" ]] || {
  echo "💥 MalfunctionError: the bundle declares no GROVE_TESTBOUND_OPTOUT" >&2
  echo "   fix: read $_TESTBOUND_BUNDLE and realign this family to it" >&2
  exit 1
}

# .what = this seat's election: `in` (bound) | `out` (opted out)
testbound_election() { grove_provision_1_6_8_testbound_optout_state; }

# .what = does the installed preload match this seat's election?
#         `converged` | `drift` | `absent` | `unread` (a file there that cmp cannot read)
# .why  = cmp exits 1 on a difference and 2 on a read fault; a fault called drift
#   would send a human to an apply that meets the same unreadable file
testbound_converge() {
  local preload rc
  preload="$(grove_provision_1_6_8_testbound_share_dir)/testbound.preload.cjs"
  [[ -e "$preload" ]] || { echo absent; return 0; }
  grove_provision_1_6_8_testbound_preload_text | cmp -s - "$preload"
  rc=$?
  case "$rc" in
    0) echo converged ;;
    1) echo drift ;;
    *) echo unread ;;
  esac
}

# .what = the opt-out note's first line, or naught where the marker carries none
# .why  = the marker is a human's file; its first 2000 bytes bound the read
testbound_optout_note() {
  local note
  note="$(head -c 2000 "$GROVE_TESTBOUND_OPTOUT" 2>/dev/null)"
  [[ -n "${note//[[:space:]]/}" ]] || return 0
  printf '%s\n' "${note%%$'\n'*}"
}

# .what = the line every write verb prints — the converge this family declines to run
testbound_converge_hint() {
  echo "   ⇒ the election is set; the BOX is not converged yet"
  echo "     converge it by the one command:"
  echo "       rhx grove.provision --what 1.6.8.testbound --mode apply"
}

# .what = may this caller write the marker? a tty, or a caller that says it is human
# .why  = the bound fences the crews, so `del --mode apply` is no step a crew takes
#   by habit or by a copied fix-text (`rule.require.optin-bundles-converge-to-their-flag`,
#   step 2b). it is the guard every rhachet meter uses: a tty, or
#   `__I_AM_HUMAN=true`, the declared seam its tests drive the apply through
# ⚠️ it stops an unasked apply, never a deliberate one: the marker is a plain file
#   under this seat's own `~/.config`, which any process of the seat can write. a
#   fence a crew cannot cross at all would need the marker outside its reach — a
#   root-owned path, which this seat-scoped bundle does not own (fulcrum F18)
testbound_is_human() { [[ -t 0 || "${__I_AM_HUMAN:-}" == "true" ]]; }
