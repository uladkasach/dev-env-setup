# F12 — how the pre-apply plan shows our drop-in as the one declarer

## .the fork
the go's gate 2: the first apply runs only if the plan shows our drop-in as the one declarer of MaxSessions. before the first apply, our drop-in is not on the box, so no plan can list it. on the ground seat the plan's claim 2 reads 10 for each seat (a mismatch), and claim 3 then lists every declarer:
```
      ⇒ files that declare MaxSessions or MaxStartups:
        none — the box runs the compiled default
```
- (a) gate 2 passes on that `none`, with claim 2 at 10 for each seat: no other file declares the key, so once the apply writes ours, ours is the one declarer
- (b) the literal read: gate 2 cannot pass before an apply, so the order stops at the plan
- (c) gate 2 is read after the first apply instead: the apply's own verify must print `• no other file declares MaxSessions or MaxStartups ✔` and `effective 64` for each seat, else roll back

## .taken = (a), with (c) as a second check
- the intent of the gate is that no other file can set or override MaxSessions; `none` on the ground seat (root, the full `sshd_config.d` read) says exactly that
- (b) makes the go unusable, which cannot be what a go means
- (c) adds no new risk: the apply's verify runs on its own, and a ✋ there means the second apply is not sent

## .where (a) lives
`grove.sshd.capacity.apply` runs it: after the plan, the gate reads the declarers with the bundle's own operation and sends the apply only where no line outside our drop-in declares either key (stricter than MaxSessions alone). the apply's verify then runs as (c).

## .rework = clean
the director names another read; the commander judges the gate by it. no code changes.

## .confidence = 70%
the gate's words name a list that cannot exist before the write; the read is mine until the director confirms it.

## .where
the order of gates in `blocker/5.1.execution.from_vision.md`, gate 2.
