#!/usr/bin/env bash
######################################################################
# .what = xpra from xpra.org's signed apt repo: the SERVER on a cloud grove, the
#         CLIENT on a laptop. every system unit masked, no listener on any tcp or
#         udp port, and no xpra link or session-file handler on either box
#
# .why  = `rhx browser.share` shows a grove's browser to a human. xpra replaces
#   the x11vnc share and adds window resize. each viewer reaches a session through
#   camper's own ssh session and the per-user socket in /run/user/<uid>/xpra/, so
#   neither box needs a port open
#
# .the two roles, by tier
#   - `cloud@*`    → server: xpra-server, xpra-x11, xpra-client (cli subcommands),
#                    xpra-codecs (video encoders)
#   - `local@unix` → client: xpra-client-gtk3 (the window), xpra-codecs (decoders)
#   - every other tier declines: `local@cicd` has no screen to view on, and a
#     house grove serves no browser.share
#   - one source, one key, one mask, one exclude for both: the roles differ by
#     package list and seat config alone (`rule.forbid.divergence-without-a-physical-reason`)
#
# .why noble alone
#   - xpra 7.x depends on python3 >= 3.12 and << 3.13: noble's. another release
#     gets no entry here, and declines loudly rather than install a list built for noble
#
# 🛑 .why the units are MASKED BEFORE the install, never after
#   - xpra-server's postinst runs `deb-systemd-helper enable xpra.socket` and then
#     `deb-systemd-invoke start xpra.service xpra.socket` on a first install
#   - xpra.socket listens on TCP 14500 as root (`ListenStream=14500`), so a mask
#     after the install leaves that port open for the gap between the two
#   - an admin mask (`/etc/systemd/system/<unit>` → /dev/null) survives the
#     postinst: `deb-systemd-helper unmask` lifts only a mask it made itself,
#     and a masked unit refuses `start`
#   - all four units: xpra.socket, xpra.service, xpra-encoder.socket,
#     xpra-encoder.service. the client role masks them too: the client set pulls
#     no server today, and the mask makes a future dependency that does start naught
#
# 🛑 .why --no-install-recommends
#   - xpra-server RECOMMENDS xpra-html5 (a web client that needs a web listener),
#     cups-daemon (a print listener), ibus, and a codec set. none is needed here,
#     and the first two are listeners
#   - xpra-client-gtk3 RECOMMENDS xpra-x11 and xpra-audio; the client needs
#     neither. xpra-codecs is named outright: without it the client decodes
#     rgb and png alone, too slow over ssh
#
# 🛑 .why dpkg EXCLUDES the handler files, written before the install
#   - xpra-client-gtk3 ships `xpra.desktop`, which claims 14 url schemes
#     (xpra, xpras, xpra+ssh, xpra+tcp, xpra+tls, xpra+ws, …) to run
#     `xpra attach %u`; before 6.5.1 one click on such a link ran a local
#     command (synacktiv, 2026-07-09: the xpra+ssh path)
#   - it also ships `xpra-launcher.desktop`, which opens `*.xpra` session files
#     (application/x-xpraconfig) in `xpra_launcher`. a downloaded session file
#     names its own connection, ssh command included: the same one click, via a file
#   - a user-level override (a copy with no MimeType, or Hidden=true) is read by
#     GIO, but xdg-utils' fallback scan reads each .desktop file directly and
#     can still land on the system copy. so the files are never written at all:
#     `path-exclude` in /etc/dpkg/dpkg.cfg.d/ makes dpkg skip them on every
#     unpack, first install and each upgrade alike
#   - `xpra-gui.desktop` (the menu entry, `Exec=xpra`) claims no type, and stays
#   📜 measured 2026-12-09: unpacked xpra-client-gtk3 7.0-r0-1 on the hetzner grove
#
# .why each seat's config binds no abstract socket (server)
#   - by default a linux session opens `@xpra/<display>`, an abstract socket that
#     no file mode guards: any local user may connect, and only xpra's peercred
#     check stands between them and the session — the check that regressed in
#     6.3.0-6.3.4 (xpra #4686)
#   - `bind = noabstract` drops it; the session stays reachable at
#     /run/user/<uid>/xpra/<display>/socket, under a 0700 /run/user/<uid>
#     📜 measured 2026-12-06: `:207` opened `@xpra/207`; `:208` with the flag did not
#
# .why the apt source is RENDERED here, never fetched
#   - upstream's own instructions download `xpra.sources` from raw.githubusercontent;
#     that file names what apt trusts, so its text is declared in this repo
#
# .refs = the safety review, with every citation: `define.5-28-xpra.safety-review`
#
# usage:
#   rhx grove.provision --what 5.28.xpra --mode apply   # a grove's ground seat, which has sudo
#   sudo -v && rhx grove.provision --what 5.28.xpra --mode apply   # a laptop
######################################################################

