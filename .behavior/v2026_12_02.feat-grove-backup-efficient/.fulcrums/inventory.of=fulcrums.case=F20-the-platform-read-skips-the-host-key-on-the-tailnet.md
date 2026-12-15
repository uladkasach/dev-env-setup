# F20 — the platform read skips the host key, on the tailnet

## .the fork

`_git_grove_platform_of` reads `/etc/grove/platform` over ssh with the host-key test off (`StrictHostKeyChecking=no`, known-hosts to `/dev/null`), and `git grove sync --mode apply` registers a peer from that answer. r1 b2 asks for the narrow path: the already-trusted channel, `accept-new`, or a refusal that hands the human the trust step.

## .taken, why

keep the read as it is. the tailnet names the peer, and its wire proves each node by its own key; the host key of its sshd adds no second proof that a stranger could not forge but a tailnet member could. the answer only picks a registry entry (`--platform hetzner.hetzbot`); trust for the box stays with `git.grove.trust.gen`, which a human runs before any credential flows. `accept-new` with a known-hosts file at `/dev/null` records no key, so it buys no more than the flag it replaces. the function's own comment names the tradeoff.

## .rework

clean. one function; a read through the registered host key is a later swap with no caller change.

## .confidence, why not higher

65%. a council that reads "a write driven by an unauthenticated read" as a rule, whatever the wire, will want a refusal that hands the human the trust step first.

## .where

`src/grove.provision/2.shell/2.7.aliases/bash_aliases.sh` (`_git_grove_platform_of`, `_git_grove_sync`)
