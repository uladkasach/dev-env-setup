#!/usr/bin/env bash
######################################################################
# .what = prove the ctrl+N tab rebind and the extension policy are declared,
#         prove `user.js` declares the prefs that matter, and report which of the
#         three policy extensions firefox has not installed yet
#
# .why
#   - it asserts only the prefs whose absence a human would misdiagnose as another
#     defect; a check per pref would be a second copy of the upsert, free to drift
#   - an absent extension is a 🌙: the policy file IS the declaration, and claim 0
#     diffs it ✋-hard; firefox installs a policy extension at its NEXT start, so
#     a box not yet restarted holds the policy and not the addon — a lag, never a
#     defect (rule.forbid.failhide cuts both ways)
#
# guarantee:
#   - READ-ONLY. it reads the systemconfig extension dir, profiles.ini, user.js,
#     extensions.json, and a COPY of two extensions' storage sqlite. it opens no
#     window, launches no sandbox, repairs no state
#
# exit:
#   0 = the tab rebind is declared AND user.js declares the three load-bear prefs.
#       extensions owed are NAMED
#   1 = the tab rebind is absent or half-declared, or user.js is absent, or a
#       load-bear pref is not declared in it
######################################################################

grove_provision_1_3_1_firefox_configure_verify() {
  local ff_root="$HOME/.var/app/org.mozilla.firefox/config/mozilla/firefox"
  local failed=0

  ####################################################################
  # 0. the ctrl+N tab rebind — checked FIRST, since it does not live in the profile
  # ⚠️ judged from the HOST files, never a sandbox launch: they ARE the declaration
  #   (rule.require.judge-declared-state-not-live-state, bounded-probes-in-verifies)
  # ⚠️ `cmp`, never grep: the files are COPIED, so a stale copy passes a grep
  ####################################################################
  local ext_dir="$HOME/.local/share/flatpak/extension/org.mozilla.firefox.systemconfig/x86_64/stable"
  local ff_assets="$GROVE_SRC/grove.provision/1.system/1.3.browser/1.3.1.firefox/firefox"
  local pair
  for pair in \
    "autoconfig.js:$ext_dir/defaults/pref/autoconfig.js" \
    "policies.json:$ext_dir/policies/policies.json"
  do
    local name="${pair%%:*}"
    local dst="${pair#*:}"
    local src="$ff_assets/$name"

    if [[ ! -f "$dst" ]]; then
      echo "   ✋ $name is absent from $dst" >&2
      echo "      ⇒ without it firefox keeps a default the terminal contradicts —" >&2
      echo "        alt+N tabs —" >&2
      echo "        or, for policies.json, never installs the three extensions" >&2
      echo "      fix: rhx grove.provision --what 1.3.browser --mode apply" >&2
      failed=$(( failed + 1 ))
    elif [[ ! -f "$src" ]]; then
      echo "   🌙 $name is installed, but this checkout holds no $src"
    elif cmp -s "$src" "$dst"; then
      echo "   • $name matches this checkout ✔"
    else
      echo "   ✋ the installed $name DIFFERS from this checkout" >&2
      echo "      read the drift: diff $src $dst" >&2
      echo "      ⇒ firefox loads the STALE copy, so what is live is whichever" >&2
      echo "        copy an older revision declared" >&2
      echo "      fix: rhx grove.provision --what 1.3.browser --mode apply" >&2
      failed=$(( failed + 1 ))
    fi
  done

  # firefox.cfg is RENDERED with the box's close-tab preference, so it is
  # compared against the same renderer the upsert wrote it from
  local close_tab_pref ff_cfg_rendered
  close_tab_pref="$(grove_pref_get firefox.close-tab)" || return 1
  ff_cfg_rendered="$(grove_provision_1_3_1_firefox_cfg_render)" || return 1
  if [[ ! -f "$ext_dir/firefox.cfg" ]]; then
    echo "   ✋ firefox.cfg is absent from $ext_dir" >&2
    echo "      ⇒ firefox keeps alt+N tabs and its own close-tab keys" >&2
    echo "      fix: rhx grove.provision --what 1.3.browser --mode apply" >&2
    failed=$(( failed + 1 ))
  elif cmp -s <(printf '%s\n' "$ff_cfg_rendered") "$ext_dir/firefox.cfg"; then
    echo "   • firefox.cfg matches this checkout, close-tab $close_tab_pref ✔"
  else
    echo "   ✋ the installed firefox.cfg DIFFERS from this checkout + close-tab $close_tab_pref" >&2
    echo "      ⇒ firefox loads the STALE copy, or one rendered for another close-tab choice" >&2
    echo "      fix: rhx grove.provision --what 1.3.browser --mode apply" >&2
    failed=$(( failed + 1 ))
  fi

  # the ctrl+w delete-word gtk.css is present exactly when close-tab frees ctrl+w
  # — see configure.upsert 0b
  local gtk_css="$HOME/.var/app/org.mozilla.firefox/config/gtk-3.0/gtk.css"
  if grove_provision_1_3_1_firefox_gtk_css_wanted; then
    if cmp -s "$ff_assets/gtk.css" "$gtk_css"; then
      echo "   • gtk.css matches this checkout — ctrl+w deletes a word ✔"
    else
      echo "   ✋ firefox's gtk.css is absent or differs from this checkout" >&2
      echo "      ⇒ ctrl+w in a text field does naught, rather than delete a word" >&2
      echo "      fix: rhx grove.provision --what 1.3.browser --mode apply" >&2
      failed=$(( failed + 1 ))
    fi
  elif [[ -e "$gtk_css" ]]; then
    echo "   ✋ a stale ctrl+w delete-word gtk.css remains at $gtk_css" >&2
    echo "      fix: rhx grove.provision --what 1.3.browser --mode apply" >&2
    failed=$(( failed + 1 ))
  else
    echo "   • no ctrl+w delete-word gtk.css — ctrl+w closes the tab ✔"
  fi

  echo "   🌙 unverified — whether a LIVE firefox has read them. autoconfig is"
  echo "      read once at start, so a full quit is what makes the rebind take"

  # 0a'. keyhop — the signed package the policy pins, `cmp`ed as copied
  local keyhop_name keyhop_why keyhop_rc keyhop_err
  keyhop_err="$(mktemp)" || return 1
  keyhop_name="$(grove_provision_1_3_1_firefox_keyhop_package "$ff_assets" 2>"$keyhop_err")"; keyhop_rc=$?
  keyhop_why="$(<"$keyhop_err")"; rm -f "$keyhop_err"
  if [[ "$keyhop_rc" -eq 3 ]]; then
    echo "   🌙 keyhop is not signed yet — no package to ship. fix: rhx firefox.addon.sign --mode apply"
  elif [[ "$keyhop_rc" -ne 0 ]]; then
    echo "   ✋ the keyhop package and its policy pin disagree: $keyhop_why" >&2
    echo "      fix: rhx firefox.addon.sign --mode apply" >&2
    failed=$(( failed + 1 ))
  elif cmp -s "$ff_assets/keyhop.signed/$keyhop_name" "$ext_dir/keyhop/$keyhop_name"; then
    echo "   • keyhop $keyhop_name matches this checkout ✔"
  else
    echo "   ✋ keyhop $keyhop_name is absent from $ext_dir/keyhop, or stale" >&2
    echo "      ⇒ the policy points firefox at a package it cannot find" >&2
    echo "      fix: rhx grove.provision --what 1.3.1.firefox --mode apply" >&2
    failed=$(( failed + 1 ))
  fi

  # 0c. the fleet board grant — read from the override file, the declaration itself
  local overrides="$HOME/.local/share/flatpak/overrides/org.mozilla.firefox"
  if grep -qF '~/.rhachet/fleet:ro' "$overrides" 2>/dev/null; then
    echo "   • firefox may read the fleet board (~/.rhachet/fleet:ro) ✔"
  else
    echo "   ✋ firefox holds no read grant on ~/.rhachet/fleet" >&2
    echo "      ⇒ the fleet board's file:// url reads as absent inside the sandbox" >&2
    echo "      fix: rhx grove.provision --what 1.3.1.firefox --mode apply" >&2
    failed=$(( failed + 1 ))
  fi

  # 0d. the visuals grant — laptop only, read from the override file
  if [[ "$GROVE_ENV_SERVER" == "local@unix" ]]; then
    if grep -qF '~/.rhachet/visuals:ro' "$overrides" 2>/dev/null; then
      echo "   • firefox may read shown visuals (~/.rhachet/visuals:ro) ✔"
    else
      echo "   ✋ firefox has no read grant on ~/.rhachet/visuals" >&2
      echo "      ⇒ firefox.show opens a tab that reads as file-not-found" >&2
      echo "      fix: rhx grove.provision --what 1.3.1.firefox --mode apply" >&2
      failed=$(( failed + 1 ))
    fi
    if cmp -s "$ff_assets/show.sh" "$HOME/.bash_aliases.firefox.sh"; then
      echo "   • firefox.show matches this checkout ✔"
    else
      echo "   ✋ ~/.bash_aliases.firefox.sh is absent or stale" >&2
      echo "      ⇒ firefox.show is absent from the shell, or runs an older copy" >&2
      echo "      fix: rhx grove.provision --what 1.3.1.firefox --mode apply" >&2
      failed=$(( failed + 1 ))
    fi
  fi

  ####################################################################
  # 1. the profile must exist before its contents can be checked at all
  ####################################################################
  local profile_dir
  profile_dir="$(grove_provision_1_3_1_firefox_profile_dir)"
  if [[ -z "$profile_dir" ]]; then
    # 🛑 "yet" is true on one box only: off `local@unix` no hand can launch the
    #   GUI that births a profile, so "open firefox once" would be owed forever
    #   (rule.require.one-command-provision; the upsert twin carries the same gate)
    if [[ "$GROVE_ENV_SERVER" != "local@unix" ]]; then
      echo "   🌙 no profile here, and none is owed — so its prefs and extensions"
      echo "      are not observable and are not absent. a profile is born of a GUI"
      echo "      launch, and this box has no display and no hand to launch one"
      echo "      ⇒ claim 0 above is the part of this bundle that DOES converge"
      echo "        here, and it stands on its own verdict"
    else
      echo "   🌙 unverified — firefox has no profile yet, so neither its prefs nor"
      echo "      its extensions can be observed. a profile is created at first launch"
      echo "      fix: open firefox once, then re-drive --what 1.3.browser"
    fi
    # ⚠️ the early return must still carry claim 0's verdict
    #   - the rebind lives OUTSIDE the profile, so a never-started firefox is silent about it
    #   - ⇒ a flat `return 0` here would swallow a real failure (rule.forbid.failhide)
    [[ "$failed" -eq 0 ]] || return 1
    return 0
  fi

  local profile="$ff_root/$profile_dir"
  local prefs="$profile/user.js"

  ####################################################################
  # 2. user.js exists — and it is user.js, not prefs.js
  ####################################################################
  if [[ ! -f "$prefs" ]]; then
    echo "   ✋ no user.js at $prefs" >&2
    echo "      ⇒ a value in prefs.js would be REWRITTEN by firefox on its next" >&2
    echo "        clean exit, so user.js is the only place a declaration holds" >&2
    echo "      fix: rhx grove.provision --what 1.3.browser --mode apply" >&2
    return 1
  fi
  echo "   • user.js present ✔"

  ####################################################################
  # 3. the three prefs whose absence costs what a human would misdiagnose
  ####################################################################
  if grep -q 'user_pref("signon.rememberSignons", false)' "$prefs"; then
    echo "   • password save is declared off ✔"
  else
    echo "   ✋ signon.rememberSignons is NOT declared false" >&2
    echo "      ⇒ firefox will offer to save passwords, so a credential lands in" >&2
    echo "        the browser store instead of 1password" >&2
    failed=$(( failed + 1 ))
  fi

  if grep -q 'user_pref("widget.gtk.native-emoji-dialog", false)' "$prefs"; then
    echo "   • the gtk emoji picker is declared off ✔"
  else
    echo "   ✋ widget.gtk.native-emoji-dialog is NOT declared false" >&2
    echo "      ⇒ ctrl+. opens the gtk emoji picker and 1password's shortcut never" >&2
    echo "        fires — which reads as a broken 1password, not a firefox pref" >&2
    failed=$(( failed + 1 ))
  fi

  if grep -q 'user_pref("browser.newtabpage.activity-stream.showSponsored", false)' "$prefs"; then
    echo "   • sponsored new-tab content is declared off ✔"
  else
    echo "   ✋ ...activity-stream.showSponsored is NOT declared false" >&2
    failed=$(( failed + 1 ))
  fi

  # .why = this one is off by default on LINUX only (win/mac ship it on), so its
  #        absence is invisible to anyone who reads mozilla's docs and assumes
  #        the documented default. measured 2026-09-06: 39 content processes at
  #        8.9G on a box that never dropped below the trip threshold.
  if grep -q 'user_pref("browser.tabs.unloadOnLowMemory", true)' "$prefs"; then
    echo "   • inactive-tab unload is declared on ✔"
  else
    echo "   ✋ browser.tabs.unloadOnLowMemory is NOT declared true" >&2
    echo "      ⇒ firefox holds every tab it ever opened; on a box under memory" >&2
    echo "        pressure that reads as a slow MACHINE, never as a browser pref" >&2
    failed=$(( failed + 1 ))
  fi

  # .why = the pref above is inert without this one. the default trips at 5% of
  #        total, which on a 31G box is 1.5G — the machine is already deep in
  #        swap by then, so the unload fires after the harm it exists to prevent.
  if grep -q 'user_pref("browser.low_commit_space_threshold_mb", 3072)' "$prefs"; then
    echo "   • the unload threshold is raised to 3G ✔"
  else
    echo "   ✋ browser.low_commit_space_threshold_mb is NOT declared 3072" >&2
    echo "      ⇒ the unload above still trips, but only at the default 200MB —" >&2
    echo "        far past the point this box starts to thrash" >&2
    failed=$(( failed + 1 ))
  fi

  ####################################################################
  # 3b. 1password's options, read from its storage.local (read-only plan)
  #   - drift while firefox is live is OWED a quit, not a defect: the upsert
  #     declines to write under a live extension, so a ✋ there would cry wolf
  #   - drift with firefox quit IS a defect: the apply could have written it
  ####################################################################
  local op_out op_code
  op_out="$(grove_provision_1_3_1_firefox_onepassword_options "$profile" plan 2>&1)"
  op_code=$?
  if [[ "$op_code" -eq 0 ]]; then
    echo "   • 1password options hold: inline fill + save offer on, universal sign in off ✔"
  elif [[ "$op_code" -eq 5 ]]; then
    echo "   🌙 1password has no storage here yet — its options are not observable"
  elif [[ "$op_code" -eq 3 || "$op_code" -eq 4 ]] && pgrep -f '/app/lib/firefox/firefox' >/dev/null; then
    echo "   🌙 1password options owed — firefox is live, so the write waits for a quit"
    echo "$op_out" | sed 's/^/      /'
    echo "      fix: quit firefox (☰ → Quit), then rhx grove.provision --what 1.3.1.firefox --mode apply"
  else
    echo "   ✋ 1password options drift from the declaration" >&2
    echo "$op_out" | sed 's/^/      /' >&2
    echo "      fix: rhx grove.provision --what 1.3.1.firefox --mode apply" >&2
    failed=$(( failed + 1 ))
  fi

  ####################################################################
  # 4. the extensions — named when not yet installed, never failed
  ####################################################################
  local addons="$profile/extensions.json" owed=()
  local name declared=('1password' 'firefox color' 'vimium')
  # keyhop is declared only once a signed package ships (0a' above)
  [[ "$keyhop_rc" -eq 0 ]] && declared+=('keyhop@dev-env-setup')
  for name in "${declared[@]}"; do
    if [[ -f "$addons" ]] && grep -qiF "$name" "$addons"; then continue; fi
    owed+=("$name")
  done

  if [[ ${#owed[@]} -eq 0 ]]; then
    echo "   • all ${#declared[@]} declared extensions are installed ✔"
  else
    echo "   🌙 ${#owed[@]} extension(s) not installed yet: ${owed[*]}"
    echo "      the policy above declares them; firefox installs them at its next"
    echo "      start. fix: fully quit firefox and open it again"
  fi

  ####################################################################
  # 4b. the theme hand step — READ from firefox color's own storage
  #
  # .why a 🌙 and never a ✋ — no command can perform it, so a failure
  #   would fire on every run until a human clicked; the step is NAMED
  #   until it is done, then reported ✔
  ####################################################################
  if [[ "$GROVE_ENV_SERVER" == "local@unix" ]]; then
    local state
    state="$(grove_provision_1_3_1_firefox_theme_state)"
    case "$state" in
      done) echo "   • the desert palette is applied ✔" ;;
      owed) echo "   🌙 owed — the desert palette is not applied yet. the apply prints the one click that does it" ;;
      *)    echo "   🌙 unverified — whether the desert palette is applied: ${state#unknown: }" ;;
    esac
  fi

  ####################################################################
  # 5. whether firefox has RE-READ user.js — not observable from here
  ####################################################################
  echo "   🌙 unverified — whether a live firefox has re-read user.js needs that"
  echo "      browser's own view of its prefs (about:config). it re-reads at every"
  echo "      start, so a restart is what makes the above take"

  [[ "$failed" -eq 0 ]] || return 1
}
