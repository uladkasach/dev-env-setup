# F2 — the MaxStartups value

## .the fork
`MaxStartups start:rate:full` caps concurrent UNAUTHENTICATED connections (stock `10:30:100`: past 10, drop 30% at random, up to 100% at 100). candidates: `30:30:100` · `64:30:128` · `100:30:200`.

## .taken = `64:30:128`
- a master multiplexes, so a steady fleet opens few new connections; the burst is a reconnect wave (a laptop wakes, the tailnet flaps, every seat re-opens its master at once)
- 64 pairs with `MaxSessions 64` so one number reads across both caps; 128 keeps random drops as brute-force damper past twice that
- a hetzner grove is reachable only over the tailnet (infra's nftables drops public :22 once joined, `genHetznerGroveBootstrapShell.ts:203-204`), so a raised unauthenticated cap widens little there. an ec2 grove is reached through its ssm tunnel; whether its security group also closes public :22 is unread

## .rework = clean
one literal in one drop-in.

## .confidence = 60%, why low
no measurement of the reconnect burst size exists. the count of director seats per grove is the read that would settle it.

## .where
the capacity drop-in body.
