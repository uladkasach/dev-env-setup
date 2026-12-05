#!/usr/bin/env bash
######################################################################
# .what = bound every jest run on a grove: 2 slots of 4 cores each, inside a
#         `test.slice` capped at 12G before reclaim and 16G hard
#
# .why
#   - jest sizes its pool from the cpus it may run on. on a 36-core grove that
#     is 35 workers per run, inside the seat's own `claude.slice`. two crews at
#     once paged every seat out (measured 2026-11-29: swap 51G of 76G, ram
#     stall 11.46%), so seat reads lost their 20s bound to page-ins
#   - the bound sits on the PROCESS the crews start, never on the crews: no
#     repo flag, no habit change, no change to `git.repo.test`
#
# .how — five parts, each one artifact
#   - `test.slice`         the user slice the runs enter, peer of `claude.slice`
#   - `testbound.slots`    two slots, each a name and a core block (the top 8 cores)
#   - `testbound.preload.cjs`  loaded by every node via `NODE_OPTIONS`. it acts only
#                          in jest's own entry: it takes a free slot by scope name,
#                          moves itself into that scope, and pins its cores
#   - `bin/node`           a shim first on PATH; it re-adds the `--require` where a
#                          repo's test command overwrote `NODE_OPTIONS`
#   - `zshenv.d/1.6.8.testbound.zsh`  the `NODE_OPTIONS` line and the shim's PATH
#                          entry, in this bundle's own file. `2.5.zsh` owns
#                          `~/.zshenv` and sources every file in that dir
#
# .the opt-out — a per-seat election, converged, never a skip
#   - a human who wants jest's own workers back places `testbound.optout` (via
#     `rhx testbound.del`); the next apply converges the preload to an inert stub
#   - the preload stays a file either way: every shell since an apply names it in
#     `NODE_OPTIONS`, and a `--require` of an absent file kills every bare node
#   - `rule.require.optin-bundles-converge-to-their-flag`, inverted: the default is in
#
# .why groves only — the director ruled it so (fulcrum F3)
#   - a scope choice, not a physical one: a laptop could carry the bound, and its
#     human keeps jest's own workers. `rule.forbid.divergence-without-a-physical-reason`
#     names that as no reason, so F3 is back with the director: every box with a
#     per-seat opt-out, or an approved divergence of `nurture` kind
#
# .why logical cpus, not whole physical cores
#   - the seats span every cpu, so a physical-core split protects no seat core
#
# .refs = .behavior/v2026_11_29.fix-grove-test-worker-bound/1.vision.yield.md
#
# usage:
#   rhx grove.provision --what 1.6.8.testbound --mode plan
#   rhx grove.provision --what 1.6.8.testbound --mode apply
######################################################################

# .what = the declared paths, one reader each, shared by both halves, the preload, and the family
grove_provision_1_6_8_testbound_share_dir() { printf '%s/.local/share/grove/testbound' "$HOME"; }
grove_provision_1_6_8_testbound_unit_dir()  { printf '%s/.config/systemd/user' "$HOME"; }
grove_provision_1_6_8_testbound_bundle_dir() {
  printf '%s/grove.provision/1.system/1.6.procs/1.6.8.testbound' "$GROVE_SRC"
}

# .what = this bundle's own file in the zshenv contract dir (`grove_env_zshenv_dir`)
# ⚠️ `~/.zshenv` restates the dir, since it runs outside a checkout; the fallback
#    here serves a caller that sourced this file and not `grove.env.sh` (the
#    `testbound.*` skills, and every testbound play)
grove_provision_1_6_8_testbound_zshenv_file() {
  local dir
  if declare -F grove_env_zshenv_dir >/dev/null; then dir="$(grove_env_zshenv_dir)"
  else dir="$HOME/.local/share/grove/zshenv.d"; fi
  printf '%s/1.6.8.testbound.zsh' "$dir"
}

# .what = the opt-out marker — this seat's election, and the whole switch
# .why under `~/.config`: a human writes it, the bundle only reads it, and the
#   teardown never deletes it (it sits apart from every file the bundle renders)
GROVE_TESTBOUND_OPTOUT="${XDG_CONFIG_HOME:-$HOME/.config}/grove/testbound.optout"

# .what = has THIS seat opted out of the bound?  `in` | `out`
# .why  = ONE reader for the upsert, the verify, and the family; it never writes
grove_provision_1_6_8_testbound_optout_state() {
  [[ -f "$GROVE_TESTBOUND_OPTOUT" ]] && { echo out; return 0; }
  echo in
}

