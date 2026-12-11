#!/usr/bin/env bash
######################################################################
# .what = mask xpra's system units, exclude its handler files from dpkg, declare
#         xpra.org's signed source, and install this role's packages with no
#         recommends — in that order
#
# .the order is the safety: the mask lands BEFORE a package can start its socket
#   on TCP 14500, and the exclude lands BEFORE dpkg can unpack a link handler
#   (see `_.sh`)
#
# guarantee:
#   - idempotent: a box with every fact true takes no root and makes no write
#   - declines off `cloud@*` and `local@unix`, and off noble, each with its reason
#   - a seat with no root declines with the line its human runs
#   - fail-closed: a key whose primaries differ from the pin installs no byte
#
# .security (checked 2026-12-09) — rule.forbid.unchecked-dependency-vulns
#   runs:   xpra-server's postinst as root: enables + starts xpra.socket (TCP 14500,
#           root), so the units are masked first. xpra-client-gtk3's postinst only
#           byte-compiles its python. server and client run as the seat's user
#   age:    7.0-r0-1, current upstream line; xpra.org builds noble
#   holes:  none open at 7.0 — searched: xpra's docs/SECURITY.md known issues, the
#           synacktiv client advisory, the debian + ubuntu cve trackers, osv.dev
#           (`rhx vulns.search --name xpra`: 0 records — xpra.org publishes on its
#           own site alone). full record: `define.5-28-xpra.safety-review`
######################################################################

