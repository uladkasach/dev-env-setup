#!/usr/bin/env bash
######################################################################
# .what = prove Xvfb, x11vnc, xdotool, and socat are on PATH, and that
#         neither x11vnc nor socat listens by the install's hand
#
# .why the second claim — x11vnc serves a screen over the network; the
#   install must leave no listener, so a human starts one per need
#
# ⚠️ .why a live x11vnc alone is NOT the defect
#   `browser.share` runs `x11vnc -inetd` per viewer, inside an ssh session,
#   over socat's socketpair. an -inetd x11vnc serves its stdio and opens no
#   port. so the check reds only on an x11vnc started WITHOUT -inetd — a
#   bare `pgrep -x x11vnc` would cry wolf on every active share
#
# guarantee:
#   - READ-ONLY. it observes; it writes naught to the box
#   - needs no root: `pgrep -a` reads every user's argv
######################################################################

grove_provision_5_20_xvfb_provision_verify() {
  local failed=0 bin
  for bin in Xvfb x11vnc xdotool socat; do
    command -v "$bin" >/dev/null 2>&1 && continue
    echo "   ✋ $bin is absent from PATH" >&2
    echo "      fix: sudo -v && rhx grove.provision --what 5.20.xvfb --mode apply" >&2
    echo "           (on a grove: run it on the ground seat, which has sudo)" >&2
    failed=1
  done
  (( failed == 0 )) || return 1

  # x11vnc must not listen: no non-inetd process, and no unit armed at boot
  local listeners
  listeners="$(pgrep -a -x x11vnc 2>/dev/null | grep -v -- '-inetd' || true)"
  if [[ -n "$listeners" ]] || systemctl is-enabled x11vnc.service >/dev/null 2>&1; then
    echo "   ✋ an x11vnc listener is live or enabled — a vnc port this bundle never asked for" >&2
    echo "      ⇒ it serves a screen over the network; share via \`rhx browser.share\`, which listens on no port" >&2
    echo "      read why: pgrep -a x11vnc; systemctl status x11vnc.service" >&2
    return 1
  fi

  # socat ships no unit; one armed at boot would be a listener no one declared
  if systemctl list-unit-files 'socat*' --no-legend 2>/dev/null | grep -q .; then
    echo "   ✋ a socat unit is installed — a listener this bundle never asked for" >&2
    echo "      read why: systemctl list-unit-files 'socat*'" >&2
    return 1
  fi

  echo "   • Xvfb + x11vnc + xdotool + socat are present, and none listens ✔"
  echo "   🌅 deprecated: x11vnc + socat, once browser.share is off x11vnc (gate in 5.20.xvfb/_.sh)"
}
