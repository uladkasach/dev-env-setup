# shellcheck shell=bash
######################################################################
# .what = firefox.show — copy one local html into ~/.rhachet/visuals/,
#         then open that copy in firefox
#
# .why  = the firefox flatpak sees none of $HOME; the 1.3.1.firefox bundle
#         grants it ONE read-only dir, ~/.rhachet/visuals. a copy there is
#         how any local html reaches the browser, with no wider grant
#
# usage:
#   firefox.show ./appendix/view.tasktree.v1.html     # relative to $PWD
#   firefox.show /abs/path/to/view.html
#
# guarantee:
#   - installed on local@unix only, by the 1.3.1.firefox bundle
#   - accepts one .html / .htm / .svg file; refuses all else
#   - reads as this user only; a file it cannot read fails, never escalates
#   - the copy is named <stem>.<hash8 of source path>.<ext>, so two routes'
#     view.tasktree.v1.html never collide, and a re-run overwrites its own
#   - copies the one file only: assets it links by relative path do not ride
######################################################################

firefox.show() {
  local src="${1:-}"

  # reject absent, wrong-kind, or unreadable input
  if [[ -z "$src" ]]; then
    echo "✋ ConstraintError: no file named" >&2
    echo "   usage: firefox.show ./path/to/view.html" >&2
    return 2
  fi
  if [[ ! "$src" =~ \.(html|htm|svg)$ ]]; then
    echo "✋ ConstraintError: only .html, .htm, or .svg may be shown (got: $src)" >&2
    return 2
  fi
  local src_abs
  src_abs="$(realpath -m -- "$src")"
  if [[ ! -f "$src_abs" || ! -r "$src_abs" ]]; then
    echo "✋ ConstraintError: no readable file at $src_abs" >&2
    echo "   fix: name a file this user can read" >&2
    return 2
  fi

  # derive the destination: a stable name per source path
  local visuals_dir="$HOME/.rhachet/visuals"
  local base stem ext hash8
  base="$(basename -- "$src_abs")"
  stem="${base%.*}"
  ext="${base##*.}"
  hash8="$(printf '%s' "$src_abs" | sha256sum | cut -c1-8)"
  local dst="$visuals_dir/$stem.$hash8.$ext"

  # copy, as this user
  mkdir -p "$visuals_dir" && cp -- "$src_abs" "$dst" && chmod 0644 "$dst" || {
    echo "💥 MalfunctionError: copy failed: $src_abs → $dst" >&2
    return 1
  }

  # open, via the launcher the firefox bundle declares
  local launcher="$HOME/.local/bin/browser"
  if [[ ! -x "$launcher" ]]; then
    echo "✋ ConstraintError: no browser launcher at $launcher" >&2
    echo "   fix: rhx grove.provision --what 1.3.1.firefox --mode apply" >&2
    return 2
  fi
  local url="file://$dst"
  setsid "$launcher" "$url" >/dev/null 2>&1 </dev/null || {
    echo "💥 MalfunctionError: the launcher failed to open $url" >&2
    return 1
  }

  echo "🦊 firefox.show"
  echo "   ├─ from: $src_abs"
  echo "   └─ open: $url"
}
