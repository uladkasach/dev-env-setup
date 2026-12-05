#!/usr/bin/env bash
######################################################################
# .what = prove each testbound artifact matches THIS checkout and this seat's
#         election, and the user manager loaded the slice
#
# .why bytes, not presence. and only the artifacts THIS bundle writes: the effect
#      in a fresh zsh rides `~/.zshenv`, which `2.5.zsh` owns and dispatches later,
#      so a claim on it here could never pass on a first apply
#      (`rule.require.one-command-provision`). `prove.testbound-spares-every-start`
#      asks that effect end to end
#
# .the opt-out inverts the preload claim: an opted-out seat is converged when the
#      preload is the inert stub, and the real preload there is the residue
######################################################################

grove_provision_1_6_8_testbound_provision_verify() {
  local share_dir unit_dir zshenv_file claims=0
  share_dir="$(grove_provision_1_6_8_testbound_share_dir)"
  unit_dir="$(grove_provision_1_6_8_testbound_unit_dir)"
  zshenv_file="$(grove_provision_1_6_8_testbound_zshenv_file)"
  local fix="      fix: rhx grove.provision --what 1.6.8.testbound --mode apply"

  if grove_provision_1_6_8_testbound_slice_text | cmp -s - "$unit_dir/test.slice"; then
    echo "   • test.slice matches this checkout ✔"
  elif [[ ! -f "$unit_dir/test.slice" ]]; then
    echo "   ✋ ConstraintError: test.slice is absent from $unit_dir" >&2
    echo "      ⇒ a jest run has no slice to enter, so it pages the seats' memory" >&2
    echo "$fix" >&2
    claims=$((claims + 1))
  elif [[ ! -r "$unit_dir/test.slice" ]]; then
    # cmp exits 2 on a file it cannot read: a read fault, never a drift with empty values
    echo "   💥 MalfunctionError: test.slice in $unit_dir is there, and this seat cannot read it" >&2
    echo "      ⇒ an apply would meet the same file; read its mode and owner first" >&2
    echo "      read why: stat $unit_dir/test.slice" >&2
    claims=$((claims + 1))
  else
    grove_provision_1_6_8_testbound_slice_drift_says live_file="$unit_dir/test.slice" >&2
    echo "      ⇒ a hand edit on the box drifts from the declaration; the next apply reverts it" >&2
    echo "$fix" >&2
    claims=$((claims + 1))
  fi

  if grove_provision_1_6_8_testbound_is_slice_loaded; then
    echo "   • the user manager loaded test.slice from this bundle's unit ✔"
  else
    echo "   ✋ ConstraintError: the user manager has not loaded test.slice from $unit_dir/test.slice, or did not answer in 10s" >&2
    echo "      ⇒ an implicit test.slice carries no bounds, so a run in it is pinned but not capped" >&2
    echo "$fix" >&2
    claims=$((claims + 1))
  fi

  if grove_provision_1_6_8_testbound_slots_text | cmp -s - "$share_dir/testbound.slots"; then
    echo "   • testbound.slots matches this box's cores ✔"
  else
    echo "   ✋ ConstraintError: testbound.slots in $share_dir is absent or names other cores" >&2
    echo "      ⇒ a jest run finds no slot to take, or pins to cores this box does not split so" >&2
    echo "$fix" >&2
    claims=$((claims + 1))
  fi

  if grove_provision_1_6_8_testbound_preload_text | cmp -s - "$share_dir/testbound.preload.cjs"; then
    if [[ "$(grove_provision_1_6_8_testbound_optout_state)" == "out" ]]; then
      echo "   • testbound.preload.cjs is the inert stub, as this seat's opt-out asks ✔"
    else
      echo "   • testbound.preload.cjs matches this checkout ✔"
    fi
  elif [[ "$(grove_provision_1_6_8_testbound_optout_state)" == "out" ]]; then
    echo "   ✋ ConstraintError: this seat opted out, and testbound.preload.cjs is not the inert stub" >&2
    echo "      ⇒ the next jest run still takes a slot, though the seat asked for none" >&2
    echo "$fix" >&2
    claims=$((claims + 1))
  else
    echo "   ✋ ConstraintError: testbound.preload.cjs is absent from $share_dir, or drifts" >&2
    echo "      ⇒ no node process can bind a jest run" >&2
    echo "$fix" >&2
    claims=$((claims + 1))
  fi

  if grove_provision_1_6_8_testbound_shim_text | cmp -s - "$share_dir/bin/node" && [[ -x "$share_dir/bin/node" ]]; then
    echo "   • the node shim matches this checkout ✔"
  else
    echo "   ✋ ConstraintError: the node shim at $share_dir/bin/node is absent, drifts, or is not executable" >&2
    echo "      ⇒ a repo whose test command sets NODE_OPTIONS starts its jest with no bind" >&2
    echo "$fix" >&2
    claims=$((claims + 1))
  fi

  if grove_provision_1_6_8_testbound_zshenv_text | cmp -s - "$zshenv_file"; then
    echo "   • the zshenv.d file matches this checkout ✔"
  else
    echo "   ✋ ConstraintError: the zshenv.d file at $zshenv_file is absent or drifts" >&2
    echo "      ⇒ a new shell's jest never loads the bind" >&2
    echo "$fix" >&2
    claims=$((claims + 1))
  fi

  # [a001] every crew on a grove runs as one uid; a second uid's bound shares the cores
  local others
  others="$(grove_provision_1_6_8_testbound_other_uid_slices | paste -sd, -)"
  if [[ -z "$others" ]]; then
    echo "   • no other uid on this box has a live test.slice, so the slots are this uid's alone ✔"
  else
    echo "   ✋ ConstraintError: uid $others also has a live test.slice, on the same slot cores" >&2
    echo "      ⇒ each uid's manager keeps its own slots, so two runs can share one core block" >&2
    echo "      ⇒ the ram cap counts once per uid; the bound assumes one uid per grove" >&2
    echo "      read why: rhx grepsafe --pattern a001 --path .agent/repo=.this/role=any/briefs/grove/provision/testbound" >&2
    echo "      fix: run every crew on this grove as uid $(id -u)" >&2
    echo "      or:  a human at that uid's terminal opts it out, then runs the apply it names" >&2
    echo "           __I_AM_HUMAN=true rhx testbound.del --mode apply --why '<reason>'" >&2
    claims=$((claims + 1))
  fi

  # [a002] a grove mounts the unified cgroup v2 hierarchy: no scope caps a run elsewhere
  local fs_kind
  fs_kind="$(grove_provision_1_6_8_testbound_cgroup_fs_kind)"
  if [[ "$fs_kind" == "cgroup2fs" ]]; then
    echo "   • the cgroup root is a unified v2 hierarchy (cgroup2fs) ✔"
  else
    echo "   ✋ ConstraintError: the cgroup root is $fs_kind, not a unified v2 hierarchy" >&2
    echo "      ⇒ no scope can cap a run, so each jest run starts pinned, its memory uncapped" >&2
    echo "      read why: rhx grepsafe --pattern a002 --path .agent/repo=.this/role=any/briefs/grove/provision/testbound" >&2
    echo "      fix: boot the box with systemd.unified_cgroup_hierarchy=1 (a human, at the box's kernel line)" >&2
    claims=$((claims + 1))
  fi

  # [a003] a grove's systemd accepts OOMPolicy on a scope (243 and later)
  local systemd_major
  systemd_major="$(grove_provision_1_6_8_testbound_systemd_version)"
  if [[ "${systemd_major:-0}" -ge 243 ]]; then
    echo "   • systemd $systemd_major takes OOMPolicy on a scope (243 or later) ✔"
  else
    echo "   ✋ ConstraintError: systemd ${systemd_major:-unread} is older than 243, or did not answer in 10s" >&2
    echo "      ⇒ the manager refuses each scope that sets OOMPolicy, so every jest run stops with 💥" >&2
    echo "      read why: rhx grepsafe --pattern a003 --path .agent/repo=.this/role=any/briefs/grove/provision/testbound" >&2
    echo "      fix: upgrade the box's os to one that ships systemd 243 or later (a human)" >&2
    claims=$((claims + 1))
  fi

  [[ "$claims" -eq 0 ]]
}

