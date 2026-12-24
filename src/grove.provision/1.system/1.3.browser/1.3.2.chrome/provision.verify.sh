#!/usr/bin/env bash
######################################################################
# .what = prove google-chrome-stable is installed from this bundle's pinned source,
#         with no other google source, no daily root job, and a sandbox that works
#
# guarantee:
#   - READ-ONLY, and needs no root
#   - names every absent fact at once; a ✋ marks the run failed, never stops it
#   - the launch probe is bounded at 60s, and writes only a temp profile it removes
######################################################################

grove_provision_1_3_2_chrome_provision_verify() {
  if ! grove_provision_1_3_2_chrome_applies; then
    echo "   🌙 $(grove_provision_1_3_2_chrome_decline_reason) — no claim to prove"
    return 0
  fi

  local failed=0 foreign version bin profile dom
  local fix="fix: rhx grove.provision --what 1.3.2.chrome --mode apply   # on the ground seat, which has sudo"

  # the source, and the pin
  if grove_provision_1_3_2_chrome_source_ok; then
    echo "   • apt source declared, signed by the pinned key ✔"
  else
    echo "   ✋ chrome's apt source or key is not as this bundle writes it" >&2
    echo "      want: $(grove_provision_1_3_2_chrome_srcdst) as rendered in 1.3.2.chrome/_.sh," >&2
    echo "        and $(grove_provision_1_3_2_chrome_keydst) with primary $(grove_provision_1_3_2_chrome_fpr)" >&2
    failed=1
  fi
  if grove_provision_1_3_2_chrome_pref_ok; then
    echo "   • $(grove_provision_1_3_2_chrome_prefdst) confines google's repo to google-chrome-stable ✔"
  else
    echo "   ✋ $(grove_provision_1_3_2_chrome_prefdst) differs from the declared pin, or is absent" >&2
    echo "      ⇒ google's repo could supply beta, canary, or google-chrome-repo" >&2
    failed=1
  fi

  # no source but this bundle's
  foreign="$(grove_provision_1_3_2_chrome_foreign_sources)"
  if [[ -z "$foreign" ]]; then
    echo "   • no google source but this bundle's ✔"
  else
    echo "   ✋ a google source beside this bundle's own:" >&2
    sed 's/^/      /' <<<"$foreign" >&2
    failed=1
  fi

  # the defaults and the exclude, and no daily root job on disk
  if grove_provision_1_3_2_chrome_defaults_ok; then
    echo "   • $(grove_provision_1_3_2_chrome_defaultsdst) stops chrome from a source of its own ✔"
  else
    echo "   ✋ $(grove_provision_1_3_2_chrome_defaultsdst) differs from the declared defaults, or is absent" >&2
    echo "      ⇒ the next chrome upgrade would add google-chrome.sources, unpinned by this bundle" >&2
    failed=1
  fi
  if grove_provision_1_3_2_chrome_exclude_ok; then
    echo "   • $(grove_provision_1_3_2_chrome_excludedst) excludes chrome's daily root job ✔"
  else
    echo "   ✋ $(grove_provision_1_3_2_chrome_excludedst) differs from the declared exclude, or is absent" >&2
    failed=1
  fi
  if [[ -e "$(grove_provision_1_3_2_chrome_cronfile)" || -L "$(grove_provision_1_3_2_chrome_cronfile)" ]]; then
    echo "   ✋ $(grove_provision_1_3_2_chrome_cronfile) is on disk — a daily root job" >&2
    failed=1
  else
    echo "   • no chrome cron job on disk ✔"
  fi

  # the package
  bin="$(grove_provision_1_3_2_chrome_bin)"
  if ! pkg_present google-chrome-stable; then
    echo "   ✋ google-chrome-stable is not installed" >&2
    echo "      $fix" >&2
    return 1
  fi
  version="$(timeout 30 "$bin" --version 2>/dev/null || true)"
  if [[ -z "$version" ]]; then
    echo "   ✋ $bin --version answered naught" >&2
    failed=1
  else
    echo "   • $version ✔"
  fi

  # the sandbox: a headless launch with chrome's own sandbox on, never --no-sandbox
  profile="$(mktemp -d)"
  dom="$(timeout 60 "$bin" --headless=new --user-data-dir="$profile" --no-first-run \
    --dump-dom 'data:text/html,<p>grove-chrome-ok</p>' 2>/dev/null || true)"
  rm -rf -- "$profile"
  if [[ "$dom" == *grove-chrome-ok* ]]; then
    echo "   • a headless launch renders a page with chrome's sandbox on ✔"
  else
    echo "   ✋ a headless launch with chrome's sandbox on rendered naught" >&2
    echo "      read why: $bin --headless=new --dump-dom about:blank" >&2
    failed=1
  fi

  [[ $failed -eq 0 ]] && return 0
  echo "      $fix" >&2
  return 1
}
