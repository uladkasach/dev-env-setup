#!/usr/bin/env bash
######################################################################
# .what = the browser concern — firefox on every box, and chrome on a cloud grove
#
# .why the CONCERN and the BROWSER are separate nodes
#   - a dir named for the concern must not contain files that install one implementation
#   - a second browser has a home beside the first, never inside its files
#   - the name says what it has at each level (rule.require.bundle-names-name-their-subject):
#
#     1.3.browser     the concern — which browsers, and how the box reaches them
#     1.3.1.firefox   the human's browser — its build, its profile, its extensions
#     1.3.2.chrome    the walled sessions' browser on a cloud grove — google's build
#
# .why firefox first
#   - it registers itself as the desktop default; chrome's install adds the debian
#     `x-www-browser` alternative and leaves that default as it was
#   📜 2026-12-17 on the hetzner grove, an hour after chrome's install: the 1.3.1
#   verify read "default browser is the flatpak firefox ✔"
#
# usage:
#   rhx grove.provision --what 1.3.browser --mode apply
######################################################################

grove_provision_1_3_browser() {
  bundle.upgrade 1.3.1.firefox
  bundle.upgrade 1.3.2.chrome
}
