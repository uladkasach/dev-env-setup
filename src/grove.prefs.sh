#!/usr/bin/env bash
######################################################################
# .what = per-box preferences — the catalog of what a human may choose, and the
#         ONE reader every bundle and the `grove.prefs.*` skills go through
#
# .why
#   - the tree declares the CHOICES and a DEFAULT for each preference
#   - the box keeps the human's SELECTION, as a marker the tree never writes
#   - so an update to the repo may move a default, and a human who chose a
#     value keeps it; the next apply converges to their marker, not the default
#   - every box still runs every bundle; only the converged VALUE differs
#     (`rule.require.optin-bundles-converge-to-their-flag`, the same shape)
#
# .the marker
#   - `${XDG_CONFIG_HOME:-$HOME/.config}/grove/prefs/<name>=<value>`
#   - PRESENCE of the path is the contract; the body is a free note, never parsed
#   - one marker per name; two is a ✋, never a guess
#
# .to add a preference
#   - one entry in `GROVE_PREFS` below
#   - the bundle that owns it calls `grove_pref_get <name>` in its upsert AND
#     its verify, so the two cannot read the choice two ways
######################################################################

GROVE_PREFS_DIR="${XDG_CONFIG_HOME:-$HOME/.config}/grove/prefs"

####################################################################
# the catalog — ONE declaration
#   name | default | allowed values (space separated) | owner bundle | what it governs
####################################################################
GROVE_PREFS=(
  "desktop.super-tap|disable|disable workspace-overview launcher|3.3.desktop|what a bare super press opens"
  "touchpad.scroll|natural|natural traditional|3.3.desktop|touchpad scroll direction; natural = content follows the fingers"
  "firefox.close-tab|ctrl-q-only|ctrl-q-only ctrl-w-and-ctrl-q|1.3.1.firefox|which keys close a firefox tab; ctrl-q-only frees ctrl+w to delete a word"
)

# .what = the catalog entry for one name, or naught
grove_pref_entry() {
  local name="$1" entry
  for entry in "${GROVE_PREFS[@]}"; do
    [[ "${entry%%|*}" == "$name" ]] && { printf '%s\n' "$entry"; return 0; }
  done
  return 1
}

# .what = one field of a catalog entry: default | values | bundle | what
grove_pref_field() {
  local name="$1" field="$2" entry _n _default _values _bundle _what
  entry="$(grove_pref_entry "$name")" || return 1
  IFS='|' read -r _n _default _values _bundle _what <<<"$entry"
  case "$field" in
    default) printf '%s\n' "$_default" ;;
    values)  printf '%s\n' "$_values" ;;
    bundle)  printf '%s\n' "$_bundle" ;;
    what)    printf '%s\n' "$_what" ;;
    *) return 1 ;;
  esac
}

# .what = is <value> one of <name>'s allowed values?
grove_pref_allows() {
  local name="$1" value="$2" v
  for v in $(grove_pref_field "$name" values); do
    [[ "$v" == "$value" ]] && return 0
  done
  return 1
}

# .what = the marker paths placed for one name, one per line
grove_pref_markers() {
  local name="$1" f
  for f in "$GROVE_PREFS_DIR/$name="*; do
    [[ -e "$f" ]] && printf '%s\n' "$f"
  done
  return 0
}

####################################################################
# .what = the value this box converges to for <name>
# .exit = 0 printed · 1 the name has no catalog entry (a repo defect) ·
#         2 the box's marker is unusable (two markers, or a value no longer allowed)
#
# 🛑 an unusable marker is a ✋, never a fall back to the default
#   - a fall back would silently undo the human's choice, which is the exact
#     harm this file exists to prevent
####################################################################
grove_pref_get() {
  local name="$1" markers count value
  grove_pref_entry "$name" >/dev/null || {
    echo "   💥 MalfunctionError: no preference named '$name' in GROVE_PREFS (src/grove.prefs.sh)" >&2
    return 1
  }

  markers="$(grove_pref_markers "$name")"
  count=0
  [[ -n "$markers" ]] && count="$(wc -l <<<"$markers")"

  if [[ "$count" -eq 0 ]]; then
    grove_pref_field "$name" default
    return 0
  fi

  if [[ "$count" -gt 1 ]]; then
    echo "   ✋ ConstraintError: two markers for preference '$name'" >&2
    sed 's/^/      /' <<<"$markers" >&2
    echo "      fix: rhx grove.prefs.set --pref $name --to <value> --mode apply" >&2
    return 2
  fi

  value="${markers##*/"$name"=}"
  if ! grove_pref_allows "$name" "$value"; then
    echo "   ✋ ConstraintError: preference '$name' is set to '$value', which this repo no longer offers" >&2
    echo "      allowed: $(grove_pref_field "$name" values)" >&2
    echo "      fix: rhx grove.prefs.set --pref $name --to <allowed value> --mode apply" >&2
    return 2
  fi

  printf '%s\n' "$value"
}

# .what = where <name>'s value comes from: `marker` or `default`
grove_pref_source() {
  [[ -n "$(grove_pref_markers "$1")" ]] && { echo marker; return 0; }
  echo default
}
