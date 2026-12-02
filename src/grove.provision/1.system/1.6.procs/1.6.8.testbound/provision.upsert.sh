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

  grove_provision_1_6_8_testbound_slice_text \
    | grove_provision_1_6_8_testbound_file_set target="$unit_dir/test.slice" mode=644 || return 1
  echo "   • test.slice set: CPUQuota=$(grove_provision_1_6_8_testbound_cpu_quota) · MemoryHigh=$GROVE_TESTBOUND_MEMORY_HIGH · MemoryMax=$GROVE_TESTBOUND_MEMORY_MAX ✔"

  grove_provision_1_6_8_testbound_slots_text \
    | grove_provision_1_6_8_testbound_file_set target="$share_dir/testbound.slots" mode=644 || return 1
  echo "   • slots set from the top $GROVE_TESTBOUND_CORES_TOTAL of $(grove_provision_1_6_8_testbound_cpu_count) cores: $(grove_provision_1_6_8_testbound_slots_says) ✔"

  grove_provision_1_6_8_testbound_shim_text \
    | grove_provision_1_6_8_testbound_file_set target="$share_dir/bin/node" mode=755 || return 1
  echo "   • the node shim written to $share_dir/bin/node ✔"

  grove_provision_1_6_8_testbound_zshenv_text \
    | grove_provision_1_6_8_testbound_file_set target="$zshenv_file" mode=644 || return 1
  echo "   • the zshenv.d file written to $zshenv_file ✔"

  grove_provision_1_6_8_testbound_preload_text \
    | grove_provision_1_6_8_testbound_file_set target="$share_dir/testbound.preload.cjs" mode=644 || return 1
  if [[ "$(grove_provision_1_6_8_testbound_optout_state)" == "out" ]]; then
    echo "   • testbound.preload.cjs written as the inert stub ✔"
  else
    echo "   • testbound.preload.cjs written ✔"
  fi

  # reload once the files land — a rewrite with no reload leaves the old slice live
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

# .what = write stdin to a file whole: a temp beside it, its mode set, then a rename;
#         named args: target=<file> mode=<octal>
# .why  = a rename within one dir is atomic, so a reader sees the old bytes or the new,
#   never a half; a failed write leaves no temp behind
grove_provision_1_6_8_testbound_file_set() {
  local target="" mode="" temp="" arg
  for arg in "$@"; do
    case "$arg" in
      target=*) target="${arg#target=}" ;;
      mode=*) mode="${arg#mode=}" ;;
      *) echo "   💥 MalfunctionError: file_set takes target= and mode=, not '$arg'" >&2; return 1 ;;
    esac
  done
  [[ -n "$target" && -n "$mode" ]] || {
    echo "   💥 MalfunctionError: file_set needs both target= and mode=" >&2
    return 1
  }
  temp="$(mktemp "${target}.XXXXXX" 2>/dev/null)" \
    && cat > "$temp" && chmod "$mode" "$temp" && mv -f "$temp" "$target" && return 0
  [[ -n "$temp" ]] && rm -f "$temp"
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
    workers="$(pgrep -c -P "$pid" -f 'jest-worker|processChild\.js')"
    lines+=("      ⇒ pid $pid · $workers jest workers · ${cwd/#$HOME/~}")
  done
  [[ "${#lines[@]}" -eq 0 ]] && return 0
  echo "   🌙 ${#lines[@]} jest run(s) started before this apply stay unbound until they end"
  printf '%s\n' "${lines[@]}"
  echo "      ⇒ env reaches a process only at its start; a run started from a fresh shell is bound"
}
