#!/usr/bin/env bash
######################################################################
# .what = a virtual X display (xvfb), a vnc bridge to it (x11vnc), and the
#         socketpair that bridge needs over an ssh session (socat)
#
# .why  = some work needs an X display that no human watches: a headed
#   browser test, a gui tool driven by a command. xvfb gives the box an X
#   display in memory; x11vnc lets a human look at that display over the duct;
#   xdotool presses real keys into it (`rhx kitty.sandbox press`)
#
# .why keys go into a virtual display, never the human's session
#   - a key a terminal maps (kitty.conf `map …`) is only matched on a real
#     key event, so a test of the map must press one
#   - a press into the human's session (keyd's virtual keyboard, ydotool)
#     lets any process as this user type into the focused window — a cached
#     sudo prompt included. that is a privilege no test needs
#   - XTEST into a private Xvfb reaches only that display; any process as
#     this user could already start one, so the press grants naught new
#
# .why every box, the laptop included
#   - a cloud grove has no screen at all
#   - a laptop has one, but a headless run there must not paint over the
#     human's own screen, so it wants a separate, virtual display too
#
# .why the install opens NO port
#   - x11vnc serves a screen over the network, so a listener is the hazard
#     (the `2.3.ssh` precedent: a package that listens at install time)
#   - debian's x11vnc ships no enabled unit; the verify PROVES no x11vnc
#     process or unit runs, so a future package change that adds one reddens
#   - `rhx browser.share` reaches it with no listener at all: each viewer is
#     one ssh session, whose launcher runs `socat STDIO EXEC:"x11vnc -inetd …"`
#
# .why socat
#   - `x11vnc -inetd` needs a SOCKET on stdin and stdout. an ssh session's are
#     pipes, and ubuntu's x11vnc drops the client on a pipe ('Socket operation
#     on non-socket', then 'Client gone')
#   - socat runs x11vnc over a socketpair and passes bytes to the session's
#     stdio. in that use it listens on naught, and the package ships no unit
#   - the laptop needs it too: there socat listens on an owner-only unix
#     socket, and `5.27.vncviewer`'s tigervnc (1.11+) dials that socket
#   - it grants naught new: nc, python3, and `ssh -L` can already listen here
#
# 🌅 .deprecated — x11vnc and socat alone; xvfb and xdotool stay
#   - replaced by `5.28.xpra`, whose server depends on xvfb itself
#   - the gate: bhrowser's browser.share no longer calls x11vnc. check it
#     (0 matches on main = off):
#       rhx git.repo.get lines --in ehmpathy/rhachet-roles-bhrowser --words 'x11vnc'
#     📜 2026-12-09: 119 matches — still on vnc
#   - removal owes an uninstall step for x11vnc + socat; a line dropped from the
#     upsert leaves both on every box that has them. see `5.27.vncviewer` too
#
# usage:
#   rhx grove.provision --what 5.20.xvfb --mode apply
######################################################################

grove_provision_5_20_xvfb() {
  bundle.upgrade 5.20.xvfb.provision.upsert
  bundle.upgrade 5.20.xvfb.provision.verify
}
