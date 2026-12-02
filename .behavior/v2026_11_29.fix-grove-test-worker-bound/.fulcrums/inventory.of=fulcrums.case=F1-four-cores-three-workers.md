# F1 — 4 cores per slot gives 3 workers, not 4

- fork: keep 4-core blocks (jest spawns cores − 1 = 3 workers + 1 coordinator), or widen to 5-core blocks so jest reads 4 workers
- taken: 4-core blocks. the wish's real bound is 8 cores box-wide; 2 × (3 workers + 1 coordinator) = 8 processes on 8 cores. 5-core blocks would put 10 processes on 10 cores, past the bound
- rework: clean — one constant in the bundle; the clamp's expected worker count moves with it
- confidence: 80%. low because the wish names "4 workers" outright; the wisher may weigh worker count over core count
- where: `1.vision.yield.md` `.why it works` and `## pushback footnote`; open question q5
- verdict: kept by the director — 4 cores per slot, 3 workers plus 1 coordinator (seed S2)
