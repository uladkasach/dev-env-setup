#!/usr/bin/env bash
# .what = write this role's xpra defaults to ~/.config/xpra/xpra.conf
# .why  = defense in depth beneath the flags browser.share passes; a per-seat
#   file in $HOME, so every seat writes its own and none needs root
#
# guarantee:
#   - idempotent: a byte-equal file is a [KEEP]
#   - declines where 5.28.xpra plays no role

grove_provision_5_28_xpra_configure_upsert() {
  if ! grove_provision_5_28_xpra_applies; then
    echo "   🌙 $(grove_provision_5_28_xpra_decline_reason) — no seat config owed"
    return 0
  fi

  local declared live="$HOME/.config/xpra/xpra.conf"
  declared="$(grove_provision_5_28_xpra_conf_declared)"
  [[ -r "$declared" ]] || { echo "   ✋ the declared config is absent at $declared" >&2; return 1; }

  if cmp -s "$declared" "$live"; then
    echo "   • $live current ✔"
    return 0
  fi

  install -D -m 0600 "$declared" "$live" || { echo "   ✋ could not write $live" >&2; return 1; }
  echo "   • xpra $(grove_provision_5_28_xpra_role) defaults written to $live"
}
