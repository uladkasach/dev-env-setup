#!/usr/bin/env bash
######################################################################
# .what = google chrome stable on a cloud grove, from google's signed apt repo:
#         the key pinned by fingerprint, the repo confined to google-chrome-stable,
#         no source but this bundle's, and no daily root cron job
#
# .why  = a walled session (`rhx browser.walled.start --browser chrome`) runs real
#   chrome on the grove, since a site's bot check treats playwright's chromium apart.
#   updates arrive through apt, like every other package on the box
#
# .the tier
#   - `cloud@*` alone: the walled sessions run on a grove. a laptop browses with
#     firefox (`1.3.1.firefox`), and `local@cicd` runs no walled session
#   - amd64 alone: google builds chrome for linux on amd64 only
#
# 🛑 .why /etc/default/google-chrome is written BEFORE the install
#   - chrome's postinst writes its own source, `google-chrome.sources`, unless
#     that file sets `repo_add_once` to a value other than true. on a first
#     install with no such file it writes `repo_add_once="true"` and adds the source
#   - this bundle declares its own source, pinned and rendered here; a second one
#     from the postinst would be a second writer on what apt trusts
#   - `repo_reenable_on_distupgrade="false"` stops the re-add after a release upgrade
#   📜 measured 2026-12-17: postinst and cron of 159.0.8154.107-1, unpacked on the
#   hetzner grove (`install_deb822_sources`, `create_sources_lists`)
#
# 🛑 .why dpkg EXCLUDES /etc/cron.daily/google-chrome
#   - it links to /opt/google/chrome/cron/google-chrome, which runs as root each
#     day to rewrite google's key and re-add its source. this bundle owns both
#     facts, so the job has no work to do here; excluded, no root job runs at all
#
# .why the pin
#   - google's repo serves google-chrome-stable, -beta, -unstable, -canary, and
#     google-chrome-repo (a package that manages the source). at -1, every name but
#     stable is refused; stable stays at 500 and upgrades with the box
#   📜 2026-12-17: the Packages index of dl.google.com/linux/chrome-stable/deb
#   📜 2026-12-17 on the hetzner grove, `apt-cache policy`: stable's version line at
#   500; beta 161.0.8219.4-1 and google-chrome-repo 3 at -1, candidate (none)
#
# .why this bundle's key file sits apart from the package's
#   - the postinst always writes /usr/share/keyrings/google-chrome.gpg from the key
#     it embeds. this bundle's source names its own verified copy, so no file has two
#     writers, and no source of this bundle trusts a key the bundle did not check
#
# .what chrome itself puts on the box, read and kept
#   - /opt/google/chrome/chrome-sandbox, setuid root: chrome's own sandbox helper
#   - an apparmor profile that lets chrome make its user namespace, under the
#     kernel's userns restriction. chrome keeps its sandbox; never `--no-sandbox`
#   - x-www-browser + gnome-www-browser alternatives, and http/https handlers. firefox
#     (`1.3.1.firefox`) stays the desktop default it registers; xdg-open reads that first
#
# usage:
#   rhx grove.provision --what 1.3.2.chrome --mode apply   # a grove's ground seat, which has sudo
######################################################################

# .what = the key file and the apt source this bundle writes
grove_provision_1_3_2_chrome_keydst() { printf '/usr/share/keyrings/google-linux.asc'; }
grove_provision_1_3_2_chrome_srcdst() { printf '/etc/apt/sources.list.d/google-chrome-stable.sources'; }

# .what = the apt sources chrome's own postinst or cron would write; none may exist
grove_provision_1_3_2_chrome_foreign_sources() {
  local f
  for f in /etc/apt/sources.list.d/google-chrome.sources /etc/apt/sources.list.d/google-chrome.list; do
    [[ -e "$f" ]] && printf '%s\n' "$f"
  done
}

# .what = the pinned primary fingerprint of google's linux package release key
# .the pin, and where it came from — three channels, read 2026-12-17
#   - google.com/linuxrepositories: the active key, EB4C 1BFD … D38B 4796
#   - keyserver.ubuntu.com: the same primary, rsa4096, created 2016-04-12
#   - chrome's own postinst embeds this key, with this primary in its header
#   - the served https://dl.google.com/linux/linux_signing_key.pub had this one
#     primary and 8 subkeys. `4CCA 1EAF … 7FAC 5991` is the RETIRED key, never this pin
grove_provision_1_3_2_chrome_fpr() { printf 'EB4C1BFD4F042F6DDDCCEC917721F63BD38B4796'; }