# .what = the bounds, declared once
GROVE_TESTBOUND_MEMORY_HIGH="12G"
GROVE_TESTBOUND_MEMORY_MAX="16G"
GROVE_TESTBOUND_SLOT_COUNT=2
GROVE_TESTBOUND_CORES_TOTAL=8

# .what = `systemctl --user`, bounded: a mute user manager answers in 10s or is cut
# .why  = it dials the manager over a socket, and a wedged manager never replies;
#   a hang is no answer at all (`rule.require.bounded-probes-in-verifies`)
# ⚠️ a shell with no login session carries no XDG_RUNTIME_DIR; the bus sits at a
#    fixed path per uid, so the call is handed it (the preload does the same)
grove_provision_1_6_8_testbound_systemctl_user() {
  local runtime="${XDG_RUNTIME_DIR:-}"
  [[ -z "$runtime" && -S "/run/user/$(id -u)/bus" ]] && runtime="/run/user/$(id -u)"
  XDG_RUNTIME_DIR="$runtime" timeout -k 2 10 systemctl --user "$@" < /dev/null
}

# .what = has the user manager loaded test.slice from THIS bundle's unit, as declared?
# ⚠️ "loaded" is a converge fact too: a prior apply whose reload failed leaves the
#    file right and the manager stale, and a skip there would loop forever
# ⚠️ never LoadState: systemd answers `loaded` for ANY slice name, as an implicit
#    slice with no bounds — measured on a hetzner grove with no unit file at all.
#    the fragment path names THIS file; NeedDaemonReload says whether the manager
#    read the bytes now on disk
grove_provision_1_6_8_testbound_is_slice_loaded() {
  local fragment stale
  fragment="$(grove_provision_1_6_8_testbound_systemctl_user show test.slice -p FragmentPath --value 2>/dev/null)"
  stale="$(grove_provision_1_6_8_testbound_systemctl_user show test.slice -p NeedDaemonReload --value 2>/dev/null)"
  [[ "$fragment" == "$(grove_provision_1_6_8_testbound_unit_dir)/test.slice" && "$stale" == "no" ]]
}

# .what = every OTHER uid on the box with a live test.slice, one per line
# .why  = each uid's manager keeps its own slice and slots on the same core blocks, so
#   a second uid with a bound breaks [a001]: its runs stack on this uid's cores, and
#   the ram cap counts once per uid. a world-readable cgroup path; no privilege
# .note = a slice's cgroup dir lives while a unit inside it does, so this reads the
#   break itself (a second uid's runs), never a bound that sits idle
# usage: grove_provision_1_6_8_testbound_other_uid_slices [cgroup_root=<dir>]
grove_provision_1_6_8_testbound_other_uid_slices() {
  local cgroup_root="/sys/fs/cgroup" arg dir uid own
  for arg in "$@"; do
    [[ "$arg" == cgroup_root=* ]] && cgroup_root="${arg#cgroup_root=}"
  done
  own="$(id -u)"
  for dir in "$cgroup_root"/user.slice/user-*.slice/user@*.service/test.slice; do
    [[ -d "$dir" ]] || continue
    uid="${dir%.service/test.slice}"
    uid="${uid##*/user@}"
    [[ "$uid" == "$own" ]] && continue
    printf '%s\n' "$uid"
  done
}

# .what = the filesystem kind mounted at the cgroup root: `cgroup2fs` on a unified
#   hierarchy [a002], else what the box mounts there (`tmpfs` on cgroup v1)
# usage: grove_provision_1_6_8_testbound_cgroup_fs_kind [cgroup_root=<dir>]
grove_provision_1_6_8_testbound_cgroup_fs_kind() {
  local cgroup_root="/sys/fs/cgroup" arg
  for arg in "$@"; do
    [[ "$arg" == cgroup_root=* ]] && cgroup_root="${arg#cgroup_root=}"
  done
  stat -fc %T "$cgroup_root" 2>/dev/null || echo "absent"
}

# .what = the major version of the systemd that runs this box [a003]
# .why  = a scope's OOMPolicy needs systemd 243; an older one refuses every scope
grove_provision_1_6_8_testbound_systemd_version() {
  timeout -k 2 10 systemctl --version < /dev/null 2>/dev/null | awk 'NR == 1 { print $2 + 0 }'
}