# .what = the role this box plays, or a non-zero exit where it plays none
grove_provision_5_28_xpra_role() {
  case "${GROVE_ENV_SERVER:-}" in
    cloud@*) printf 'server' ;;
    local@unix) printf 'client' ;;
    *) return 1 ;;
  esac
}

# .what = the key file and the apt source, at the paths xpra.org's own docs use
grove_provision_5_28_xpra_keydst() { printf '/usr/share/keyrings/xpra.asc'; }
grove_provision_5_28_xpra_srcdst() { printf '/etc/apt/sources.list.d/xpra.sources'; }

# .what = the pinned primary fingerprint of xpra.org's package release key
# .the pin, and where it came from — TIER 2: two independent channels, read 2026-12-06
#   - the xpra repo: `docs/_data/downloads.yml` (the key's `fingerprint`) and
#     `docs/SECURITY.md` ("the same as the one used for ... packages")
#   - keyserver.ubuntu.com index: uid `Xpra`, rsa4096, created 2023-06-10
#   - the served https://xpra.org/xpra.asc had exactly this one primary
#   - `F18AD6BB` (0x18ADB31CF18AD6BB) is the RETIRED sha1-signed key (xpra #3446),
#     never this pin
grove_provision_5_28_xpra_fpr() { printf 'B4993B57323148E37977E5D873254CAD17978FAF'; }

# .what = the os codename xpra.org builds this channel for, or a non-zero exit
grove_provision_5_28_xpra_codename() {
  local c=""
  c="$(. /etc/os-release 2>/dev/null && printf '%s' "${UBUNTU_CODENAME:-}")"
  [[ "$c" == noble ]] || return 1
  printf '%s' "$c"
}

# .what = the deb822 source this bundle writes — ONE renderer, compared whole
grove_provision_5_28_xpra_sources_text() {
  local c
  c="$(grove_provision_5_28_xpra_codename)" || return 1
  printf 'Types: deb\nURIs: https://xpra.org\nSuites: %s\nComponents: main\nSigned-By: %s\n' \
    "$c" "$(grove_provision_5_28_xpra_keydst)"
}

# .what = whether the declared source is THIS bundle's: the exact text, and a key
#         file whose primaries are the pinned one
grove_provision_5_28_xpra_source_ok() {
  local want keydst
  keydst="$(grove_provision_5_28_xpra_keydst)"
  want="$(grove_provision_5_28_xpra_sources_text)" || return 1
  [[ -s "$keydst" ]] || return 1
  [[ "$(cat "$(grove_provision_5_28_xpra_srcdst)" 2>/dev/null)" == "$want" ]] || return 1
  web_verify_gpg_fingerprints --file "$keydst" \
    --fpr "$(grove_provision_5_28_xpra_fpr)" >/dev/null 2>&1
}

