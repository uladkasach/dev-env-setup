#!/usr/bin/env bash
######################################################################
# .what = write the five testbound artifacts for this seat's election, reload the
#         user manager, and name each jest run already in flight that this apply
#         cannot reach
#
# .why the skip gate reads CONTENT, never presence — a stale artifact is drift
#
# guarantee:
#   - idempotent: every artifact re-declared from one renderer
#   - no sudo: a user slice, files under $HOME, and this seat's own runs
#   - it moves no live process: env reaches a process only at its start
#   - an opt-out converges the preload to an inert stub; it never deletes a file
#     a live shell names, and never deletes the marker
######################################################################

grove_provision_1_6_8_testbound_provision_upsert() {
  local share_dir unit_dir zshenv_file
  share_dir="$(grove_provision_1_6_8_testbound_share_dir)"
  unit_dir="$(grove_provision_1_6_8_testbound_unit_dir)"
  zshenv_file="$(grove_provision_1_6_8_testbound_zshenv_file)"

  # the asset rides in `src/`, so an absence is this checkout's defect, not the caller's
  if [[ ! -f "$(grove_provision_1_6_8_testbound_bundle_dir)/testbound.preload.cjs" ]]; then
    echo "   💥 MalfunctionError: this checkout lacks $(grove_provision_1_6_8_testbound_bundle_dir)/testbound.preload.cjs" >&2
    echo "      ⇒ the preload is a tracked asset, so the checkout is incomplete" >&2
    echo "      fix: git checkout -- src/grove.provision/1.system/1.6.procs/1.6.8.testbound/" >&2
    return 1
  fi

  # the cpu count feeds every renderer; a bad read writes naught
  grove_provision_1_6_8_testbound_cpu_count > /dev/null || return 1

  # every node on the box loads the preload, so one that no node can parse would stop
  #   every node start; it is checked before any file lands, and a refusal writes naught
  # the text is rendered apart from the check, so a renderer fault reads as itself and
  #   an empty text from a failed renderer is never the text node is asked to parse
  local preload_text parse_said parse_rc=0
  preload_text="$(grove_provision_1_6_8_testbound_preload_text)" || {
    echo "   💥 MalfunctionError: the preload renderer failed, so naught was written" >&2
    echo "      ⇒ the error above it names the cause" >&2
    return 1
  }
  parse_said="$(printf '%s\n' "$preload_text" | grove_provision_1_6_8_testbound_preload_parses)" || parse_rc=$?
  if [[ "$parse_rc" -eq 1 ]]; then
    echo "   💥 MalfunctionError: node cannot parse the preload this checkout renders" >&2
    echo "      ⇒ every node on the box loads it, so it would stop every node start; naught was written" >&2
    echo "      ⇒ node said" >&2
    echo "$parse_said" | sed 's/^/         /' >&2
    echo "      fix: repair $(grove_provision_1_6_8_testbound_bundle_dir)/testbound.preload.cjs, then apply again" >&2
    return 1
  fi
  if [[ "$parse_rc" -eq 3 ]]; then
    echo "   💥 MalfunctionError: the preload's parse could not be read, so naught was written" >&2
    echo "      ⇒ the check never reached a verdict; the preload text may be sound" >&2
    echo "      ⇒ the check said" >&2
    echo "$parse_said" | sed 's/^/         /' >&2
    if [[ "$parse_said" == "mktemp failed"* || "$parse_said" == "the write to "* ]]; then
      echo "      read why: rhx globsafe --pattern '${TMPDIR:-/tmp}/*' --long" >&2
    else
      echo "      read why: node --check $(grove_provision_1_6_8_testbound_bundle_dir)/testbound.preload.cjs" >&2
    fi
    echo "      fix: clear what the read names, then rhx grove.provision --what 1.6.8.testbound --mode apply" >&2
    return 1
  fi
  if [[ "$parse_rc" -eq 2 ]]; then
    echo "   🌙 no node is on this box yet, so the preload's parse is unchecked; no node can load it until one lands"
  fi

  # the election, said first, so the operator reads which one this apply converges to
  if [[ "$(grove_provision_1_6_8_testbound_optout_state)" == "out" ]]; then
    echo "   🌙 testbound: this seat opted out ($GROVE_TESTBOUND_OPTOUT); the preload converges to an inert stub"
  fi

  if grove_provision_1_6_8_testbound_is_converged; then
    echo "   • every testbound artifact matches this checkout and this seat's election ✔"
    return 0
  fi

  # the slots, the shim, and the zshenv file land before the preload, so a reader
  # that finds the preload always finds the table it reads, and a shell never names a half
  # ⚠️ every write lands whole, by rename: every node on the box loads the preload
  #    and the shim, so a node that started mid-write would read a half file and die
  grove_provision_1_6_8_testbound_dir_set path="$unit_dir" || return 1
  grove_provision_1_6_8_testbound_dir_set path="$share_dir/bin" || return 1
  grove_provision_1_6_8_testbound_dir_set path="${zshenv_file%/*}" || return 1

  grove_provision_1_6_8_testbound_file_set \
    render=grove_provision_1_6_8_testbound_slice_text target="$unit_dir/test.slice" mode=644 || return 1
  echo "   • test.slice set: CPUQuota=$(grove_provision_1_6_8_testbound_cpu_quota) · MemoryHigh=$GROVE_TESTBOUND_MEMORY_HIGH · MemoryMax=$GROVE_TESTBOUND_MEMORY_MAX ✔"

  # reload before the preload lands — a run that finds the preload must find a capped
  #   slice, never the implicit one a stale manager still names
  if ! grove_provision_1_6_8_testbound_is_slice_loaded; then
    grove_provision_1_6_8_testbound_systemctl_user daemon-reload || {
      echo "   💥 MalfunctionError: systemctl --user daemon-reload failed or did not answer in 10s" >&2
      echo "      ⇒ the user manager did not load test.slice, so a jest run cannot enter it" >&2
      echo "      read why: rhx machine.journal.read --scope system --unit user@$(id -u).service --since today" >&2
      echo "      fix: the manager's revive is box-wide, so the box's root seat (on a camp grove, ground) runs:" >&2
      echo "             sudo -v && rhx grove.provision --what 1.6.5.usermanager --mode apply" >&2
      return 1
    }
    echo "   • the user manager reloaded test.slice from $unit_dir/test.slice ✔"
  fi

  grove_provision_1_6_8_testbound_file_set \
    render=grove_provision_1_6_8_testbound_slots_text target="$share_dir/testbound.slots" mode=644 || return 1
  echo "   • slots set from the top $GROVE_TESTBOUND_CORES_TOTAL of $(grove_provision_1_6_8_testbound_cpu_count) cores: $(grove_provision_1_6_8_testbound_slots_says) ✔"

  grove_provision_1_6_8_testbound_file_set \
    render=grove_provision_1_6_8_testbound_shim_text target="$share_dir/bin/node" mode=755 || return 1
  echo "   • the node shim written to $share_dir/bin/node ✔"

  grove_provision_1_6_8_testbound_file_set \
    render=grove_provision_1_6_8_testbound_zshenv_text target="$zshenv_file" mode=644 || return 1
  echo "   • the zshenv.d file written to $zshenv_file ✔"

  grove_provision_1_6_8_testbound_file_set \
    render=grove_provision_1_6_8_testbound_preload_text target="$share_dir/testbound.preload.cjs" mode=644 || return 1
  if [[ "$(grove_provision_1_6_8_testbound_optout_state)" == "out" ]]; then
    echo "   • testbound.preload.cjs written as the inert stub ✔"
  else
    echo "   • testbound.preload.cjs written ✔"
  fi

  grove_provision_1_6_8_testbound_inflight_says
}

