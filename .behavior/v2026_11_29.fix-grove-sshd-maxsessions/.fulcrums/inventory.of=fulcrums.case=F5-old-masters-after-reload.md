# F5 — masters opened before the reload

## .the fork
a reload changes the cap for NEW connections only; each extant connection's sshd child keeps the config it forked with.
- (a) the upsert prints the client-side close once, on the run that changed the file
- (a′) every verify counts the sshd connections born before the drop-in's mtime and prints a warn-only ⚠️ with the count and the close while any exists
- (b) the bundle kills extant sshd children on the box to force reconnects
- (c) `restart` in place of `reload`

## .taken = (a′)
- (a) prints once; a director who lifts the client throttle on a later day never sees it, and the box reads ✔ while the crew is refused. a peer review (r2, nitpick.2) named that gap
- (a′) is readable by any seat: `ps` shows each sshd child's start time to every user. it fails no run, since the box runs what it declares; only the old connections lag
- (b) drops every live duct and crew session mid-call on a box with no console, and the bundle runs from one of those sessions
- (c) buys naught over a reload: ubuntu's `ssh.service` is believed to use `KillMode=process`, so a restart also leaves live session children on their old config. and a restart has no `sshd -t` gate of its own, where a reload has one (`ExecReload=/usr/sbin/sshd -t`, believed). both unit facts are unread here; read `systemctl cat ssh.service` on the box at execution
- the master is the client's resource; the client side (outside this repo) owns its close

## .rework = clean

## .confidence = 80%
the `ps`-start-time vs file-mtime compare is one clock on one box, so no skew; whether an sshd child's name tells a session connection apart from a `sshd: [listener]` line on 24.04 is unread.

## .where
the `2.3.ssh` verify, both seats.