# .what = name each bound key the live test.slice reads apart from the declaration;
#         named args: live_file=<path>
# .why  = "drifts" alone sends the reader to diff by hand; the key and both values say it
grove_provision_1_6_8_testbound_slice_drift_says() {
  local live_file="" arg key declared live named=0
  for arg in "$@"; do
    case "$arg" in
      live_file=*) live_file="${arg#live_file=}" ;;
      *) echo "   💥 MalfunctionError: slice_drift_says takes live_file=, not '$arg'"; return 1 ;;
    esac
  done
  for key in CPUQuota MemoryHigh MemoryMax; do
    declared="$(grove_provision_1_6_8_testbound_slice_text | grove_provision_1_6_8_testbound_unit_key_get key="$key")"
    live="$(grove_provision_1_6_8_testbound_unit_key_get key="$key" < "$live_file")"
    [[ "$live" == "$declared" ]] && continue
    echo "   ✋ ConstraintError: test.slice reads $key=${live:-unset}, and this bundle declares $declared"
    named=1
  done
  [[ "$named" -eq 1 ]] && return 0
  echo "   ✋ ConstraintError: test.slice in $(dirname "$live_file") drifts from this checkout outside its bounds"
}

# .what = the value of one `Key=value` line of a unit, read from stdin; named args: key=
grove_provision_1_6_8_testbound_unit_key_get() {
  awk -F= -v k="${1#key=}" '$1 == k { print $2 }'
}
