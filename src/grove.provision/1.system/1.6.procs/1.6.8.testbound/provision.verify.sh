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
    declared="$(grove_provision_1_6_8_testbound_slice_text | awk -F= -v k="$key" '$1 == k { print $2 }')"
    live="$(awk -F= -v k="$key" '$1 == k { print $2 }' "$live_file")"
    [[ "$live" == "$declared" ]] && continue
    echo "   ✋ ConstraintError: test.slice reads $key=${live:-unset}, and this bundle declares $declared"
    named=1
  done
  [[ "$named" -eq 1 ]] && return 0
  echo "   ✋ ConstraintError: test.slice in ${live_file%/*} drifts from this checkout outside its bounds"
}
