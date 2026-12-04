#!/usr/bin/env bash
######################################################################
# .what = prove the playwright-chromium apparmor profile is on disk AND loaded
#
# .why the kernel's list is read, never the file alone
#   apparmor reads /etc/apparmor.d at boot. a current file never loaded is a
#   grant no process has, until the next reboot
#
# guarantee:
#   - READ-ONLY, and needs no root: the file is 0644, and the per-profile
#     dirs under securityfs are listable by any user
######################################################################

grove_provision_5_21_playwright_configure_verify() {
  local declared="$GROVE_SRC/grove.provision/5.devtools/5.21.playwright/playwright-chromium.apparmor"
  local live="/etc/apparmor.d/playwright-chromium"
  local fix="fix: sudo -v && rhx grove.provision --what 5.21.playwright --mode apply"
  local failed=0

  if ! grove_provision_5_21_playwright_userns_restricted; then
    echo "   🌙 this kernel restricts no user namespaces — no claim to prove"
    return 0
  fi

  if cmp -s "$declared" "$live"; then
    echo "   • $live matches the declared profile ✔"
  else
    echo "   ✋ $live differs from the declared profile, or is absent" >&2
    echo "      ⇒ a headed playwright chromium fails at launch with 'No usable sandbox'" >&2
    echo "      $fix" >&2
    failed=1
  fi

  if grove_provision_5_21_playwright_profile_loaded; then
    echo "   • the kernel has the playwright-chromium profile loaded ✔"
  else
    echo "   ✋ the kernel has no playwright-chromium profile loaded" >&2
    echo "      ⇒ the file may be current, and chromium still gets no namespace until a load" >&2
    echo "      $fix" >&2
    failed=1
  fi

  return $failed
}