# .what = does every artifact match its renderer, for this seat's election?
grove_provision_1_6_8_testbound_is_converged() {
  local share_dir unit_dir
  share_dir="$(grove_provision_1_6_8_testbound_share_dir)"
  unit_dir="$(grove_provision_1_6_8_testbound_unit_dir)"
  grove_provision_1_6_8_testbound_slice_text | cmp -s - "$unit_dir/test.slice" || return 1
  grove_provision_1_6_8_testbound_is_slice_loaded || return 1
  grove_provision_1_6_8_testbound_slots_text | cmp -s - "$share_dir/testbound.slots" || return 1
  grove_provision_1_6_8_testbound_shim_text | cmp -s - "$share_dir/bin/node" || return 1
  [[ -x "$share_dir/bin/node" ]] || return 1
  grove_provision_1_6_8_testbound_zshenv_text | cmp -s - "$(grove_provision_1_6_8_testbound_zshenv_file)" || return 1
  grove_provision_1_6_8_testbound_preload_text | cmp -s - "$share_dir/testbound.preload.cjs" || return 1
}

# .what = does node parse the preload text on stdin? prints what it read on a fault
# .why  = rc 0 parses · rc 1 node read a syntax fault · rc 2 no node on this box yet ·
#   rc 3 no verdict was read: the temp write failed, or node --check itself failed or
#   ran past 30s. a verdict is claimed only where node said `SyntaxError`
# .note = the node past the shim, with no NODE_OPTIONS: the check must never load the
#   installed preload, which may be the very file that fails
grove_provision_1_6_8_testbound_preload_parses() {
  local shim_dir path_free node_bin temp check_said check_rc=0
  shim_dir="$(grove_provision_1_6_8_testbound_share_dir)/bin"
  path_free="$(tr ':' '\n' <<<"$PATH" | awk -v s="$shim_dir" '$0 != s' | paste -sd:)"
  node_bin="$(PATH="$path_free" command -v node)" || { cat > /dev/null; return 2; }
  temp="$(mktemp --suffix=.cjs 2>&1)" || { cat > /dev/null; printf 'mktemp failed: %s\n' "$temp"; return 3; }
  cat > "$temp" || { rm -f "$temp"; printf 'the write to %s failed\n' "$temp"; return 3; }
  check_said="$(env -u NODE_OPTIONS timeout -k 2 30 "$node_bin" --check "$temp" < /dev/null 2>&1)" || check_rc=$?
  rm -f "$temp"
  [[ "$check_rc" -eq 0 ]] && return 0
  printf '%s\n' "$check_said"
  [[ "$check_rc" -eq 1 && "$check_said" == *SyntaxError* ]] && return 1
  printf 'node --check exited %s\n' "$check_rc"
  return 3
}

