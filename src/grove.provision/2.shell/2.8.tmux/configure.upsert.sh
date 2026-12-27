#!/usr/bin/env bash
######################################################################
# .what = put this repo's tmux conf on the box, then install the plugins it names
# .why
#   - 🛑 the plugin install runs on an ISOLATED server (`-L`): tpm reads its list
#     from a server that LOADED the conf, and a grove's duct server is older
#   - the isolated socket cannot reach the duct, so `kill-server` is safe
#   - the conf IS sourced into every live server, since an option outlives the
#     line that asked for it
#   - ⚠️ the source is HALF the job — a live client needs a REATTACH
#   - ⚠️ every tmux call is BOUNDED, since a wedged server never replies
# .refs = gotcha.2-8-tmux.demo=plugin-root-and-two-readers, m4-m7
#
# guarantee:
#   - idempotent: one copy of one file, and no shadow conf beside it (m10)
#   - idempotent: the throwaway server is killed before it is created and again after
######################################################################

grove_provision_2_8_tmux_configure_upsert() {
  ####################################################################
  # 1. the conf
  ####################################################################
  local conf_src="$GROVE_SRC/grove.provision/2.shell/2.8.tmux/tmux.conf"

  if [[ ! -f "$conf_src" ]]; then
    echo "   ✋ the checkout has no tmux.conf at $conf_src" >&2
    echo "      ⇒ \$GROVE_SRC is this run's own checkout, so an absent file here" >&2
    echo "        means the checkout is incomplete rather than that the path is wrong" >&2
    return 1
  fi

  if ! cp "$conf_src" "$HOME/.tmux.conf"; then
    echo "   ✋ could not write ~/.tmux.conf" >&2
    echo "      ⇒ tmux keeps its PRIOR conf, so the plugin install below would" >&2
    echo "        fetch the OLD plugin list and report success" >&2
    return 1
  fi
  echo "   • tmux.conf declared (~/.tmux.conf)"

  # there can only be one: a conf tmux loads AFTER ours wins every option both
  # name. it is MOVED aside, never deleted — a human's edits stay readable (m10)
  local shadow stamp; stamp="$(date +%Y%m%d-%H%M%S)"
  while IFS= read -r shadow; do
    [[ -n "$shadow" ]] || continue
    if mv "$shadow" "$shadow.bak.$stamp"; then
      echo "   • shadow conf retired: $shadow → $shadow.bak.$stamp"
      echo "     ⇒ it loaded AFTER ~/.tmux.conf and overrode it; read it there if"
      echo "       a line in it was wanted, then move that line into this bundle"
    else
      echo "   ✋ could not move the shadow conf aside: $shadow" >&2
      echo "      ⇒ tmux loads it after ~/.tmux.conf, so every option it names" >&2
      echo "        still overrides the one this repo declares" >&2
      return 1
    fi
  done < <(grove_provision_2_8_tmux_shadow_confs)

  ####################################################################
  # 2. the plugins the conf names — see the .why above for the session dance
  ####################################################################
  local tpm_install="$HOME/.tmux/plugins/tpm/bin/install_plugins"

  if [[ ! -x "$tpm_install" ]]; then
    echo "   ✋ tpm's install_plugins is absent ($tpm_install)" >&2
    echo "      ⇒ the conf is on disk but its plugins cannot be fetched, so every" >&2
    echo "        tmux session prints a run-shell error and loads none of them" >&2
    echo "      fix: rhx grove.provision --what 2.8.tmux --mode apply" >&2
    echo "        (the provision phase above owns tpm)" >&2
    return 1
  fi

  # the install runs on an ISOLATED server, and the plugins are POLLED on disk —
  # `run-shell`'s exit reports the dispatch, never the clone (m5)
  local sock="grove_tpm"
  local plugin_dir="$HOME/.tmux/plugins"

  # which plugins does the conf name, other than tpm itself?
  local wanted=()
  local line name
  while read -r line; do
    name="${line##*/}"
    name="${name%\'}"
    name="${name%\"}"
    [[ -n "$name" && "$name" != "tpm" ]] && wanted+=("$name")
  done < <(grep -oE "@plugin +['\"][^'\"]+" "$HOME/.tmux.conf" | awk '{print $2}')

  # ⚠️ every tmux call below is BOUNDED — this first one cleans up a corpse from
  #    an interrupted run, the likeliest wedge (`rule.require.bounded-probes-in-verifies`)
  timeout -k 2 5 tmux -L "$sock" kill-server 2>/dev/null || true

  if ! timeout -k 5 15 tmux -L "$sock" -f "$HOME/.tmux.conf" new-session -d -s tpm_init 2>/dev/null; then
    echo "   ✋ could not start an isolated tmux server to install the plugins" >&2
    echo "      ⇒ tpm reads its plugin list from a server that has LOADED the conf," >&2
    echo "        so with no such server the install finds an empty list and" >&2
    echo "        reports success with no plugins fetched" >&2
    echo "      ⇒ a conf that does not parse is the usual cause: tmux refuses to" >&2
    echo "        start a server on a bad config" >&2
    echo "      read why: tmux -L $sock -f ~/.tmux.conf new-session -d -s tpm_init" >&2
    return 1
  fi

  # ⚠️ 30s bounds the DISPATCH; the poll below awaits the clones with its own 90s.
  # the plugin ROOT is ASKED after the dispatch, never assumed — tpm may pick
  # an XDG root, and sets the variable when it runs (m1)
  timeout -k 10 30 tmux -L "$sock" run-shell -t tpm_init "$tpm_install" 2>/dev/null || true

  local asked; asked="$(grove_provision_2_8_tmux_plugin_root "$sock")" && plugin_dir="$asked"

  # await the clones, then judge by what is ON DISK — see the ⚠️ above
  local waited=0 absent=()
  while [[ "$waited" -lt 90 ]]; do
    absent=()
    for name in "${wanted[@]}"; do
      [[ -d "$plugin_dir/$name" ]] || absent+=("$name")
    done
    [[ ${#absent[@]} -eq 0 ]] && break
    sleep 3
    waited=$(( waited + 3 ))
  done

  # tear the isolated server down either way — it holds no state worth a keep
  timeout -k 2 5 tmux -L "$sock" kill-server 2>/dev/null || true
  # 🛑 and its SOCKET. 📜 2026-10-25: the file outlived the server, so the source
  #    step below counted this bundle's own corpse as "a live server that would not
  #    load the conf" on every apply. removed only once no server answers on it
  local sock_path="${TMUX_TMPDIR:-/tmp}/tmux-$(id -u)/$sock"
  if [[ -S "$sock_path" ]] && ! timeout -k 2 5 tmux -L "$sock" list-sessions >/dev/null 2>&1; then
    rm -f "$sock_path"
  fi

  if [[ ${#absent[@]} -gt 0 ]]; then
    echo "   ✋ tpm did not land every plugin the conf names: ${absent[*]}" >&2
    echo "      ⇒ this is SILENT at runtime: tmux starts, the conf loads, and the" >&2
    echo "        plugin's keybinds and status segments are simply omitted with no" >&2
    echo "        error anywhere. the human finds it by a dead keypress" >&2
    echo "      ⇒ tmux-resurrect is what saves a session on prefix+ctrl-s and" >&2
    echo "        restores it on prefix+ctrl-r, so its absence makes both keys dead" >&2
    echo "      ⇒ waited ${waited}s for the clones under $plugin_dir; a slow" >&2
    echo "        network or a github reach that needs auth are the usual causes" >&2
    echo "      read why, on an isolated server so the duct is untouched:" >&2
    echo "        tmux -L $sock -f ~/.tmux.conf new-session -d -s tpm_init" >&2
    echo "        tmux -L $sock run-shell -t tpm_init $tpm_install" >&2
    echo "        tmux -L $sock capture-pane -p -t tpm_init" >&2
    return 1
  fi

  echo "   • tmux plugins installed (${wanted[*]})"

  # 🛑 load the conf into EVERY live server — a removed plugin's option outlives
  #    its line, and an un-sourced server still RUNS it (m7)
  # ⚠️ a FAILED socket is counted and named, never fatal — the verify grades it.
  #    an ABSENT server is a pass: the next one reads the file fresh
  grove_provision_2_8_tmux_tell_live

  echo "     ⚠️ a live CLIENT still needs a reattach: terminal-features (RGB,"
  echo "        extkeys, clipboard) are negotiated at attach, never at source"
}

# .what = load the conf into every live server, tell each the login shell, and say the verdict
# .why  = one act, apart from the plugin install, so a play drives each verdict line a human
#   reads (all told · some refused · none up) over stub servers, never a real tmux
# usage: grove_provision_2_8_tmux_tell_live      (reads the live sockets and the login record)
grove_provision_2_8_tmux_tell_live() {
  local live=() sourced=0 refused=() line name
  while read -r line; do
    [[ -n "$line" ]] && live+=("$line")
  done < <(grove_provision_2_8_tmux_live_sockets)

  # ⚠️ 30s, not 5s: a duct server with ~150 attached clients answers a
  #    `source-file` in well over 5s, so a 5s bound skipped the ONE server that
  #    matters and reported it as refused (measured 2026-10-20). a socket with no
  #    server refuses at connect, so the wider bound costs time only on a live
  #    server that is slow — which is exactly the one owed the wait
  # 🛑 a new pane execs the server's `default-shell`, which tmux took from its own $SHELL
  #    at server START — so a server born before the login shell changed (a grove's seat
  #    is made with bash, and zsh lands later) opens every pane in bash, with no zshrc
  #    and no starship. 📜 2026-11-20, a hetzner grove: every camper
  #    pane read `camper@host:~$`. so each live server is told the login record's shell
  local login_shell unshelled=() tell_rc told
  login_shell="$(grove_provision_2_8_tmux_login_shell)"
  for name in "${live[@]}"; do
    grove_provision_2_8_tmux_server_tell "$name" "$login_shell"; tell_rc=$?
    case "$tell_rc" in
      0) sourced=$(( sourced + 1 )) ;;
      # the conf loaded and the login shell was refused: each act names its own cause
      2) sourced=$(( sourced + 1 )); unshelled+=("$name") ;;
      *) refused+=("$name") ;;
    esac
  done
  # the claim is scoped to the servers that took the tell: a server that refused either act was never told
  told=$(( sourced - ${#unshelled[@]} ))
  if [[ -n "$login_shell" && ${#live[@]} -gt 0 && "$told" -gt 0 ]]; then
    if [[ "$told" -eq ${#live[@]} ]]; then
      echo "   • a new pane execs the login shell ($login_shell)"
    else
      echo "   • a new pane in the $told of ${#live[@]} servers that took the tell execs the login shell ($login_shell)"
    fi
  fi

  if [[ ${#live[@]} -eq 0 ]]; then
    echo "   • no tmux server up — the next one reads the conf fresh"
  else
    echo "   • conf sourced into $sourced of ${#live[@]} live tmux server(s)"
  fi

  if [[ ${#refused[@]} -gt 0 ]]; then
    echo "   🌙 ${#refused[@]} live server(s) would not load the conf: ${refused[*]}"
    echo "      ⇒ each keeps its PRIOR options — a REMOVED plugin's among them,"
    echo "        since an option outlives the line that asked for it"
    echo "      ⇒ a socket that outlived its server reads the same way here; the"
    echo "        bundle's verify is what tells the two apart"
    echo "      read why: tmux -L ${refused[0]} source-file ~/.tmux.conf"
  fi

  if [[ ${#unshelled[@]} -gt 0 ]]; then
    echo "   🌙 ${#unshelled[@]} live server(s) loaded the conf and refused the login shell: ${unshelled[*]}"
    echo "      ⇒ each opens a new pane in the shell it was born with"
    echo "      read why: tmux -L ${unshelled[0]} set-option -g default-shell $login_shell"
  fi
}

# .what = load the conf into one live server, then tell it the login shell a new pane execs
# .why one act per server, so the upsert's loop reads as a count and a play drives the act
#   alone. a closed stdin keeps tmux off the caller's socket list, and fails a prompt at once
# usage: grove_provision_2_8_tmux_server_tell <socket> <login shell, or empty>
# exit: 0 = both landed (or no login shell to tell) · 1 = the server refused the conf ·
#       2 = the conf loaded and the server refused the login shell
grove_provision_2_8_tmux_server_tell() {
  local name="$1" login_shell="$2"
  timeout -k 5 30 tmux -L "$name" source-file "$HOME/.tmux.conf" </dev/null 2>/dev/null || return 1
  [[ -z "$login_shell" ]] && return 0
  timeout -k 5 30 tmux -L "$name" set-option -g default-shell "$login_shell" </dev/null 2>/dev/null || return 2
}
