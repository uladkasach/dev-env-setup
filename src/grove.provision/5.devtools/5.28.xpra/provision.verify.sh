#!/usr/bin/env bash
######################################################################
# .what = prove this role's xpra is installed from its pinned source, at or above
#         the floor, with every system unit masked, no listener, no member in the
#         xpra group, no forbidden package, and no xpra link or session-file
#         handler on the box
#
# guarantee:
#   - READ-ONLY, and needs no root
#   - names every absent fact at once; a ✋ marks the run failed, never stops it
######################################################################

grove_provision_5_28_xpra_provision_verify() {
  if ! grove_provision_5_28_xpra_applies; then
    echo "   🌙 $(grove_provision_5_28_xpra_decline_reason) — no claim to prove"
    return 0
  fi

  local role fix
  role="$(grove_provision_5_28_xpra_role)"
  fix="fix: sudo -v && rhx grove.provision --what 5.28.xpra --mode apply   # a laptop's terminal"
  [[ "$role" == server ]] && fix="fix: rhx grove.provision --what 5.28.xpra --mode apply   # on the ground seat, which has sudo"
  local failed=0 pkg version floor members listeners present type answer

  # the source
  if grove_provision_5_28_xpra_source_ok; then
    echo "   • apt source declared, signed by the pinned key ✔"
  else
    echo "   ✋ xpra's apt source or key is not as this bundle writes it" >&2
    echo "      want: $(grove_provision_5_28_xpra_srcdst) as rendered in 5.28.xpra/_.sh," >&2
    echo "        and $(grove_provision_5_28_xpra_keydst) with primary $(grove_provision_5_28_xpra_fpr)" >&2
    failed=1
  fi

  # the pin: xpra.org may replace no distro package
  if grove_provision_5_28_xpra_pref_ok; then
    echo "   • $(grove_provision_5_28_xpra_prefdst) confines xpra.org to xpra's own packages ✔"
  else
    echo "   ✋ $(grove_provision_5_28_xpra_prefdst) differs from the declared pin, or is absent" >&2
    echo "      ⇒ xpra.org could replace a distro package of the same name (xserver-xorg-video-dummy), postinst as root" >&2
    failed=1
  fi

  # the packages, and the floor
  while IFS= read -r pkg; do
    pkg_present "$pkg" && continue
    echo "   ✋ $pkg is not installed" >&2
    failed=1
  done < <(grove_provision_5_28_xpra_packages)
  version="$(dpkg-query -W -f='${Version}' xpra-common 2>/dev/null || true)"
  floor="$(grove_provision_5_28_xpra_version_floor)"
  if [[ -n "$version" ]] && dpkg --compare-versions "$version" ge "$floor"; then
    echo "   • xpra $role $version (floor $floor) ✔"
  elif [[ -n "$version" ]]; then
    echo "   ✋ xpra $version is below the floor $floor — it lacks the 7.0 security fixes" >&2
    failed=1
  fi

  # the forbidden packages
  while IFS= read -r pkg; do
    pkg_present "$pkg" || continue
    echo "   ✋ $pkg is installed — the $role role forbids it" >&2
    case "$pkg" in
      xpra-html5) echo "      ⇒ it needs a web listener" >&2 ;;
      xpra-server) echo "      ⇒ a laptop views a display; it serves none" >&2 ;;
      xpra-client-gtk3) echo "      ⇒ a grove views naught; it serves the display" >&2 ;;
    esac
    echo "      fix: sudo apt-get remove $pkg" >&2
    failed=1
  done < <(grove_provision_5_28_xpra_packages_forbidden)

  # the units
  if grove_provision_5_28_xpra_units_masked; then
    echo "   • xpra.socket, xpra.service, and both encoder units are masked ✔"
  else
    echo "   ✋ an xpra system unit is not masked — xpra.socket listens on TCP 14500 as root" >&2
    echo "      read why: systemctl is-enabled $(grove_provision_5_28_xpra_units | paste -sd' ')" >&2
    failed=1
  fi

  # the handlers: the exclude declared, no file on disk, no type answered
  if grove_provision_5_28_xpra_exclude_ok; then
    echo "   • $(grove_provision_5_28_xpra_excludedst) excludes every xpra handler file ✔"
  else
    echo "   ✋ $(grove_provision_5_28_xpra_excludedst) differs from the declared exclude, or is absent" >&2
    echo "      ⇒ the next xpra upgrade would unpack its xpra:// and *.xpra handlers" >&2
    failed=1
  fi
  present="$(grove_provision_5_28_xpra_handlers_present)"
  if [[ -z "$present" ]]; then
    echo "   • no xpra handler file on disk ✔"
  else
    echo "   ✋ an xpra handler file is on disk — one click on a link or a .xpra file reaches xpra:" >&2
    sed 's/^/      /' <<<"$present" >&2
    failed=1
  fi
  if [[ "$role" == client ]] && command -v xdg-mime >/dev/null 2>&1; then
    local claimed=""
    while IFS= read -r type; do
      answer="$(xdg-mime query default "$type" 2>/dev/null || true)"
      [[ -n "$answer" ]] && claimed+="$type → $answer"$'\n'
    done < <(grove_provision_5_28_xpra_handler_types)
    if [[ -z "$claimed" ]]; then
      echo "   • the desktop names no handler for any of xpra's $(grove_provision_5_28_xpra_handler_types | wc -l) schemes and types ✔"
    else
      echo "   ✋ the desktop still names a handler for an xpra scheme or type:" >&2
      sed '/^$/d; s/^/      /' <<<"$claimed" >&2
      echo "      read why: rhx grepsafe --pattern 'xpra' --path ~/.config/mimeapps.list" >&2
      failed=1
    fi
  fi

  # the listeners
  listeners="$(grove_provision_5_28_xpra_listeners)"
  if [[ -z "$listeners" ]]; then
    echo "   • no xpra listener on any tcp or udp port ✔"
  else
    echo "   ✋ an xpra listener is live:" >&2
    echo "$listeners" | sed 's/^/      /' >&2
    failed=1
  fi

  # the group: it grants the system socket dir /run/xpra; no seat is in it
  members="$(getent group xpra 2>/dev/null | awk -F: '{print $4}')"
  if [[ -z "$members" ]]; then
    echo "   • the xpra group has no members ✔"
  else
    echo "   ✋ the xpra group has members: $members — it grants the system socket dir /run/xpra" >&2
    echo "      fix: sudo gpasswd -d <user> xpra" >&2
    failed=1
  fi

  [[ $failed -eq 0 ]] && return 0
  echo "      $fix" >&2
  return 1
}
