#!/usr/bin/env bash
# .what = prove this seat's ~/.config/xpra/xpra.conf matches its role's declared defaults
#
# guarantee:
#   - READ-ONLY

grove_provision_5_28_xpra_configure_verify() {
  if ! grove_provision_5_28_xpra_applies; then
    echo "   🌙 $(grove_provision_5_28_xpra_decline_reason) — no claim to prove"
    return 0
  fi

  local declared live="$HOME/.config/xpra/xpra.conf"
  declared="$(grove_provision_5_28_xpra_conf_declared)"
  if cmp -s "$declared" "$live"; then
    echo "   • $live matches the declared $(grove_provision_5_28_xpra_role) defaults ✔"
    return 0
  fi

  echo "   ✋ $live differs from the declared $(grove_provision_5_28_xpra_role) defaults, or is absent" >&2
  echo "      ⇒ an xpra run without browser.share's flags would use xpra's own defaults" >&2
  echo "      fix: rhx grove.provision --what 5.28.xpra --mode apply   # on this seat" >&2
  return 1
}
