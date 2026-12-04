#!/usr/bin/env bash
######################################################################
# .what = install and load the apparmor profile that lets playwright's
#         chromium create a user namespace, where the kernel restricts them
#
# guarantee:
#   - declines on a kernel with no userns restriction: no grant is owed there
#   - idempotent: a byte-equal file under a loaded profile is a [KEEP]; neither
#     the write nor the reload repeats
#   - reads the box before it asks for root (`bundle.root.declines`)
######################################################################

grove_provision_5_21_playwright_configure_upsert() {
  local declared="$GROVE_SRC/grove.provision/5.devtools/5.21.playwright/playwright-chromium.apparmor"
  local live="/etc/apparmor.d/playwright-chromium"

  [[ -r "$declared" ]] || { echo "   ✋ the declared profile is absent at $declared" >&2; return 1; }

  # no restriction on this kernel → chromium already creates its namespace
  if ! grove_provision_5_21_playwright_userns_restricted; then
    echo "   🌙 this kernel restricts no user namespaces — no apparmor grant owed"
    return 0
  fi

  # the profile declares abi 4.0; a box without it cannot parse the profile
  if [[ ! -e /etc/apparmor.d/abi/4.0 ]]; then
    echo "   ✋ the kernel restricts user namespaces, yet apparmor abi 4.0 is absent" >&2
    echo "      ⇒ the profile cannot load, so a headed playwright chromium fails with 'No usable sandbox'" >&2
    echo "      read why: dpkg -s apparmor | grep Version" >&2
    return 1
  fi

  # both halves of the claim: the file has the profile, and the kernel has it loaded
  local file_current=0 loaded=0
  cmp -s "$declared" "$live" && file_current=1
  grove_provision_5_21_playwright_profile_loaded && loaded=1

  if (( file_current && loaded )); then
    echo "   • playwright-chromium apparmor profile current and loaded ✔"
    return 0
  fi

  if ! pkg_can_sudo; then
    bundle.root.declines "the playwright-chromium apparmor profile" \
      "file current=$file_current, loaded=$loaded"
    return 0
  fi

  if (( ! file_current )); then
    sudo install -m 0644 -o root -g root "$declared" "$live" || {
      echo "   ✋ could not write $live" >&2; return 1; }
    echo "   • playwright-chromium apparmor profile written to $live"
  fi

  # a load is how the kernel learns the profile; a file alone waits for the next boot
  local said
  if ! said="$(timeout -k 5 30 sudo apparmor_parser -r "$live" 2>&1)"; then
    echo "   ✋ apparmor_parser could not load $live" >&2
    echo "      ⇒ $said" >&2
    return 1
  fi
  echo "   • playwright-chromium apparmor profile loaded"
}
