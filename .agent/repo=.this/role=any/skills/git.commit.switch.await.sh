#!/usr/bin/env bash
######################################################################
# .what = wait until the global commit switch opens, bounded
#
# .why  = a human may close the global commit switch while a commit
#         is owed. the commit waits until it opens; this waits for that,
#         read-only, with a bound, so a clone never polls by hand
#
# usage:
#   rhx git.commit.switch.await                  # poll every 30s, up to 3600s
#   rhx git.commit.switch.await --within 600     # bound, in seconds
#   rhx git.commit.switch.await --every 15       # poll interval, in seconds
#
# guarantee:
#   - read-only: reads `rhx git.commit.uses.global get`, never sets it
#   - exit 0 = the switch reads open
#   - exit 2 = still closed at the bound (the human owns the switch), or a bad flag
#   - exit 1 = the read itself failed
######################################################################
set -euo pipefail

WITHIN=3600
EVERY=30

await_help() {
  echo "git.commit.switch.await — wait until the global commit switch opens, bounded"
  echo ""
  echo "usage:"
  echo "  rhx git.commit.switch.await [--within <secs>] [--every <secs>]"
  echo ""
  echo "options:"
  echo "  --within <secs>   the bound, in whole seconds (default 3600)"
  echo "  --every <secs>    the poll interval, in whole seconds, at least 1 (default 30)"
  echo ""
  echo "exit:"
  echo "  0  the switch reads open"
  echo "  1  the read itself failed"
  echo "  2  still closed at the bound, or a bad flag"
}

await_refuse() {
  echo "✋ ConstraintError: $1" >&2
  echo "   └─ $2" >&2
  exit 2
}

# .what = is <v> a whole number of at least <min>? rc 0 = yes
await_is_count() { [[ "$1" =~ ^[0-9]+$ && "$1" -ge "$2" ]]; }

# parse args
while [[ $# -gt 0 ]]; do
  [[ "$1" =~ ^--(within|every|skill|repo|role)$ && $# -lt 2 ]] && await_refuse "$1 needs a value" "see: rhx git.commit.switch.await --help"
  case "$1" in
    --within) WITHIN="$2"; shift 2 ;;
    --every) EVERY="$2"; shift 2 ;;
    --skill|--repo|--role) shift 2 ;;
    -h|--help) await_help; exit 0 ;;
    *) await_refuse "unknown flag: $1" "valid: --within <secs>  --every <secs>  --help" ;;
  esac
done
await_is_count "$WITHIN" 0 || await_refuse "--within takes whole seconds, got '$WITHIN'" "e.g.: --within 600"
await_is_count "$EVERY" 1 || await_refuse "--every takes whole seconds of at least 1, got '$EVERY'" "e.g.: --every 15"

# read the switch once; echo open | closed, fail loud on an unreadable answer
read_switch() {
  local out cap="${1:-60}"
  # bounded to what remains of the window (never under 5s), and no stdin: a stuck read cannot carry the wait past --within
  (( cap < 5 )) && cap=5
  (( cap > 60 )) && cap=60
  out="$(timeout -k 5 "$cap" rhx git.commit.uses.global get </dev/null)" || {
    echo "   └─ 💥 MalfunctionError: the global switch read failed" >&2
    echo "      └─ see why: rhx git.commit.uses.global get" >&2
    return 1
  }
  [[ "$out" == *"global: not blocked"* ]] && { echo open; return 0; }
  [[ "$out" == *"global: blocked"* ]] && { echo closed; return 0; }
  echo "   └─ 💥 MalfunctionError: the global switch answered in an unknown shape" >&2
  echo "      └─ it said: $out" >&2
  return 1
}

echo "🐢 lets wait on the switch..."
echo ""
echo "🐚 git.commit.switch.await --within ${WITHIN} --every ${EVERY}"

# poll until open or the bound; a failed read ends the wait at once, as a malfunction (exit 1)
started=$SECONDS
while true; do
  switch="$(read_switch $(( WITHIN - (SECONDS - started) )))" || exit 1
  waited=$(( SECONDS - started ))
  [[ "$switch" == "open" ]] && { echo "   └─ ✔ open after ${waited}s"; exit 0; }
  if (( waited >= WITHIN )); then
    echo "   └─ ✋ ConstraintError: still closed after ${waited}s"
    echo "      └─ the human opens it: git.commit.uses allow --global"
    exit 2
  fi
  # the nap is clipped to what remains of the window, so --within is a bound, never a floor to overshoot
  nap="$EVERY"
  (( WITHIN - waited < nap )) && nap=$(( WITHIN - waited ))
  sleep "$nap"
done