# .what = the deb822 source this bundle writes — ONE renderer, compared whole
# .note = the URI is the one chrome's own postinst names today
grove_provision_1_3_2_chrome_sources_text() {
  printf 'Types: deb\nURIs: https://dl.google.com/linux/chrome-stable/deb/\nSuites: stable\nComponents: main\nArchitectures: amd64\nSigned-By: %s\n' \
    "$(grove_provision_1_3_2_chrome_keydst)"
}

# .what = whether the declared source is THIS bundle's: the exact text, and a key
#         file whose primaries are the pinned one
grove_provision_1_3_2_chrome_source_ok() {
  local keydst
  keydst="$(grove_provision_1_3_2_chrome_keydst)"
  [[ -s "$keydst" ]] || return 1
  [[ "$(cat "$(grove_provision_1_3_2_chrome_srcdst)" 2>/dev/null)" == "$(grove_provision_1_3_2_chrome_sources_text)" ]] || return 1
  web_verify_gpg_fingerprints --file "$keydst" \
    --fpr "$(grove_provision_1_3_2_chrome_fpr)" >/dev/null 2>&1
}

# .what = the apt pin that confines google's repo to google-chrome-stable
# .the stable stanza comes first, so the specific claim reads before the general one
grove_provision_1_3_2_chrome_prefdst() { printf '/etc/apt/preferences.d/google-chrome'; }
grove_provision_1_3_2_chrome_pref_text() {
  printf '# written by dev-env-setup 1.3.2.chrome: google may supply google-chrome-stable alone\n'
  printf 'Package: google-chrome-stable\nPin: origin dl.google.com\nPin-Priority: 500\n\n'
  printf 'Package: *\nPin: origin dl.google.com\nPin-Priority: -1\n'
}
grove_provision_1_3_2_chrome_pref_ok() {
  [[ "$(cat "$(grove_provision_1_3_2_chrome_prefdst)" 2>/dev/null)" == "$(grove_provision_1_3_2_chrome_pref_text)" ]]
}

# .what = the package defaults that stop chrome's postinst and cron from a source of their own
grove_provision_1_3_2_chrome_defaultsdst() { printf '/etc/default/google-chrome'; }
grove_provision_1_3_2_chrome_defaults_text() {
  printf '# written by dev-env-setup 1.3.2.chrome: its own source is declared there, so chrome adds none\n'
  printf 'repo_add_once="false"\nrepo_reenable_on_distupgrade="false"\n'
}
grove_provision_1_3_2_chrome_defaults_ok() {
  [[ "$(cat "$(grove_provision_1_3_2_chrome_defaultsdst)" 2>/dev/null)" == "$(grove_provision_1_3_2_chrome_defaults_text)" ]]
}

# .what = the daily root job dpkg must never write, and the dpkg config that says so
grove_provision_1_3_2_chrome_cronfile() { printf '/etc/cron.daily/google-chrome'; }
grove_provision_1_3_2_chrome_excludedst() { printf '/etc/dpkg/dpkg.cfg.d/google-chrome-no-cron'; }
grove_provision_1_3_2_chrome_exclude_text() {
  printf '# written by dev-env-setup 1.3.2.chrome: the daily root job of chrome is never unpacked\n'
  printf 'path-exclude=%s\n' "$(grove_provision_1_3_2_chrome_cronfile)"
}
grove_provision_1_3_2_chrome_exclude_ok() {
  [[ "$(cat "$(grove_provision_1_3_2_chrome_excludedst)" 2>/dev/null)" == "$(grove_provision_1_3_2_chrome_exclude_text)" ]]
}

# .what = the binary a walled session launches
grove_provision_1_3_2_chrome_bin() { printf '/opt/google/chrome/chrome'; }

# .what = whether this box runs chrome at all, and the reason where it does not
grove_provision_1_3_2_chrome_applies() {
  [[ "${GROVE_ENV_SERVER:-}" == cloud@* ]] || return 1
  [[ "$(dpkg --print-architecture 2>/dev/null)" == amd64 ]]
}
grove_provision_1_3_2_chrome_decline_reason() {
  if [[ "${GROVE_ENV_SERVER:-}" != cloud@* ]]; then
    printf 'no chrome on %s — a walled session runs on a cloud grove; a laptop browses with firefox' "${GROVE_ENV_SERVER:-this box}"
    return 0
  fi
  printf "google builds chrome for amd64 alone; this box is '%s'" "$(dpkg --print-architecture 2>/dev/null || echo '?')"
}

# .what = `yes` for a fact already true (need flag 0), `no` otherwise — for the root line
grove_provision_1_3_2_chrome_yn() { [[ "$1" -eq 0 ]] && echo yes || echo no; }

grove_provision_1_3_2_chrome() {
  bundle.upgrade 1.3.2.chrome.provision.upsert
  bundle.upgrade 1.3.2.chrome.provision.verify
}
