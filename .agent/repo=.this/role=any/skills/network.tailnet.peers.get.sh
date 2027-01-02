#!/usr/bin/env bash
######################################################################
# .what = list the tailnet peers this box sees, by the short name a dial uses,
#         whether each is online, when it was last seen, and its acl tags
#
# .why  = a rebuilt box re-joins the tailnet as a NEW node. while the old node's
#         record survives, tailscale hands the new one a suffixed name (`<name>-1`),
#         so the name a registry dials answers for the DEAD node and a scan of it
#         times out. this read names that state in one call, so a reach failure is
#         sorted into "box down" vs "name moved" before any guess
#         📜 2026-11-18, the first hetzner grove: a rebuild left the key
#         scan at the registry's name silent for 30s
#
#         it also names the PATH to each online peer: `direct`, or `relay <region>`.
#         a relayed peer routes every byte through a tailscale DERP server, so a
#         slow grove is sorted into "the path" vs "the box" in one read.
#         --ping adds the measured round trip, which the path alone cannot give
#
# usage:
#   rhx network.tailnet.peers.get                       # every peer
#   rhx network.tailnet.peers.get --match hetzner       # names that hold a fragment
#   rhx network.tailnet.peers.get --match hetzner --ping  # plus the round trip, per peer
#
# guarantee:
#   - READ-ONLY: it changes no tailscale state
#   - the daemon read is bounded by a timeout; each ping too
#   - prints names, states, paths, and times only; no tailnet address, no tailnet domain
######################################################################

set -uo pipefail

# .what = the round trip to one peer, and the path the ping took, with no address
# .why  = `tailscale ping` prints the peer's ip:port for a direct path; only its kind may print
__peer_ping() {
  local name="$1" out last ms via
  out="$(timeout -k 2 15 tailscale ping -c 3 --timeout 4s "$name" </dev/null 2>&1)"
  last="$(printf '%s\n' "$out" | grep -E ' in [0-9.]+m?s' | tail -n 1)"
  [[ -n "$last" ]] || { echo "no pong in 15s"; return 0; }
  ms="$(printf '%s' "$last" | grep -oE ' in [0-9.]+m?s' | sed 's/ in //')"
  via="direct"; [[ "$last" == *"DERP("* ]] && via="relay $(printf '%s' "$last" | grep -oE 'DERP\([^)]*\)' | sed 's/DERP(//; s/)//')"
  echo "rtt $ms via $via"
}

# .what = does the traveler ask for a ping, and is this peer online? rc 0 = yes
peer_is_asked_to_ping() { [[ "$1" -eq 1 && "$2" == "1" ]]; }

# .what = how many lines stdin carries
count_lines() { wc -l; }

main() {
  local match="" ping=0
  while [[ $# -gt 0 ]]; do
    case "$1" in
      --match) match="${2:-}"; shift 2 ;;
      --ping) ping=1; shift ;;
      --help|-h)
        echo "🛰️ network.tailnet.peers.get — tailnet peers by short name, online state, path, last seen"
        echo ""
        echo "usage:"
        echo "  rhx network.tailnet.peers.get [--match <fragment>] [--ping]"
        echo ""
        echo "inputs:"
        echo "  --match  keep peers whose short name holds this fragment (default: all)"
        echo "  --ping   also measure the round trip to each online matched peer (3 pings, 15s cap)"
        echo ""
        echo "example:"
        echo "  rhx network.tailnet.peers.get --match hetzner --ping"
        return 0 ;;
      --repo|--role|--skill) shift 2 ;;
      *) echo "✋ ConstraintError: unknown arg: $1" >&2; echo "   └─ see: rhx network.tailnet.peers.get --help" >&2; return 2 ;;
    esac
  done

  if ! command -v tailscale >/dev/null 2>&1; then
    echo "✋ ConstraintError: tailscale is absent — this laptop sees no tailnet" >&2
    echo "   └─ fix: sudo -v && rhx grove.provision --what 5.23.tailscale --mode apply" >&2
    return 2
  fi

  local js
  if ! js="$(timeout -k 2 10 tailscale status --json </dev/null 2>/dev/null)"; then
    echo "💥 MalfunctionError: tailscaled did not answer in 10s" >&2
    echo "   └─ read why: systemctl status tailscaled" >&2
    return 1
  fi

  echo "🛰️ network.tailnet.peers.get${match:+ --match $match}$([[ $ping -eq 1 ]] && echo ' --ping')"
  # the short name is the DNSName's first label: the name a dial resolves
  # the path: a CurAddr means a direct udp path; none means every byte rides the Relay (a DERP region)
  local lines
  lines="$(printf '%s' "$js" | jq -r --arg m "$match" '
    [ .Peer // {} | to_entries[] | .value
      | { name: ((.DNSName // "") | split(".")[0] // "" | if . == "" then "(no name)" else . end), online: .Online, seen: ((.LastSeen // "-") | .[0:16]),
          tags: ((.Tags // []) | join(",")),
          path: (if (.CurAddr // "") != "" then "direct" elif (.Relay // "") != "" then "relay " + .Relay else "no path yet" end) }
      | select($m == "" or (.name | contains($m))) ]
    | sort_by(.name) | .[]
    | [ (if .online then "1" else "0" end), .name, (if .online then "online ✔ · " + .path else "offline · last seen " + .seen end),
        (if .tags == "" then "" else " · " + .tags end) ] | @tsv')" || {
    echo "💥 MalfunctionError: could not parse the reply of tailscale status --json, so no peer list is known" >&2
    echo "   └─ read why: tailscale status --json | jq ." >&2
    return 1
  }
  # the tags field sits last: a tab is IFS whitespace, so an empty field between two others
  #   collapses, and the one after it would shift left into its place. a peer with no DNSName
  #   gets the placeholder `(no name)` for the same cause, and it is never pinged: it has no name to dial

  if [[ -z "$lines" ]]; then echo "   └─ no peer matched"; return 0; fi

  local n i=0 name verdict tags online glyph
  n="$(printf '%s\n' "$lines" | count_lines)"
  while IFS=$'\t' read -r online name verdict tags; do
    i=$((i + 1)); glyph="├─"; [[ $i -eq $n ]] && glyph="└─"
    [[ "$name" == "(no name)" ]] && online=0
    if peer_is_asked_to_ping "$ping" "$online"; then
      # the measured path names itself, so the daemon's path guess drops out of this line
      echo "   $glyph $name  ${verdict%% · *} · $(__peer_ping "$name")$tags"
    else
      echo "   $glyph $name  $verdict$tags"
    fi
  done <<<"$lines"
}

main "$@"