# .what = the number of online cpus this box exposes; a read under 1 is a fault
grove_provision_1_6_8_testbound_cpu_count() {
  local n
  n="$(getconf _NPROCESSORS_ONLN 2>/dev/null)"
  if [[ ! "$n" =~ ^[0-9]+$ || "$n" -lt 1 ]]; then
    echo "   💥 MalfunctionError: getconf _NPROCESSORS_ONLN read '${n:-empty}', not a cpu count" >&2
    echo "      ⇒ the slot blocks and the slice quota derive from it, so naught is written" >&2
    return 1
  fi
  printf '%s' "$n"
}

# .what = the cpu count a renderer was asked for: its `n=<cpus>` arg, else this box's
# .why  = a play renders any box size (`n=36`); the halves render this box (no arg)
grove_provision_1_6_8_testbound_cpu_count_asked() {
  local arg
  for arg in "$@"; do
    [[ "$arg" == n=* ]] && { printf '%s' "${arg#n=}"; return 0; }
  done
  grove_provision_1_6_8_testbound_cpu_count
}

# .what = the two core blocks, as `<first>-<last>` lists, one per line
# .why  = the top 8 cpus of N, split in two: on a 36-cpu grove, 28-31 and 32-35.
#   under 8 cpus, the blocks split what there is; under 2, both share cpu 0
# usage: grove_provision_1_6_8_testbound_blocks [n=<cpus>]
grove_provision_1_6_8_testbound_blocks() {
  local n
  n="$(grove_provision_1_6_8_testbound_cpu_count_asked "$@")" || return 1
  local total="$GROVE_TESTBOUND_CORES_TOTAL"
  [[ "$n" -lt "$total" ]] && total="$n"
  local base=$((n - total))
  local per=$((total / GROVE_TESTBOUND_SLOT_COUNT))
  if [[ "$per" -lt 1 ]]; then
    printf '0\n0\n'
    return 0
  fi
  local i first last
  for ((i = 0; i < GROVE_TESTBOUND_SLOT_COUNT; i++)); do
    first=$((base + i * per))
    last=$((first + per - 1))
    [[ "$first" -eq "$last" ]] && { printf '%s\n' "$first"; continue; }
    printf '%s-%s\n' "$first" "$last"
  done
}

# .what = the cpu quota of the slice: 100% per core the two blocks span
# usage: grove_provision_1_6_8_testbound_cpu_quota [n=<cpus>]
grove_provision_1_6_8_testbound_cpu_quota() {
  local n
  n="$(grove_provision_1_6_8_testbound_cpu_count_asked "$@")" || return 1
  local total="$GROVE_TESTBOUND_CORES_TOTAL"
  [[ "$n" -lt "$total" ]] && total="$n"
  printf '%s%%' "$((total * 100))"
}

# .what = the DECLARED slice bytes — one renderer, asked by both halves
grove_provision_1_6_8_testbound_slice_text() {
  local quota
  quota="$(grove_provision_1_6_8_testbound_cpu_quota "$@")" || return 1
  cat <<SLICE
# generated by: rhx grove.provision --what 1.6.8.testbound --mode apply
# an edit here is reverted by the next apply
[Unit]
Description=jest runs, bounded beside the seats (1.6.8.testbound)

[Slice]
CPUQuota=$quota
MemoryHigh=$GROVE_TESTBOUND_MEMORY_HIGH
MemoryMax=$GROVE_TESTBOUND_MEMORY_MAX
SLICE
}

# .what = the DECLARED slot table the preload reads: `<scope name> <cpus>` per line
grove_provision_1_6_8_testbound_slots_text() {
  local blocks i=0 block
  blocks="$(grove_provision_1_6_8_testbound_blocks "$@")" || return 1
  while IFS= read -r block; do
    printf 'test-slot%s %s\n' "$i" "$block"
    i=$((i + 1))
  done <<< "$blocks"
}

# .what = the slot table as one line a human reads: `test-slot0 = 28-31 · test-slot1 = 32-35`
grove_provision_1_6_8_testbound_slots_says() {
  grove_provision_1_6_8_testbound_slots_text | awk '{ printf "%s%s = %s", (NR > 1 ? " · " : ""), $1, $2 }'
}