grove_provision_5_28_xpra_provision_upsert() {
  if ! grove_provision_5_28_xpra_applies; then
    echo "   🌙 $(grove_provision_5_28_xpra_decline_reason) — declined"
    return 0
  fi
  local role
  role="$(grove_provision_5_28_xpra_role)"

  ####################################################################
  # 0. read every fact first — no root needed for any read
  ####################################################################
  local need_mask=1 need_exclude=1 need_source=1 need_pkg=0 need_sweep=0 pkg
  grove_provision_5_28_xpra_units_masked && need_mask=0
  grove_provision_5_28_xpra_exclude_ok && need_exclude=0
  grove_provision_5_28_xpra_source_ok && grove_provision_5_28_xpra_pref_ok && need_source=0
  while IFS= read -r pkg; do
    pkg_present "$pkg" || need_pkg=1
  done < <(grove_provision_5_28_xpra_packages)
  [[ -n "$(grove_provision_5_28_xpra_handlers_present)" ]] && need_sweep=1

  if [[ $need_mask -eq 0 && $need_exclude -eq 0 && $need_source -eq 0 && $need_pkg -eq 0 && $need_sweep -eq 0 ]]; then
    echo "   • xpra $role: units masked, handlers excluded, source declared, packages installed — no work"
    return 0
  fi

  bundle.root.owns "the xpra $role" \
    "units masked: $(grove_provision_5_28_xpra_yn $need_mask) · handlers excluded: $(grove_provision_5_28_xpra_yn $need_exclude) · source declared: $(grove_provision_5_28_xpra_yn $need_source) · packages: $(grove_provision_5_28_xpra_yn $need_pkg)" \
    || return 0

  ####################################################################
  # 1. mask every system unit FIRST — a mask needs no unit file to exist
  ####################################################################
  if [[ $need_mask -eq 1 ]]; then
    local said units
    mapfile -t units < <(grove_provision_5_28_xpra_units)
    if ! said="$(sudo systemctl mask "${units[@]}" 2>&1)"; then
      echo "   💥 MalfunctionError: could not mask the xpra system units — no install follows" >&2
      bundle.said "      " "$said" >&2
      return 1
    fi
    echo "   • masked ${units[*]} — before any install, so no postinst can start them"
  fi

  ####################################################################
  # 2. exclude the handler files — before any unpack, so dpkg never writes them
  ####################################################################
  if [[ $need_exclude -eq 1 ]]; then
    local excludedst
    excludedst="$(grove_provision_5_28_xpra_excludedst)"
    if ! grove_provision_5_28_xpra_exclude_text | sudo tee "$excludedst" >/dev/null; then
      echo "   💥 MalfunctionError: could not write $excludedst — no install follows" >&2
      return 1
    fi
    echo "   • $excludedst: dpkg will never unpack xpra's link or session-file handlers"
  fi

  ####################################################################
  # 3. the signed source
  ####################################################################
  local keydst srcdst
  keydst="$(grove_provision_5_28_xpra_keydst)"
  srcdst="$(grove_provision_5_28_xpra_srcdst)"
  if [[ $need_source -eq 1 ]]; then
    # the pin lands before the source, so no refresh ever sees xpra.org unpinned
    local prefdst
    prefdst="$(grove_provision_5_28_xpra_prefdst)"
    if ! grove_provision_5_28_xpra_pref_ok; then
      if ! grove_provision_5_28_xpra_pref_text | sudo tee "$prefdst" >/dev/null; then
        echo "   💥 MalfunctionError: could not write the apt pin at $prefdst — no source follows" >&2
        return 1
      fi
      echo "   • $prefdst: xpra.org may supply xpra's own packages alone"
    fi
  fi
  if [[ $need_source -eq 1 ]] && ! grove_provision_5_28_xpra_source_ok; then
    local keytmp
    keytmp="$(web_tempdir xprakey)" || return 1

    if ! web_fetch "https://xpra.org/xpra.asc" --into "$keytmp/xpra.asc"; then
      echo "   💥 MalfunctionError: could not fetch xpra.org's release key" >&2
      echo "      ⇒ no write was made, so a rerun is safe once https://xpra.org/xpra.asc answers" >&2
      rm -rf "$keytmp"
      return 1
    fi

    if ! web_verify_gpg_fingerprints --file "$keytmp/xpra.asc" --fpr "$(grove_provision_5_28_xpra_fpr)"; then
      echo "      ⇒ xpra is NOT installed, and its source is NOT declared" >&2
      echo "      ⇒ the pin's sources: the xpra repo's docs/_data/downloads.yml + docs/SECURITY.md," >&2
      echo "        and keyserver.ubuntu.com. a real rotation is confirmed from two channels first" >&2
      rm -rf "$keytmp"
      return 1
    fi

    if ! sudo install -m 0644 -o root -g root "$keytmp/xpra.asc" "$keydst"; then
      echo "   💥 MalfunctionError: could not install xpra's key to $keydst" >&2
      rm -rf "$keytmp"
      return 1
    fi
    rm -rf "$keytmp"
    echo "   • xpra.org's release key verified against its pinned fingerprint ✔"

    if ! grove_provision_5_28_xpra_sources_text | sudo tee "$srcdst" >/dev/null; then
      echo "   💥 MalfunctionError: could not declare xpra's apt source at $srcdst" >&2
      return 1
    fi
    echo "   • apt source: https://xpra.org $(grove_provision_5_28_xpra_codename) main"
  fi

  ####################################################################
  # 4. the packages — no recommends: on the server two of them are listeners
  ####################################################################
  if [[ $need_source -eq 1 || $need_pkg -eq 1 ]]; then
    if ! pkg_refresh; then
      echo "   💥 MalfunctionError: apt could not refresh with xpra's source declared" >&2
      echo "      read why: sudo apt-get update    # it names the source at fault" >&2
      return 1
    fi
  fi
  if [[ $need_pkg -eq 1 ]]; then
    local pkgs
    mapfile -t pkgs < <(grove_provision_5_28_xpra_packages)
    if ! pkg_apt apt-get install -y --no-install-recommends "${pkgs[@]}"; then
      echo "   💥 MalfunctionError: ${pkgs[*]} did not install" >&2
      echo "      read why: rhx apt.package.get --name ${pkgs[0]}" >&2
      return 1
    fi
    echo "   • ${pkgs[*]} installed ($(dpkg-query -W -f='${Version}' xpra-common 2>/dev/null))"
  fi

  ####################################################################
  # 5. a handler file unpacked before the exclude existed: remove it, and
  #    rebuild the desktop + mime caches that still name it
  ####################################################################
  local present f
  present="$(grove_provision_5_28_xpra_handlers_present)"
  if [[ -n "$present" ]]; then
    while IFS= read -r f; do
      if ! dpkg -S "$f" 2>/dev/null | grep -q '^xpra'; then
        echo "   ✋ $f is not an xpra package's file — left in place, read it by hand" >&2
        return 1
      fi
      sudo rm -f -- "$f" || { echo "   💥 MalfunctionError: could not remove $f" >&2; return 1; }
      echo "   • removed $f — an xpra handler unpacked before the exclude"
    done <<<"$present"
    command -v update-desktop-database >/dev/null 2>&1 && sudo update-desktop-database -q /usr/share/applications
    command -v update-mime-database >/dev/null 2>&1 && sudo update-mime-database /usr/share/mime
  fi

  ####################################################################
  # 6. the claim the order exists for: no xpra listener after the install
  ####################################################################
  local listeners
  listeners="$(grove_provision_5_28_xpra_listeners)"
  if [[ -n "$listeners" ]]; then
    echo "   ✋ an xpra listener is live after the install — the mask did not stop it" >&2
    echo "$listeners" | sed 's/^/      /' >&2
    echo "      read why: systemctl status xpra.socket xpra.service" >&2
    return 1
  fi
  echo "   • no xpra listener on any tcp or udp port ✔"
}