# .what = the apt pin that confines xpra.org to xpra's own packages
# .why  = an unpinned third-party repo replaces any distro package of the same name
#   at a higher version, and that package's postinst runs as root. xpra.org serves
#   `xserver-xorg-video-dummy` beside ubuntu's: unpinned, it would take over a system
#   X driver. at 100, a name ubuntu also serves keeps ubuntu's (500); a name only
#   xpra.org serves still installs. xpra's own packages stay at 500
#   📜 2026-12-11: 23 names on xpra.org noble; `xpra` + `xserver-xorg-video-dummy`
#   overlap ubuntu's archive
# .the xpra-* stanza comes first, so the specific claim reads before the general one
#   📜 2026-12-11 on the hetzner grove, `apt-cache policy`: every xpra-server version
#   at 500; xserver-xorg-video-dummy 1:0.4.1-3 (xpra.org) at 100 loses to ubuntu's
#   OLDER 1:0.4.0 at 500 — the pin refuses the higher-version takeover
#   ⚠️ the per-source lines in that output (`100 https://xpra.org …`) are the
#   source's own priority; the pin shows on each VERSION line
grove_provision_5_28_xpra_prefdst() { printf '/etc/apt/preferences.d/xpra'; }
grove_provision_5_28_xpra_pref_text() {
  printf '# written by dev-env-setup 5.28.xpra: xpra.org may supply xpra alone\n'
  printf 'Package: xpra-*\nPin: origin xpra.org\nPin-Priority: 500\n\n'
  printf 'Package: *\nPin: origin xpra.org\nPin-Priority: 100\n'
}
grove_provision_5_28_xpra_pref_ok() {
  [[ "$(cat "$(grove_provision_5_28_xpra_prefdst)" 2>/dev/null)" == "$(grove_provision_5_28_xpra_pref_text)" ]]
}

# .what = the handler files dpkg must never write, and the dpkg config that says so
grove_provision_5_28_xpra_handler_files() {
  printf '%s\n' \
    /usr/share/applications/xpra.desktop \
    /usr/share/applications/xpra-launcher.desktop \
    /usr/share/mime/packages/application-x-xpraconfig.xml
}
grove_provision_5_28_xpra_excludedst() { printf '/etc/dpkg/dpkg.cfg.d/xpra-no-handlers'; }
grove_provision_5_28_xpra_exclude_text() {
  printf '# written by dev-env-setup 5.28.xpra: xpra link and session-file handlers are never unpacked\n'
  grove_provision_5_28_xpra_handler_files | sed 's/^/path-exclude=/'
}
grove_provision_5_28_xpra_exclude_ok() {
  [[ "$(cat "$(grove_provision_5_28_xpra_excludedst)" 2>/dev/null)" == "$(grove_provision_5_28_xpra_exclude_text)" ]]
}

# .what = any handler file present on disk
grove_provision_5_28_xpra_handlers_present() {
  local f
  while IFS= read -r f; do [[ -e "$f" ]] && printf '%s\n' "$f"; done < <(grove_provision_5_28_xpra_handler_files)
}

# .what = every url scheme and mime type xpra's handler files claim — what the
#         client verify asks the desktop for, one by one
# .note = read from xpra.desktop + xpra-launcher.desktop of 7.0-r0-1; a new claim
#   in a later version is caught by the file check, since the files never land
grove_provision_5_28_xpra_handler_types() {
  local s
  for s in xpra xpras xpra+tls xpratls xpra+ssl xprassl xpra+tcp xpratcp xpra+ssh xprassh xpra+ws xpraws xpra+wss xprawss; do
    printf 'x-scheme-handler/%s\n' "$s"
  done
  printf 'application/x-xpraconfig\n'
}

