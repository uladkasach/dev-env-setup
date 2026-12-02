# F2 — the MaxStartups value

## .the fork
`MaxStartups start:rate:full` caps concurrent UNAUTHENTICATED connections (stock `10:30:100`: past 10, drop 30% at random, up to 100% at 100). candidates: `30:30:100` · `64:30:128` · `100:30:200`.

## .taken = `64:30:128`
- a master multiplexes, so a steady fleet opens few new connections; the burst is a reconnect wave (a laptop wakes, the tailnet flaps, every seat re-opens its master at once)
- 128 keeps random drops as a brute-force damper past twice the start
- kept under `MaxSessions 32` (seed S4): the two caps bound different things. MaxSessions bounds sessions per authenticated connection; MaxStartups bounds handshakes in flight. a lower session cap sends a client to open more connections, never fewer, so it gives no cause to lower the handshake cap. 64 was chosen for the reconnect wave, which the session cap does not change
- a hetzner grove is reachable only over the tailnet (infra's nftables drops public :22 once joined, `genHetznerGroveBootstrapShell.ts:203-204`), so a raised unauthenticated cap widens little there. an ec2 grove is reached through its ssm tunnel; whether its security group also closes public :22 is unread

## .rework = clean
one literal in one drop-in.

## .confidence = 60%, why low
no measurement of the reconnect burst size exists. the count of director seats per grove is the read that would settle it.

## .where
the capacity drop-in body.
