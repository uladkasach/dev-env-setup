#!/usr/bin/env bash
######################################################################
# .what = sway (a wayland compositor, run headless) and wayvnc (a vnc server that
#         reads sway's screen) on a cloud grove, from ubuntu's archive, with no
#         recommends, no xwayland, and no vnc listener on any tcp port
#
# .why  = `rhx browser.share` can show a grove's browser through a wayland display:
#   sway draws chrome's windows in memory, wayvnc streams that screen, and a laptop's
#   tigervnc (`5.27.vncviewer`) views it. it is the wayland peer of `5.28.xpra`
#   - wayvnc only reads a screen; it needs a compositor to read from, and it speaks
#     to wlroots compositors alone. sway is the wlroots compositor ubuntu packages
#
# .the tier
#   - `cloud@*` alone: the grove serves the display; a laptop views it with tigervnc
#
# 🛑 .why wayvnc must serve an owner-only unix socket, never a tcp port
#   - noble's neatvnc (wayvnc's vnc library, 0.7.1+dfsg-2build3, universe) carries
#     CVE-2024-42458: a client may pick a security type the server never offered,
#     so a vnc password does not bind. ubuntu ships the fix through ESM apps alone
#     (0.7.1+dfsg-2ubuntu0.1~esm1), which this box does not have
#   - on a unix socket in camper's own 0700 runtime dir, only camper reaches it, and
#     camper already owns the session; the bypass grants naught. on a tcp port, any
#     local user or forwarded peer would get the browser's keys and screen
#   - wayvnc with no address binds 127.0.0.1:5900, so the verify reds on any wayvnc
#     tcp listener and on port 5900 by number
#   📜 2026-12-19: ubuntu.com/security/CVE-2024-42458; osv.dev had no noble record
#
# 🛑 .why no xwayland
#   - CVE-2026-121604: wlroots < 0.20.2 reads past a buffer when an X11 client sets a
#     crafted WM_CLASS. noble's wlroots is 0.17.1, ubuntu status "needs evaluation"
#   - the path is reachable only through xwayland. without the `xwayland` package,
#     sway runs no X server, and chrome draws through wayland directly
#   - so `xwayland` is a forbidden package here; a later need for it is a choice to
#     make on purpose, with this CVE in view
#
# .why --no-install-recommends
#   - sway recommends foot (a terminal), wmenu (a launcher), and sway-backgrounds;
#     a headless sway that runs one browser needs none
#   📜 2026-12-19 on the hetzner grove: sway 1.9-1build2, wayvnc 0.7.2-1build2,
#   libwlroots12t64 0.17.1-2.1build1, libneatvnc0 0.7.1+dfsg-2build3. neither package
#   ships a unit or a setuid file; sway's maintainer files remove one old conffile
#
# ⚠️ .for the caller that starts sway
#   - /etc/sway/config includes config.d/50-systemd-user.conf, which pushes
#     WAYLAND_DISPLAY into camper's systemd user manager. a headless session should
#     start sway with its own config (`sway -c <file>`), so no other user service
#     inherits the display
#
# usage:
#   rhx grove.provision --what 5.29.wayvnc --mode apply   # a grove's ground seat, which has sudo
######################################################################

# .what = the packages this bundle installs, and the ones it forbids
grove_provision_5_29_wayvnc_packages() { printf '%s\n' sway wayvnc; }
grove_provision_5_29_wayvnc_packages_forbidden() { printf '%s\n' xwayland; }

# .what = whether this box serves a wayland display at all
grove_provision_5_29_wayvnc_applies() { [[ "${GROVE_ENV_SERVER:-}" == cloud@* ]]; }
grove_provision_5_29_wayvnc_decline_reason() {
  printf 'no sway or wayvnc on %s — a cloud grove serves the display; a laptop views it with tigervnc (5.27.vncviewer)' "${GROVE_ENV_SERVER:-this box}"
}

# .what = any tcp listener on wayvnc's default port, or owned by a wayvnc process
# .why  = no root: `ss` lists every port, and names the process only where this
#   seat owns it — so port 5900 is checked by number, whoever has it
grove_provision_5_29_wayvnc_listeners() {
  { ss -Hltn 'sport = :5900' 2>/dev/null; ss -Hltnp 2>/dev/null | grep -i wayvnc; } | sort -u
}

grove_provision_5_29_wayvnc() {
  bundle.upgrade 5.29.wayvnc.provision.upsert
  bundle.upgrade 5.29.wayvnc.provision.verify
}
