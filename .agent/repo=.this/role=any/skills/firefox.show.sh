#!/usr/bin/env bash
######################################################################
# .what = run the `firefox.show` shell command from rhx
#
# .why  = a clone has no interactive shell to call the alias in; this
#         sources the ONE implementation the 1.3.1.firefox bundle installs
#         (~/.bash_aliases.firefox.sh) and calls it, so no twin exists
#
# usage:
#   rhx firefox.show ./path/to/view.html
#   rhx firefox.show --path /abs/path/to/view.html
#
# guarantee:
#   - all behavior is the alias's own: copy to ~/.rhachet/visuals, open
#   - absent on any box but local@unix, since the bundle installs it there only
#   - exit 0 = shown, 1 = malfunction, 2 = bad input / not installed
######################################################################

set -uo pipefail

# parse the path: --path <p>, or a bare arg that names a visual file
#   rhx injects its own flags, so scan every arg
src=""
while [[ $# -gt 0 ]]; do
  case "$1" in
    --path) src="${2:-}"; shift 2 ;;
    --*) shift ;;
    *.html|*.htm|*.svg) src="$1"; shift ;;
    *) shift ;;
  esac
done

# the alias must be installed; it is, on the laptop only
alias_file="$HOME/.bash_aliases.firefox.sh"
if [[ ! -f "$alias_file" ]]; then
  echo "✋ ConstraintError: firefox.show is not installed ($alias_file absent)" >&2
  echo "   ⇒ the 1.3.1.firefox bundle installs it on local@unix only" >&2
  echo "   fix: rhx grove.provision --what 1.3.1.firefox --mode apply" >&2
  exit 2
fi

# shellcheck source=/dev/null
source "$alias_file"
firefox.show "$src"
