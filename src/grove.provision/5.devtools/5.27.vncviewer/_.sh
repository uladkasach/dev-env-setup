#!/usr/bin/env bash
######################################################################
# .what = tigervnc-viewer — a vnc client, to see a far box's screen on this one
#
# .why  = `5.20.xvfb` runs x11vnc on a box, so a virtual display there can be
#   watched; the viewer is the other end, where a human looks
#
# .why `local@unix` alone — a viewer needs a MONITOR to draw on
#   - cloud and house groves have none, so a viewer there draws on naught
#   - `local@cicd` is a local tier with no screen and no human, so it declines too
#   - ⇒ the tier with a human at a screen is `local@unix`; every other box declines
#
# .why the install opens NO port
#   - a viewer only dials out; it ships no unit and no listener
#
# 🌅 .deprecated — replaced by `5.28.xpra`'s client role
#   - the gate: bhrowser's browser.share no longer calls x11vnc. until then this
#     bundle stays, since browser.share still opens a vnc viewer
#   - check the gate (0 matches on main = off):
#       rhx git.repo.get lines --in ehmpathy/rhachet-roles-bhrowser --words 'x11vnc'
#     📜 2026-12-09: 119 matches — still on vnc
#   - removal is more than a delete: a deleted bundle leaves tigervnc-viewer on
#     every box that has it, so the removal change owes a step that uninstalls it
#     (and the same for x11vnc + socat in `5.20.xvfb`)
#
# usage:
#   rhx grove.provision --what 5.27.vncviewer --mode apply
######################################################################

grove_provision_5_27_vncviewer() {
  bundle.upgrade 5.27.vncviewer.provision.upsert
  bundle.upgrade 5.27.vncviewer.provision.verify
}
