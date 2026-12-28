#!/usr/bin/env bash
######################################################################
# .what = run 2.8.tmux's configure.verify under `set -u` on a box where no
#         tmux server answers, and prove it reports 🌙 rather than halts
#
# .why  = with no socket, the probe loop never runs, so `answer` stays as
#         the loop left it. a bare `local answer` is UNSET, and `set -u`
#         halts the whole apply at the first read of it
#
#         measured 2026-12-01: a laptop apply died mid-tree on
#         `configure.verify.sh: line 71: answer: unbound variable`
#
# .the arms — the old arm must go red, or this play is blind (term=bite)
#   fixed       the shipped verify → exit 0, the 🌙 "no tmux server answered"
#   old-bare    the verify with `answer` declared bare → `unbound variable`
#
# .hermetic — HOME and GROVE_SRC point into a temp dir; the socket and plugin
#   root lookups are stubbed to answer naught, so no live tmux is touched
#
# usage:
#   rhx play.run --play prove.tmux-verify-survives-no-server
######################################################################
set -uo pipefail

REPO="${GROVE_SRC:-$PWD/src}"
VERIFY="$REPO/grove.provision/2.shell/2.8.tmux/configure.verify.sh"
CONF="$REPO/grove.provision/2.shell/2.8.tmux/tmux.conf"
TMPD="$(mktemp -d)"
trap 'rm -rf "$TMPD"' EXIT
FAILED=0

# a sandbox home whose conf matches the checkout, so only the probe path varies
mkdir -p "$TMPD/home" "$TMPD/src/grove.provision/2.shell/2.8.tmux"
cp "$CONF" "$TMPD/home/.tmux.conf"
cp "$CONF" "$TMPD/src/grove.provision/2.shell/2.8.tmux/tmux.conf"

# the old shape: the same file, with `answer` declared bare
sed 's/probe="" answer=""/probe answer/' "$VERIFY" >"$TMPD/old.verify.sh"

# run one verify file in a fresh `set -u` shell; print its stderr + exit
run_arm() {
  local file="$1"
  HOME="$TMPD/home" GROVE_SRC="$TMPD/src" bash -c '
    set -u
    grove_provision_2_8_tmux_live_sockets() { :; }
    grove_provision_2_8_tmux_plugin_root() { return 1; }
    source "$1"
    grove_provision_2_8_tmux_configure_verify
  ' _ "$file"
}

echo "🔭 prove.tmux-verify-survives-no-server"

# arm: fixed
out="$(run_arm "$VERIFY" 2>&1)"; code=$?
if [[ "$code" -eq 0 && "$out" == *"no tmux server answered"* && "$out" != *"unbound variable"* ]]; then
  echo "   ├─ fixed: exit 0, reports 🌙 ✔"
else
  echo "   ├─ ✋ fixed: exit $code" >&2
  printf '%s\n' "$out" | sed 's/^/   │    /' >&2
  FAILED=1
fi

# arm: old-bare — must go red, else the play cannot see the defect
if ! grep -q 'probe answer$' "$TMPD/old.verify.sh"; then
  echo "   └─ ✋ old-bare: the sed matched naught; the arm tests no old shape" >&2
  FAILED=1
else
  out="$(run_arm "$TMPD/old.verify.sh" 2>&1)"; code=$?
  if [[ "$code" -ne 0 && "$out" == *"answer: unbound variable"* ]]; then
    echo "   └─ old-bare: halts on 'answer: unbound variable' ✔ (the clamp bites)"
  else
    echo "   └─ ✋ old-bare: exit $code, no unbound halt — the play is blind" >&2
    FAILED=1
  fi
fi

exit "$FAILED"
