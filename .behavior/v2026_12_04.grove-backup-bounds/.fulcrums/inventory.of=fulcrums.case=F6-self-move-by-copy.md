# F6 — the grove moves its own snapshots, by a copy within the bucket

- **fork:** (a) read both lanes until infra purges (the first vision); (b) the grove copies its own old snapshots into the bound, and reads an old address only where the copy did not land; (c) the grove re-puts each unit fresh, dated today.
- **taken:** (b). no full re-upload, each snapshot keeps its day and fingerprint (i011), and the two-lane read shrinks to the units a copy could not reach (refused, archived, halted).
- **rework:** clean: the move and the narrow read are each one operation.
- **confidence:** 80%. the copy rests on a003 (a read of the old addresses and a write of the bound under one identity), which no play has proven yet. only the newest snapshot of each unit is in reach (a005); older history waits on infra's purge plan.
- **where:** the move operation in `grove.backup.operations.sh`; the restore's read of an old address.
- **verdict:** open; proposed by the wisher, best-guessed in shape here.