# .what = the DECLARED preload bytes for THIS seat's election
# .why  = elected in → the checkout's preload; opted out → an inert stub. one
#   renderer for both halves, so an upsert and its verify never disagree on which
grove_provision_1_6_8_testbound_preload_text() {
  if [[ "$(grove_provision_1_6_8_testbound_optout_state)" == "out" ]]; then
    printf "'use strict';\n"
    printf "// testbound: inert, since this seat placed %s\n" "$GROVE_TESTBOUND_OPTOUT"
    printf "// every node loads this file and it does naught. the bound returns when the\n"
    printf "// marker goes: rhx testbound.set --mode apply, then the apply it names\n"
    return 0
  fi
  cat "$(grove_provision_1_6_8_testbound_bundle_dir)/testbound.preload.cjs"
}

# .what = the DECLARED zshenv.d file — the preload on every node, the shim first on PATH
# .why  = sourced by `~/.zshenv` after every node dir, so the shim's prepend lands first
grove_provision_1_6_8_testbound_zshenv_text() {
  local share_dir
  share_dir="$(grove_provision_1_6_8_testbound_share_dir)"
  cat <<ZSHENV
# generated by: rhx grove.provision --what 1.6.8.testbound --mode apply
# an edit here is reverted by the next apply
#
# .what = every node loads the testbound preload, which binds a jest run to one
#         slot of \`test.slice\`; the shim re-adds it where a caller set NODE_OPTIONS
# ⚠️ a --require of an absent file kills every node at start, so the export
#    waits on the file: a shell born before the preload lands, or after it goes,
#    keeps a node that starts
if [ -r "$share_dir/testbound.preload.cjs" ]; then
  case " \${NODE_OPTIONS:-} " in
    *"$share_dir/testbound.preload.cjs"*) ;;
    *) export NODE_OPTIONS="--require \\"$share_dir/testbound.preload.cjs\\"\${NODE_OPTIONS:+ \$NODE_OPTIONS}" ;;
  esac
fi
case ":\$PATH:" in
  *":$share_dir/bin:"*) ;;
  *) export PATH="$share_dir/bin:\$PATH" ;;
esac
ZSHENV
}

# .what = the DECLARED node shim — adds the preload where NODE_OPTIONS lacks it,
#         then execs the next node on PATH that is not this shim
grove_provision_1_6_8_testbound_shim_text() {
  local share_dir
  share_dir="$(grove_provision_1_6_8_testbound_share_dir)"
  cat <<SHIM
#!/bin/sh
# generated by: rhx grove.provision --what 1.6.8.testbound --mode apply
# the declaration lives in src/grove.provision/1.system/1.6.procs/1.6.8.testbound/_.sh
# an edit here is reverted by the next apply
#
# .what = put the testbound preload on every node, even one whose caller set
#         NODE_OPTIONS itself; then run the real node
preload="$share_dir/testbound.preload.cjs"
shim_dir="$share_dir/bin"

case " \${NODE_OPTIONS:-} " in
  *"\$preload"*) ;;
  *)
    if [ -r "\$preload" ]; then
      NODE_OPTIONS="--require \\"\$preload\\"\${NODE_OPTIONS:+ \$NODE_OPTIONS}"
      export NODE_OPTIONS
    fi
    ;;
esac

# the next node on PATH, past this shim — never the shim itself
set -f
old_ifs="\$IFS"
IFS=:
for d in \$PATH; do
  [ "\$d" = "\$shim_dir" ] && continue
  if [ -x "\$d/node" ] && [ ! -d "\$d/node" ]; then
    IFS="\$old_ifs"
    exec "\$d/node" "\$@"
  fi
done
IFS="\$old_ifs"

# 127 is the shell's own "command not found", which a caller of \`node\` reads as such
echo "✋ ConstraintError: no node on PATH past the testbound shim" >&2
echo "   fix: rhx grove.provision --what 5.1.node --mode apply" >&2
exit 127
SHIM
}

# .what = may this box carry the bound? 0 = yes; 1 = decline, with its 🌙 printed
# .why  = the director ruled it so (fulcrum F3): groves only, the cloud tier
grove_provision_1_6_8_testbound_is_applicable() {
  if [[ "${GROVE_ENV_SERVER:-}" != cloud@* ]]; then
    echo "   🌙 testbound: this box is ${GROVE_ENV_SERVER:-unknown}, not a cloud grove, so jest keeps its own workers here"
    echo "      ⇒ many crews share one box only on a cloud grove, so the bound is scoped there"
    return 1
  fi
  return 0
}

grove_provision_1_6_8_testbound() {
  grove_provision_1_6_8_testbound_is_applicable || return 0
  bundle.upgrade 1.6.8.testbound.provision.upsert || return 1
  bundle.upgrade 1.6.8.testbound.provision.verify
}
