#!/usr/bin/env bash
######################################################################
# .what = prove sway and wayvnc are installed, wayvnc can serve a unix socket,
#         xwayland is absent, and no vnc listener is on any tcp port
#
# guarantee:
#   - READ-ONLY, and needs no root
#   - names every absent fact at once; a ✋ marks the run failed, never stops it
######################################################################

grove_provision_5_29_wayvnc_provision_verify() {
  if ! grove_provision_5_29_wayvnc_applies; then
    echo "   🌙 $(grove_provision_5_29_wayvnc_decline_reason) — no claim to prove"
    return 0
  fi

  local failed=0 pkg listeners
  local fix="fix: rhx grove.provision --what 5.29.wayvnc --mode apply   # on the ground seat, which has sudo"

  # the packages
  while IFS= read -r pkg; do
    pkg_present "$pkg" && continue
    echo "   ✋ $pkg is not installed" >&2
    failed=1
  done < <(grove_provision_5_29_wayvnc_packages)
  if [[ $failed -eq 1 ]]; then
    echo "      $fix" >&2
    return 1
  fi
  echo "   • sway $(dpkg-query -W -f='${Version}' sway) + wayvnc $(dpkg-query -W -f='${Version}' wayvnc) ✔"

  # the unix socket: browser.share serves no tcp port, so wayvnc must offer the flag
  if wayvnc --help 2>&1 | grep -q -- '--unix-socket'; then
    echo "   • wayvnc can serve a unix socket ✔"
  else
    echo "   ✋ this wayvnc offers no --unix-socket — it could share the screen on a tcp port alone" >&2
    failed=1
  fi

  # the forbidden packages
  while IFS= read -r pkg; do
    pkg_present "$pkg" || continue
    echo "   ✋ $pkg is installed — it reaches wlroots' xwayland path (CVE-2026-121604)" >&2
    echo "      fix: sudo apt-get remove $pkg   # or make the choice on purpose, in 5.29.wayvnc/_.sh" >&2
    failed=1
  done < <(grove_provision_5_29_wayvnc_packages_forbidden)
  [[ $failed -eq 0 ]] && echo "   • no xwayland, so wlroots' x11 path is unreachable ✔"

  # the listeners
  listeners="$(grove_provision_5_29_wayvnc_listeners)"
  if [[ -z "$listeners" ]]; then
    echo "   • no vnc listener on any tcp port ✔"
  else
    echo "   ✋ a vnc listener is on a tcp port — neatvnc's auth bypass (CVE-2024-42458) makes it open to any peer that reaches it:" >&2
    sed 's/^/      /' <<<"$listeners" >&2
    echo "      fix: stop it, and start wayvnc with --unix-socket in an owner-only dir" >&2
    failed=1
  fi

  [[ $failed -eq 0 ]] && return 0
  echo "      $fix" >&2
  return 1
}
