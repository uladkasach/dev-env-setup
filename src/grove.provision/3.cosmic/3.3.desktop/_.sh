#!/usr/bin/env bash
######################################################################
# .what = COSMIC's shell layout — keybinds, the terminal action, the panel,
#         autotile, and the idle timers
#
# .five unlike settings in ONE bundle
#   - each writes a different file under `~/.config/cosmic/`
#   - together they are one claim: this desktop behaves as this repo declares
#   - every failure has one cause (the config dir) and one fix (re-apply)
#
# ⚠️ .the power keybinds are deliberately disabled
#   - COSMIC's PowerOff / Suspend / LogOut actions are rewritten to `true`
#   - those keys sit next to ones in daily use, and a stray press ends a session
#   - the deliberate route is `power.suspend`, which cannot be hit by accident
#
# 🛑 .LockScreen is EXEMPT from that disarm, and the exemption is load-bear
#   - a lock loses no work, and costs a password
#   - so the trigger that fires for the other three does not fire here
#   - (rule.require.exemptions-name-their-trigger)
#   - 📜 2026-09-03: it WAS disarmed, no `machine.lock` existed, idle timers are off
#   - ⇒ the laptop that holds the keyrack could not be locked by any means
#
# usage:
#   rhx grove.provision --what 3.3.desktop --mode apply
######################################################################

####################################################################
# the per-box preferences this bundle converges to (`src/grove.prefs.sh`)
#   - ONE mapper per preference, read by the upsert AND the verify
#   - a mapper exits non-zero where the box's marker is unusable; the reason
#     is already on stderr from `grove_pref_get`
####################################################################

# .what = the COSMIC action a bare super press is bound to
grove_provision_3_3_desktop_super_tap_action() {
  local pref
  pref="$(grove_pref_get desktop.super-tap)" || return 1
  case "$pref" in
    disable)            echo "Disable" ;;
    workspace-overview) echo "System(WorkspaceOverview)" ;;
    launcher)           echo "System(Launcher)" ;;
    *) echo "   💥 MalfunctionError: no COSMIC action mapped for desktop.super-tap=$pref" >&2; return 1 ;;
  esac
}

# .what = the `natural_scroll` value for every touchpad
grove_provision_3_3_desktop_natural_scroll() {
  local pref
  pref="$(grove_pref_get touchpad.scroll)" || return 1
  case "$pref" in
    natural)     echo "Some(true)" ;;
    traditional) echo "Some(false)" ;;
    *) echo "   💥 MalfunctionError: no natural_scroll value mapped for touchpad.scroll=$pref" >&2; return 1 ;;
  esac
}

grove_provision_3_3_desktop() {
  bundle.upgrade 3.3.desktop.configure.upsert
  bundle.upgrade 3.3.desktop.configure.verify
}
