#!/usr/bin/env bash
######################################################################
# .what = point terraform at one shared provider cache, via ~/.terraformrc
#
# guarantee:
#   - idempotent: an extant `plugin_cache_dir` line is kept as is, whatever its value
#   - it appends one line; it never rewrites ~/.terraformrc, which may carry credentials
#   - ~/.terraformrc ends at mode 0600: a fresh one starts there, an extant one is tightened
#   - it creates the cache dir, since terraform refuses a cache dir that is absent
######################################################################

grove_provision_5_7_terraform_configure_upsert() {
  local rc cache declared
  rc="$(grove_provision_5_7_terraform_rc)"
  cache="$(grove_provision_5_7_terraform_cache_dir)"
  declared="$(grove_provision_5_7_terraform_rc_cache_dir)"

  # keep a human's own choice of cache dir; only fill the gap
  if [[ -z "$declared" ]]; then
    # a fresh rc starts owner-only: a human may later add a credentials block to it
    if [[ ! -e "$rc" ]] && ! install -m 0600 /dev/null "$rc"; then
      echo "   ✋ ConstraintError: could not create $rc" >&2
      return 1
    fi
    # a blank line parts it from a human's blocks; an absent or empty file needs none
    [[ -s "$rc" ]] && echo >>"$rc"
    printf '# the shared provider cache, set by dev-env-setup 5.7.terraform\nplugin_cache_dir = "%s"\n' "$cache" >>"$rc"
    echo "   • ~/.terraformrc now names the shared provider cache → $cache"
    declared="$cache"
  fi

  # owner-only, whoever created it: a credentials block in it must not be world-readable
  if [[ -e "$rc" ]] && [[ "$(stat -c '%a' "$rc")" != 600 ]]; then
    if ! chmod 0600 "$rc"; then
      echo "   ✋ ConstraintError: could not set $rc to mode 0600" >&2
      return 1
    fi
    echo "   • ~/.terraformrc set to mode 0600 — it may carry credentials"
  fi

  if ! mkdir -p "$declared"; then
    echo "   ✋ ConstraintError: could not create the provider cache dir $declared" >&2
    echo "      ⇒ terraform refuses a plugin_cache_dir that is absent, so every init would fail" >&2
    return 1
  fi
  echo "   • provider cache dir present → $declared"
}
