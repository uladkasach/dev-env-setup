# F24 — the oom line counts the other runs by the slot table's scopes

- fork: count the other runs that share the cap from every scope in `test.slice`, or from the scopes of the slot table this run read
- taken: the slot table's scopes
- why:
  - every crew run takes its scope from the one table, so in production the two counts agree
  - a play's private table (`test-proof-*`) then counts only its own runs, so the "alone" and "beside another run" lines are snapped stable under live crew load
- rework: clean — one reducer in the exit hook
- confidence: 80%. low because a run outside the table (a play's proof scope, a hand-made scope) shares the cap and is not counted, so the line can read "alone" beside one
- where: `testbound.preload.cjs` · `getOneOtherRunCount`; raised as i005 r10 blocker.3
