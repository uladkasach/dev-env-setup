#!/usr/bin/env bash
######################################################################
# .what = write chrome's package defaults and the dpkg exclude, pin google's repo,
#         declare its signed source, and install google-chrome-stable — in that order
#
# .the order is the safety: the defaults land BEFORE the postinst can add its own
#   source, the exclude BEFORE dpkg can unpack the daily root job, and the pin BEFORE
#   any refresh sees google's repo (see `_.sh`)
#
# guarantee:
#   - idempotent: a box with every fact true takes no root and makes no write
#   - declines off `cloud@*` and off amd64, each with its reason
#   - a seat with no root declines with the line its human runs
#   - fail-closed: a key whose primaries differ from the pin installs no byte
#
# .security (checked 2026-12-17) — rule.forbid.unchecked-dependency-vulns
#   runs:   chrome's postinst as root: writes its own keyring, a desktop entry,
#           three alternatives, an apparmor profile, and (without the defaults) a
#           source. the browser runs as the seat's user, in its own sandbox
#   age:    159.0.8154.107-1, google's current stable; apt upgrades it with the box
#   holes:  chrome ships a security fix in most stable releases, so the defense is
#           currency: the pin keeps stable at 500, and the box's apt upgrade takes each
######################################################################

grove_provision_1_3_2_chrome_provision_upsert() {
  if ! grove_provision_1_3_2_chrome_applies; then
    echo "   🌙 $(grove_provision_1_3_2_chrome_decline_reason) — declined"
    return 0
  fi

  ####################################################################
  # 0. read every fact first — no root needed for any read
  ####################################################################
  local need_defaults=1 need_exclude=1 need_source=1 need_pkg=1 need_sweep=0
  grove_provision_1_3_2_chrome_defaults_ok && need_defaults=0
  grove_provision_1_3_2_chrome_exclude_ok && need_exclude=0
  grove_provision_1_3_2_chrome_source_ok && grove_provision_1_3_2_chrome_pref_ok && need_source=0
  pkg_present google-chrome-stable && need_pkg=0
  [[ -n "$(grove_provision_1_3_2_chrome_foreign_sources)" || -e "$(grove_provision_1_3_2_chrome_cronfile)" ]] && need_sweep=1

  if [[ $need_defaults -eq 0 && $need_exclude -eq 0 && $need_source -eq 0 && $need_pkg -eq 0 && $need_sweep -eq 0 ]]; then
    echo "   • chrome: defaults written, cron excluded, source declared, package installed — no work"
    return 0
  fi

  bundle.root.owns "google chrome" \
    "defaults: $(grove_provision_1_3_2_chrome_yn $need_defaults) · cron excluded: $(grove_provision_1_3_2_chrome_yn $need_exclude) · source declared: $(grove_provision_1_3_2_chrome_yn $need_source) · package: $(grove_provision_1_3_2_chrome_yn $need_pkg)" \
    || return 0

  ####################################################################
  # 1. the package defaults FIRST — so no postinst adds a source of its own
  ####################################################################
  if [[ $need_defaults -eq 1 ]]; then
    local defaultsdst
    defaultsdst="$(grove_provision_1_3_2_chrome_defaultsdst)"
    if ! grove_provision_1_3_2_chrome_defaults_text | sudo tee "$defaultsdst" >/dev/null; then
      echo "   💥 MalfunctionError: could not write $defaultsdst — no install follows" >&2
      return 1
    fi
    echo "   • $defaultsdst: chrome adds no apt source of its own"
  fi

  ####################################################################
  # 2. exclude the daily root job — before any unpack, so dpkg never writes it
  ####################################################################
  if [[ $need_exclude -eq 1 ]]; then
    local excludedst
    excludedst="$(grove_provision_1_3_2_chrome_excludedst)"
    if ! grove_provision_1_3_2_chrome_exclude_text | sudo tee "$excludedst" >/dev/null; then
      echo "   💥 MalfunctionError: could not write $excludedst — no install follows" >&2
      return 1
    fi
    echo "   • $excludedst: dpkg will never unpack chrome's daily root job"
  fi

  ####################################################################
  # 3. the pin, then the signed source — no refresh ever sees google's repo unpinned
  ####################################################################
  if [[ $need_source -eq 1 ]] && ! grove_provision_1_3_2_chrome_pref_ok; then
    local prefdst
    prefdst="$(grove_provision_1_3_2_chrome_prefdst)"
    if ! grove_provision_1_3_2_chrome_pref_text | sudo tee "$prefdst" >/dev/null; then
      echo "   💥 MalfunctionError: could not write the apt pin at $prefdst — no source follows" >&2
      return 1
    fi
    echo "   • $prefdst: google's repo may supply google-chrome-stable alone"
  fi
  if [[ $need_source -eq 1 ]] && ! grove_provision_1_3_2_chrome_source_ok; then
    local keytmp keydst srcdst
    keydst="$(grove_provision_1_3_2_chrome_keydst)"
    srcdst="$(grove_provision_1_3_2_chrome_srcdst)"
    keytmp="$(web_tempdir chromekey)" || return 1

    if ! web_fetch "https://dl.google.com/linux/linux_signing_key.pub" --into "$keytmp/google-linux.asc"; then
      echo "   💥 MalfunctionError: could not fetch google's linux release key" >&2
      echo "      ⇒ no source was declared, so a rerun is safe once dl.google.com answers" >&2
      rm -rf "$keytmp"
      return 1
    fi

    if ! web_verify_gpg_fingerprints --file "$keytmp/google-linux.asc" --fpr "$(grove_provision_1_3_2_chrome_fpr)"; then
      echo "      ⇒ chrome is NOT installed, and its source is NOT declared" >&2
      echo "      ⇒ the pin's sources: google.com/linuxrepositories and keyserver.ubuntu.com." >&2
      echo "        a real rotation is confirmed from two channels first" >&2
      rm -rf "$keytmp"
      return 1
    fi

    if ! sudo install -m 0644 -o root -g root "$keytmp/google-linux.asc" "$keydst"; then
      echo "   💥 MalfunctionError: could not install google's key to $keydst" >&2
      rm -rf "$keytmp"
      return 1
    fi
    rm -rf "$keytmp"
    echo "   • google's release key verified against its pinned fingerprint ✔"

    if ! grove_provision_1_3_2_chrome_sources_text | sudo tee "$srcdst" >/dev/null; then
      echo "   💥 MalfunctionError: could not declare chrome's apt source at $srcdst" >&2
      return 1
    fi
    echo "   • apt source: https://dl.google.com/linux/chrome-stable/deb/ stable main"
  fi

  ####################################################################
  # 4. a source or cron job written before this bundle (a hand install, or a
  #    postinst with no defaults): remove each, since this bundle owns both facts
  ####################################################################
  local f
  while IFS= read -r f; do
    [[ -n "$f" ]] || continue
    if ! grep -q 'dl.google.com' "$f"; then
      echo "   ✋ $f names no google repo — left in place, read it by hand" >&2
      return 1
    fi
    sudo rm -f -- "$f" || { echo "   💥 MalfunctionError: could not remove $f" >&2; return 1; }
    echo "   • removed $f — a google source beside this bundle's own"
  done < <(grove_provision_1_3_2_chrome_foreign_sources)
  local cron
  cron="$(grove_provision_1_3_2_chrome_cronfile)"
  if [[ -e "$cron" || -L "$cron" ]]; then
    if ! dpkg -S "$cron" 2>/dev/null | grep -q '^google-chrome'; then
      echo "   ✋ $cron is not a chrome package's file — left in place, read it by hand" >&2
      return 1
    fi
    sudo rm -f -- "$cron" || { echo "   💥 MalfunctionError: could not remove $cron" >&2; return 1; }
    echo "   • removed $cron — unpacked before the exclude"
  fi

  ####################################################################
  # 5. the package
  ####################################################################
  if [[ $need_source -eq 1 || $need_pkg -eq 1 || $need_sweep -eq 1 ]]; then
    if ! pkg_refresh; then
      echo "   💥 MalfunctionError: apt could not refresh with chrome's source declared" >&2
      echo "      read why: sudo apt-get update    # it names the source at fault" >&2
      return 1
    fi
  fi
  if [[ $need_pkg -eq 1 ]]; then
    if ! pkg_apt apt-get install -y --no-install-recommends google-chrome-stable; then
      echo "   💥 MalfunctionError: google-chrome-stable did not install" >&2
      echo "      read why: rhx apt.package.get --name google-chrome-stable" >&2
      return 1
    fi
    echo "   • google-chrome-stable installed ($(dpkg-query -W -f='${Version}' google-chrome-stable 2>/dev/null))"
  fi

  ####################################################################
  # 6. the claim the defaults exist for: the postinst added no source
  ####################################################################
  local foreign
  foreign="$(grove_provision_1_3_2_chrome_foreign_sources)"
  if [[ -n "$foreign" ]]; then
    echo "   ✋ chrome's postinst wrote a source of its own despite the defaults:" >&2
    sed 's/^/      /' <<<"$foreign" >&2
    echo "      read why: cat $(grove_provision_1_3_2_chrome_defaultsdst)" >&2
    return 1
  fi
  echo "   • no google source but this bundle's ✔"
}
