# F3 — where the drop-in sorts

## .the fork
- (a) sort ahead of infra's file: `00-grove-capacity.conf` (`-` sorts before `.`, so it precedes `00-grove.conf`)
- (b) a mid name, e.g. `50-grove-capacity.conf`

## .taken = (a)
- sshd takes the first value it reads per keyword, and reads drop-ins in name order (infra's own `.why-00` comment)
- infra's `00-grove.conf` ends in `Match User camper`. if a Match in one included file reaches into the next, a later `MaxSessions` would bind to camper alone, and `MaxStartups` would fail `sshd -t` (it is global-only). to sort first removes the question rather than answer it
- the verify reads the effective value per user (`sshd -T -C user=ground,…` and `user=camper,…`), so either way a wrong position surfaces as a ✋

## .rework = clean
a rename of one file, plus a delete of the old name in the upsert.

## .confidence = 75%
whether OpenSSH 9.6 (ubuntu 24.04) closes a Match at the end of an included file is unread. a name-only tiebreak (`-` vs `.`) is easy to break by a later rename.

## .where
the upsert's target path.

## .measured 2026-11-29 — the sort position is necessary, and not sufficient
`prove.sshd-capacity-refuses-a-bad-candidate`, real `/usr/sbin/sshd -T` on `<grove>` (OpenSSH 9.6): a `MaxSessions 10` placed inside infra's `Match User camper` block, in a file read AFTER ours, made `sshd -T -C user=camper,…` read `maxsessions 10` while `user=ground` read 64. a Match in a later file overrides a first-read global value for its user.
- the choice (a) stands: first position still beats every top-level line in a later file (the same play's dead-declarer claim: the box runs 64, exit 0)
- the vision's claim that a `Match User camper` block "can never capture it" is false. the per-seat effective read is the guard that catches it (✋ for camper alone, exit 1); the sort position is not
- infra's `00-grove.conf` sets neither key today (q2), so no live grove meets this
- confidence on the choice unchanged; confidence in "sort first is enough" retired
