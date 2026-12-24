#!/usr/bin/env bash
######################################################################
# .what = tigervnc-viewer — a vnc client, to see a far box's screen on this one
#
# .why  = a grove serves a screen over vnc — x11vnc on xvfb (`5.20.xvfb`), or
#   wayvnc on a headless sway (`5.29.wayvnc`); the viewer is the other end, where
#   a human looks. tigervnc (1.11+) dials a forwarded unix socket, so no port opens
#
# .why `local@unix` alone — a viewer needs a MONITOR to draw on
#   - cloud and house groves have none, so a viewer there draws on naught
#   - `local@cicd` is a local tier with no screen and no human, so it declines too
#   - ⇒ the tier with a human at a screen is `local@unix`; every other box declines
#
# .why the install opens NO port
#   - a viewer only dials out; it ships no unit and no listener
#
# .not deprecated — the wayvnc share (`5.29.wayvnc`) is viewed with this client,
#   beside xpra's (`5.28.xpra`). x11vnc + socat in `5.20.xvfb` stay deprecated
#
# usage:
#   rhx grove.provision --what 5.27.vncviewer --mode apply
######################################################################

grove_provision_5_27_vncviewer() {
  bundle.upgrade 5.27.vncviewer.provision.upsert
  bundle.upgrade 5.27.vncviewer.provision.verify
}