# .what = the packages this role installs, and the ones it forbids
# .why xpra-client on the server — `xpra stop`, `xpra info`, and `xpra attach` are
#   client subcommands. 📜 2026-12-06 on the hetzner grove, with server + x11 alone:
#   "unable to use the 'stop' subcommand: the 'xpra-client' component is not
#   installed", and the session lived on. it ships no .desktop file
# .why xpra-codecs on the server — the video ENCODERS: vpx (vp8, vp9), x264 and
#   openh264 (h264), aom (av1). without them a scroll is sent as stills, slow
#   over ssh. xpra-codecs-extras stays off: it carries avif, de265 (an hevc
#   decoder), and a pytorch module — no encoder browser.share uses
#   📜 2026-12-09: both packages' file lists read on the hetzner grove; neither
#   ships a unit or a .desktop file
grove_provision_5_28_xpra_packages() {
  case "$(grove_provision_5_28_xpra_role)" in
    server) printf '%s\n' xpra-server xpra-x11 xpra-client xpra-codecs ;;
    client) printf '%s\n' xpra-client-gtk3 xpra-codecs ;;
  esac
}
grove_provision_5_28_xpra_packages_forbidden() {
  case "$(grove_provision_5_28_xpra_role)" in
    server) printf '%s\n' xpra-html5 xpra-client-gtk3 ;;
    client) printf '%s\n' xpra-html5 xpra-server ;;
  esac
}

# .what = the seat config this role writes to ~/.config/xpra/xpra.conf
grove_provision_5_28_xpra_conf_declared() {
  printf '%s/grove.provision/5.devtools/5.28.xpra/xpra.%s.conf' "$GROVE_SRC" "$(grove_provision_5_28_xpra_role)"
}

# .what = the oldest xpra this bundle accepts, read from xpra-common (both roles have it)
# .why  = 7.0 fixed websocket origin checks and peer-string validation, and the
#   6.5.x line fixed the decoder overflows and the mmap confused deputy
grove_provision_5_28_xpra_version_floor() { printf '7.0'; }

# .what = the four system units the server package ships, every one masked
grove_provision_5_28_xpra_units() { printf '%s\n' xpra.socket xpra.service xpra-encoder.socket xpra-encoder.service; }

# .what = whether every system unit is masked
grove_provision_5_28_xpra_units_masked() {
  local unit
  while IFS= read -r unit; do
    [[ "$(systemctl is-enabled "$unit" 2>/dev/null)" == masked ]] || return 1
  done < <(grove_provision_5_28_xpra_units)
}

# .what = any tcp or udp listener on xpra's system port, or owned by an xpra process
# .why  = no root: `ss` lists every port, and names the process only where this
#   seat owns it — so port 14500 is checked by number, whoever has it
grove_provision_5_28_xpra_listeners() {
  { ss -Hltnu 'sport = :14500' 2>/dev/null; ss -Hltnup 2>/dev/null | grep -i xpra; } | sort -u
}

# .what = the reason this box plays no role, for a decline line
grove_provision_5_28_xpra_decline_reason() {
  if ! grove_provision_5_28_xpra_role >/dev/null; then
    printf 'no xpra on %s — a cloud grove serves the display, a laptop (local@unix) views it' "${GROVE_ENV_SERVER:-this box}"
    return 0
  fi
  printf "xpra 7.x is declared for noble alone; this box is '%s'" \
    "$(. /etc/os-release 2>/dev/null && printf '%s' "${UBUNTU_CODENAME:-?}")"
}

# .what = `yes` for a fact already true (need flag 0), `no` otherwise — for the root line
grove_provision_5_28_xpra_yn() { [[ "$1" -eq 0 ]] && echo yes || echo no; }

# .what = whether this box plays a role here at all
grove_provision_5_28_xpra_applies() {
  grove_provision_5_28_xpra_role >/dev/null && grove_provision_5_28_xpra_codename >/dev/null
}

grove_provision_5_28_xpra() {
  bundle.upgrade 5.28.xpra.provision.upsert
  bundle.upgrade 5.28.xpra.provision.verify
  bundle.upgrade 5.28.xpra.configure.upsert
  bundle.upgrade 5.28.xpra.configure.verify
}
