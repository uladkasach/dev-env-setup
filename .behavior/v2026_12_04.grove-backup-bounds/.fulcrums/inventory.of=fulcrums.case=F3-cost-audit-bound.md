# F3 — the cost audit reads the bound

- **fork:** `grove.backup.cost.get` is in scope of D1 to D3, or waits for its own change.
- **taken:** first guess: in scope, on the belief it listed the bucket through the shared list operation.
- **rework:** none owed.
- **confidence:** closed. a read of the skill showed it reads the box's own pass log (`passes.jsonl`, via `grove_backup_passes_file`), never the bucket, so an intake key cannot reach it.
- **where:** `grove.backup.cost.get.sh`, `cost_passes`.
- **verdict:** closed by the code; no change.
