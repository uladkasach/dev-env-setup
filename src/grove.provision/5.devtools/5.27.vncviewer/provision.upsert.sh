#!/usr/bin/env bash
# .what = install debian's tigervnc-viewer on a box with a screen, via pkg_install
# .why  = `pkg_install`, never a bare `apt install` — asserts the debian
#   invariant and skips the ask entirely once the package already holds

grove_provision_5_27_vncviewer_provision_upsert() {
  # a viewer needs a monitor; only `local@unix` has one (see `_.sh`)
  if [[ "$GROVE_ENV_SERVER" != "local@unix" ]]; then
    echo "   🌙 no vnc viewer on $GROVE_ENV_SERVER — no monitor to draw on"
    return 0
  fi

  pkg_install tigervnc-viewer || return 1
  echo "   • tigervnc-viewer ✔"
}
