#!/usr/bin/env bash
######################################################################
# .what = install sway and wayvnc from ubuntu's archive, with no recommends
#
# guarantee:
#   - idempotent: a box with both packages takes no root and makes no write
#   - declines off `cloud@*`, with its reason
#   - a seat with no root declines with the line its human runs
#   - starts naught: neither package ships a unit, and no step here launches one
#
# .security (checked 2026-12-19) — rule.forbid.unchecked-dependency-vulns
#   runs:   no maintainer step of note as root (sway removes one old conffile);
#           sway and wayvnc run as the seat's user, started by browser.share
#   age:    sway 1.9, wayvnc 0.7.2, wlroots 0.17.1, neatvnc 0.7.1 — noble's archive
#   holes:  neatvnc CVE-2024-42458 (auth bypass), fixed in ESM alone — contained by
#           the unix-socket-only rule; wlroots CVE-2026-121604 (xwayland read) —
#           unreachable with xwayland forbidden. osv.dev, `rhx vulns.search`: no
#           noble record for either; ubuntu's tracker has both (see `_.sh`)
######################################################################

grove_provision_5_29_wayvnc_provision_upsert() {
  if ! grove_provision_5_29_wayvnc_applies; then
    echo "   🌙 $(grove_provision_5_29_wayvnc_decline_reason) — declined"
    return 0
  fi

  local pkg absent=()
  while IFS= read -r pkg; do
    pkg_present "$pkg" || absent+=("$pkg")
  done < <(grove_provision_5_29_wayvnc_packages)

  if [[ ${#absent[@]} -eq 0 ]]; then
    echo "   • sway + wayvnc installed — no work"
    return 0
  fi

  bundle.root.owns "sway + wayvnc" "absent: ${absent[*]}" || return 0

  if ! pkg_apt apt-get install -y --no-install-recommends "${absent[@]}"; then
    echo "   💥 MalfunctionError: ${absent[*]} did not install" >&2
    echo "      read why: rhx apt.package.get --name ${absent[0]}" >&2
    return 1
  fi
  echo "   • ${absent[*]} installed (sway $(dpkg-query -W -f='${Version}' sway 2>/dev/null), wayvnc $(dpkg-query -W -f='${Version}' wayvnc 2>/dev/null))"
}