# .what = a dir, present; named args: path=<dir>
grove_provision_1_6_8_testbound_dir_set() {
  local path="" arg
  for arg in "$@"; do
    case "$arg" in
      path=*) path="${arg#path=}" ;;
      *) echo "   💥 MalfunctionError: dir_set takes path=, not '$arg'" >&2; return 1 ;;
    esac
  done
  mkdir -p "$path" 2>/dev/null && return 0
  echo "   💥 MalfunctionError: could not make the dir $path" >&2
  echo "      ⇒ a parent is absent, unwritable, or the disk is full" >&2
  echo "      read why: rhx globsafe --pattern '${path%/*}/*' --long" >&2
  return 1
}

# .what = write a renderer's output to a file whole: the renderer into a temp beside
#         it, its status checked, its mode set, then a rename;
#         named args: render=<function> target=<file> mode=<octal>
# .why  = a rename within one dir is atomic, so a reader sees the old bytes or the new,
#   never a half. the renderer runs here, not upstream of a pipe: a pipe's status lands
#   only after the rename, so a renderer that failed mid-stream would land its half
grove_provision_1_6_8_testbound_file_set() {
  local render="" target="" mode="" temp="" render_rc=0 arg
  for arg in "$@"; do
    case "$arg" in
      render=*) render="${arg#render=}" ;;
      target=*) target="${arg#target=}" ;;
      mode=*) mode="${arg#mode=}" ;;
      *) echo "   💥 MalfunctionError: file_set takes render=, target= and mode=, not '$arg'" >&2; return 1 ;;
    esac
  done
  [[ -n "$render" && -n "$target" && -n "$mode" ]] || {
    echo "   💥 MalfunctionError: file_set needs render=, target= and mode=" >&2
    return 1
  }
  temp="$(mktemp "${target}.XXXXXX" 2>/dev/null)" || temp=""
  if [[ -n "$temp" ]]; then
    "$render" > "$temp" || render_rc=$?
    if [[ "$render_rc" -ne 0 ]]; then
      rm -f "$temp"
      echo "   💥 MalfunctionError: $render failed (rc $render_rc), so $target was left as it was" >&2
      echo "      ⇒ a half text never lands; the error above it names the cause" >&2
      return 1
    fi
    chmod "$mode" "$temp" && mv -f "$temp" "$target" && return 0
    rm -f "$temp"
  fi
  echo "   💥 MalfunctionError: could not write $target" >&2
  echo "      ⇒ the dir is unwritable, or the disk is full" >&2
  echo "      read why: rhx globsafe --pattern '${target%/*}/*' --long" >&2
  return 1
}

# .what = name each jest run of this seat that began outside test.slice
# .why  = env reaches a process only at its start, so these stay unbound until they
#   end — the apply says so, lest the operator read one last unbound run as a failed bound
# .note = a jest run is a node whose argv names a jest entry by any door: the package
#   bin (`jest/bin/jest.js`, `jest-cli/bin/jest.js`) or the `.bin` link that npx, npm
#   run, and a bare `jest` all exec. its workers are its children that run jest-worker
grove_provision_1_6_8_testbound_inflight_says() {
  local pid cwd cg workers lines=()
  for pid in $(pgrep -u "$(id -u)" -f '(jest|jest-cli)/bin/jest(\.js)?( |$)|node_modules/\.bin/jest( |$)'); do
    cg="$(cat "/proc/$pid/cgroup" 2>/dev/null)" || continue
    [[ "$cg" == *"/test.slice/"* ]] && continue
    cwd="$(readlink "/proc/$pid/cwd" 2>/dev/null)" || continue
    # pgrep -c prints 0 and exits 1 for a run with no workers (--runInBand): a fact, never a fault
    workers="$(pgrep -c -P "$pid" -f 'jest-worker|processChild\.js' || true)"
    lines+=("      ⇒ pid $pid · $workers jest worker$([[ "$workers" == 1 ]] || echo s) · ${cwd/#$HOME/~}")
  done
  [[ "${#lines[@]}" -eq 0 ]] && return 0
  if [[ "${#lines[@]}" -eq 1 ]]; then
    echo "   🌙 1 jest run started before this apply stays unbound until it ends"
  else
    echo "   🌙 ${#lines[@]} jest runs started before this apply stay unbound until they end"
  fi
  printf '%s\n' "${lines[@]}"
  echo "      ⇒ env reaches a process only at its start; a run started from a fresh shell is bound"
}
