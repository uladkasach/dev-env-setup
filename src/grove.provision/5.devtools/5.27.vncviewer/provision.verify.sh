#!/usr/bin/env bash
######################################################################
# .what = prove tigervnc-viewer is installed and its binary is on PATH
#
# .why the package AND the binary — dpkg can hold the package while PATH
#   misses `xtigervncviewer`, and a human reaches for the binary
#
# guarantee:
#   - READ-ONLY. it observes; it mutates no state
######################################################################

grove_provision_5_27_vncviewer_provision_verify() {
  # a viewer needs a monitor; only `local@unix` has one (see `_.sh`)
  if [[ "$GROVE_ENV_SERVER" != "local@unix" ]]; then
    echo "   🌙 no vnc viewer owed on $GROVE_ENV_SERVER — no monitor to draw on"
    return 0
  fi

  local version
  if ! version="$(dpkg-query -W -f='${Version}' tigervnc-viewer 2>/dev/null)" || [[ -z "$version" ]]; then
    echo "   ✋ tigervnc-viewer is not installed" >&2
    echo "      fix: sudo -v && rhx grove.provision --what 5.27.vncviewer --mode apply" >&2
    return 1
  fi

  if ! command -v xtigervncviewer >/dev/null 2>&1; then
    echo "   ✋ tigervnc-viewer $version is installed, but xtigervncviewer is absent from PATH" >&2
    echo "      read why: dpkg -L tigervnc-viewer | grep bin/" >&2
    return 1
  fi

  echo "   • tigervnc-viewer is present ($version) ✔"
  echo "   🌅 deprecated: 5.28.xpra replaces it once browser.share is off x11vnc (gate in 5.27.vncviewer/_.sh)"
}
