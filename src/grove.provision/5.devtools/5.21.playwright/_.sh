#!/usr/bin/env bash
######################################################################
# .what = the system libraries a playwright browser needs to launch —
#         chromium's set from `npx playwright install-deps chromium`, plus the
#         webkit libs a launch has named, declared here — and the apparmor
#         grant a headed chromium needs to build its sandbox
#
# .why it is a bundle
#   - a repo's e2e suite downloads its own browser build per playwright
#     version, into `~/.cache/ms-playwright`. that half is the repo's
#   - the browser then dlopens ~30 box-wide libs (nss, gbm, atk, cups, x11…)
#     and fonts. those want root, so no repo can place them on a grove seat
#     that holds no sudo — ⇒ a box-wide fact, owned by a bundle
#
# .why the list is DECLARED, never `playwright install-deps` at apply time
#   - install-deps calls `sudo apt-get` itself, so it skips this tree's apt
#     funnel: no wait on the dpkg lock, no noninteractive env — the needrestart
#     prompt that once held a grove's duct for 57 minutes (`grove.pkg.sh`)
#   - its preview mode lists every package apt would TOUCH, upgrades included,
#     so its output is not the declaration either
#
# .why keyed by os release
#   - 24.04 renamed half these packages (`libasound2` → `libasound2t64`), so
#     one list cannot serve two releases. a release with no row here DECLINES
#     loudly, rather than install a list written for another
#
# .why it also carries an apparmor profile
#   - ubuntu 23.10+ sets `kernel.apparmor_restrict_unprivileged_userns=1`, so
#     no unprivileged process may create a user namespace. chromium builds its
#     sandbox in one, so a HEADED launch fails with 'No usable sandbox' — which
#     blocks `browser.share`, since it shares that window over vnc. headless
#     launches are unaffected
#   - `playwright-chromium.apparmor` grants `userns` to playwright's downloaded
#     chromium alone, any user, any version. every other program keeps the
#     restriction, and chromium keeps its own sandbox. never `--no-sandbox`:
#     that turns the sandbox off, which is worse
#   - a kernel with no knob restricts naught, so both phases decline there
#
# ⚠️ .the concession
#   the attach path sits under /home, which each seat may write. any seat user
#   can place a binary at a match path and gain the userns exemption — a wider
#   kernel attack surface, never a root grant. the tighter form pins a root-owned
#   path (PLAYWRIGHT_BROWSERS_PATH=/opt/ms-playwright), and every skill and repo
#   suite must then carry that env var
#
# .refs = playwright v1.64.0, packages/playwright-core/src/server/registry/
#         nativeDeps.ts — `deps['ubuntu22.04-x64']` and `deps['ubuntu24.04-x64']`,
#         each its `tools` + `chromium`
#
# usage:
#   sudo -v && rhx grove.provision --what 5.21.playwright --mode apply
######################################################################

# .what = the os release this box runs, as playwright keys it — `ubuntu24.04`, or empty
# .why pop-os reports ID=pop with ID_LIKE=ubuntu, and ships ubuntu's package names
grove_provision_5_21_playwright_release() {
  local id="" like="" ver=""
  [[ -r /etc/os-release ]] || return 0
  id="$(. /etc/os-release && echo "${ID:-}")"
  like="$(. /etc/os-release && echo "${ID_LIKE:-}")"
  ver="$(. /etc/os-release && echo "${VERSION_ID:-}")"
  [[ "$id" == ubuntu || " $like " == *" ubuntu "* ]] && echo "ubuntu$ver"
}

# .what = the packages for this box's release, one per line — empty where none is declared
grove_provision_5_21_playwright_packages() {
  local release
  release="$(grove_provision_5_21_playwright_release)"
  case "$release" in
    ubuntu22.04|ubuntu24.04) ;;
    *) return 0 ;;
  esac

  # tools — a virtual display, and the fonts a page renders with. one list on both releases
  printf '%s\n' xvfb fonts-noto-color-emoji fonts-unifont libfontconfig1 \
    libfreetype6 xfonts-cyrillic xfonts-scalable fonts-liberation \
    fonts-ipafont-gothic fonts-wqy-zenhei fonts-tlwg-loma-otf fonts-freefont-ttf

  # chromium — the libs the browser binary dlopens. 24.04 renamed half of them to `*t64`
  case "$release" in
    ubuntu22.04)
      printf '%s\n' libasound2 libatk-bridge2.0-0 libatk1.0-0 \
        libatspi2.0-0 libcairo2 libcups2 libdbus-1-3 libdrm2 libgbm1 \
        libglib2.0-0 libnspr4 libnss3 libpango-1.0-0 libwayland-client0 libx11-6 libxcb1 \
        libxcomposite1 libxdamage1 libxext6 libxfixes3 libxkbcommon0 libxrandr2
      ;;
    ubuntu24.04)
      printf '%s\n' libasound2t64 libatk-bridge2.0-0t64 libatk1.0-0t64 \
        libatspi2.0-0t64 libcairo2 libcups2t64 libdbus-1-3 libdrm2 libgbm1 \
        libglib2.0-0t64 libnspr4 libnss3 libpango-1.0-0 libx11-6 libxcb1 \
        libxcomposite1 libxdamage1 libxext6 libxfixes3 libxkbcommon0 libxrandr2
      ;;
  esac

  # webkit — the libs the webkit build dlopens beyond chromium's set. measured
  #   2026-11-18: a grove's webkit e2e failed to launch for libevent alone (the
  #   bhrowser suite), so the row holds that lib; grow it from nativeDeps.ts
  #   `webkit` when a launch names another
  case "$release" in
    ubuntu22.04) printf '%s\n' libevent-2.1-7 ;;
    ubuntu24.04) printf '%s\n' libevent-2.1-7t64 ;;
  esac
}

# .what = does this kernel restrict unprivileged user namespaces?
# .why  = ubuntu 23.10+ kernels carry the knob and default it on. the knob's
#         PRESENCE gates the grant, never its value: a box set to 0 today may be
#         set to 1 tomorrow, and the profile is inert while the knob is off
grove_provision_5_21_playwright_userns_restricted() {
  [[ -e /proc/sys/kernel/apparmor_restrict_unprivileged_userns ]]
}

# .what = does the kernel have the playwright-chromium profile loaded?
# .why  = one reader for both configure phases. securityfs lists each loaded
#         profile as `<name>.<n>/`, and any user may list it — so a camper seat
#         verifies with no root
grove_provision_5_21_playwright_profile_loaded() {
  compgen -G '/sys/kernel/security/apparmor/policy/profiles/playwright-chromium.*' >/dev/null
}

grove_provision_5_21_playwright() {
  bundle.upgrade 5.21.playwright.provision.upsert
  bundle.upgrade 5.21.playwright.provision.verify
  bundle.upgrade 5.21.playwright.configure.upsert
  bundle.upgrade 5.21.playwright.configure.verify
}