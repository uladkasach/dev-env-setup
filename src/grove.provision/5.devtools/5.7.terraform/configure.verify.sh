#!/usr/bin/env bash
######################################################################
# .what = prove terraform shares one provider cache: ~/.terraformrc names a
#         plugin_cache_dir, that dir is present, and the rc is owner-only
#
# guarantee:
#   - READ-ONLY
######################################################################

grove_provision_5_7_terraform_configure_verify() {
  local declared
  declared="$(grove_provision_5_7_terraform_rc_cache_dir)"

  if [[ -z "$declared" ]]; then
    echo "   ✋ ConstraintError: ~/.terraformrc names no plugin_cache_dir" >&2
    echo "      ⇒ each terraform init downloads every provider into its own .terraform/, ~1G per stack" >&2
    echo "      fix: rhx grove.provision --what 5.7.terraform --mode apply" >&2
    return 1
  fi

  if [[ ! -d "$declared" ]]; then
    echo "   ✋ ConstraintError: plugin_cache_dir $declared is absent" >&2
    echo "      ⇒ terraform refuses an absent cache dir, so every init fails" >&2
    echo "      fix: rhx grove.provision --what 5.7.terraform --mode apply" >&2
    return 1
  fi

  echo "   • terraform shares one provider cache → $declared ✔"

  # the rc may carry a credentials block, so no one but its owner reads it
  local rc mode
  rc="$(grove_provision_5_7_terraform_rc)"
  mode="$(stat -c '%a' "$rc" 2>/dev/null || true)"
  if [[ "$mode" != 600 ]]; then
    echo "   ✋ ConstraintError: ~/.terraformrc is mode ${mode:-unreadable}, not 600" >&2
    echo "      ⇒ a credentials block in it would be readable by other users of this box" >&2
    echo "      fix: rhx grove.provision --what 5.7.terraform --mode apply" >&2
    return 1
  fi
  echo "   • ~/.terraformrc is owner-only (600) ✔"
}
