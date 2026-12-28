#!/usr/bin/env bash
######################################################################
# .what = the shared half of the `grove.prefs` family — it sources the
#         catalog and reader from `src/grove.prefs.sh`
#
# 🛑 .why it SOURCES the runtime rather than restate the catalog
#   - the bundles read every preference through `src/grove.prefs.sh`
#   - a second copy of the catalog or the marker path here could drift, and
#     this family would then place a marker the bundles never read — the next
#     apply would converge to the default and undo the human's choice
#
# 🛑 .it never drives `grove.provision`
#   - this family sets the CHOICE; the owner bundle converges the box to it
#   - every write verb names the one command that converges
######################################################################

_grove_prefs_runtime() {
  local root
  root="$(cd -- "$(dirname "${BASH_SOURCE[0]}")/../../../.." && pwd)" || return 1
  printf '%s\n' "$root/src/grove.prefs.sh"
}

_GROVE_PREFS_RUNTIME="$(_grove_prefs_runtime)"

if [[ ! -r "$_GROVE_PREFS_RUNTIME" ]]; then
  echo "💥 MalfunctionError: the preference catalog is unreadable" >&2
  echo "   looked for: $_GROVE_PREFS_RUNTIME" >&2
  echo "   fix: run this from a complete checkout of dev-env-setup" >&2
  exit 1
fi

# shellcheck source=/dev/null
source "$_GROVE_PREFS_RUNTIME" || {
  echo "💥 MalfunctionError: could not read $_GROVE_PREFS_RUNTIME" >&2
  exit 1
}

# .what = every preference name, in catalog order
grove_prefs_names() {
  local entry
  for entry in "${GROVE_PREFS[@]}"; do printf '%s\n' "${entry%%|*}"; done
}

# .what = refuse a name the catalog lacks, and list the ones it has
grove_prefs_assert_name() {
  local name="$1"
  [[ -n "$name" ]] && grove_pref_entry "$name" >/dev/null && return 0
  echo "✋ ConstraintError: no preference named '${name:-<none>}'" >&2
  echo "   known:" >&2
  grove_prefs_names | sed 's/^/     - /' >&2
  echo "   see them all: rhx grove.prefs.get" >&2
  exit 2
}

####################################################################
# .what = link this box's handoff note into THIS checkout's briefs, so a robot
#         that boots here finds it among the briefs
#
# .why a link, and why it is never committed
#   - the note lives at `$GROVE_PREFS_DIR/handoff.md`, outside every checkout
#   - the link lives at `GROVE_PREFS_HANDOFF_LINK`, which `.gitignore` lists:
#     its target is an absolute path under one human's home, so a committed
#     link would name that home in a public repo and dangle on every other box
#   - only the note is linked, never the dir, so no marker reads as a brief
#
# guarantee:
#   - idempotent: a link already aimed at the note is left as found
#   - no note → no link; a stale link (note since removed) is removed
#   - a regular file at the link path is never touched; it is reported
####################################################################
GROVE_PREFS_HANDOFF_LINK_REL=".agent/repo=.this/role=any/briefs/grove/prefs.this-box.md"

grove_prefs_handoff_link_upsert() {
  local root link note
  root="$(cd -- "$(dirname "${BASH_SOURCE[0]}")/../../../.." && pwd)" || return 1
  link="$root/$GROVE_PREFS_HANDOFF_LINK_REL"
  note="$GROVE_PREFS_DIR/handoff.md"

  if [[ -e "$link" && ! -L "$link" ]]; then
    echo "   ├─ 🌙 $GROVE_PREFS_HANDOFF_LINK_REL is a regular file, not this skill's link; left as found"
    return 0
  fi

  if [[ ! -f "$note" ]]; then
    [[ -L "$link" ]] && rm -f "$link" && echo "   ├─ handoff link removed — no $note on this box"
    return 0
  fi

  if [[ -L "$link" && "$(readlink "$link")" == "$note" ]]; then
    echo "   ├─ handoff link ✔ → $GROVE_PREFS_HANDOFF_LINK_REL"
    return 0
  fi

  mkdir -p "$(dirname "$link")" && ln -sfn "$note" "$link" || {
    echo "   ├─ 💥 could not link $note into $GROVE_PREFS_HANDOFF_LINK_REL" >&2
    return 1
  }
  echo "   ├─ handoff linked → $GROVE_PREFS_HANDOFF_LINK_REL (this box only; gitignored)"
}

# .what = the converge line every write verb prints
grove_prefs_converge_hint() {
  local name="$1"
  echo "   ⇒ the marker changed; the box is not converged yet"
  echo "     converge it by the one command:"
  echo "       rhx grove.provision --what $(grove_pref_field "$name" bundle) --mode apply"
}
