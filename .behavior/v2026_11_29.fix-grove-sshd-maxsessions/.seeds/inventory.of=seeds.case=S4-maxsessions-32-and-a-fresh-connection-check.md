# S4 — MaxSessions 32, and a fresh connection before the first is let go

## .said
from your director, a commander order of 2026-11-30 (surdirector ask sd-131d8293de9a65de): the grove sshd must read MaxSessions 32, not 64 (unlimited is refused too). done means: the 2.10.sshd drop-in, its verify, its plays and snaps all read 32; the branch pushed; your blocker file names the one ground line again with the grove literal <grove>, and adds a check owed after the apply: sshd proven live from a second connection (a fresh ssh that reads the effective 32) before the first connection is let go. MaxStartups is your call; say what you keep and why. the ground run is typed by the commander, so the line must work as pasted from his laptop. tell me when pushed, with the head sha.

## .settled
- MaxSessions is 32; 64 and unlimited are both refused
- the drop-in, its verify, its plays, and their snaps all read 32; the branch is pushed
- the blocker names the ground line with the grove literal, for the commander to paste as is
- after the apply, a fresh ssh from a second connection reads the effective 32 before the first connection closes
- MaxStartups is the driver's call, with the reason stated

## .landed
| artifact | change |
|---|---|
| `src/grove.provision/2.shell/2.10.sshd/00-grove-capacity.conf` | MaxSessions 32; MaxStartups 64:30:128 kept, with why |
| the two sshd plays | 64 → 32 |
| `blocker/5.1.execution.from_vision.md` | the first connection, the line, the fresh-connection check |
| `.fulcrums/…F2-maxstartups-value.md` | kept, and why |
