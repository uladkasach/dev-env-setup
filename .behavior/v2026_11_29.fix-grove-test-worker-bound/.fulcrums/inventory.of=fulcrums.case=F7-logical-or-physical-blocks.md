# F7 — blocks of logical cpus, or of whole physical cores

- fork: the wish's example blocks, 28-31 and 32-35, or blocks of hyperthread pairs, e.g. slot 0 = 14,15,32,33 · slot 1 = 16,17,34,35
- read on the grove: cpus `0-35`; `cpu28/topology/thread_siblings_list` = `10,28`. so 28-35 pair with 10-17: the wish's blocks touch 8 physical cores, each shared with a seat cpu
- the pair layout touches 4 physical cores and leaves 14 of 18 whole for seats; a run is slower on 2 threads of one core than on 2 cores
- taken: the wish's blocks, since the wish names them and its measure is logical cpus; flagged for the wisher
- rework: clean — one function derives the blocks; the clamp's expected affinity moves with it
- confidence: 60%. low because the seats' speed was the wish's motive, and the pair layout serves it better
- where: open question q15; `1.vision.yield.md` `.the grove itself`
- verdict: kept by the director — logical blocks 28-31 · 32-35. the seats span all 36 cpus, so a physical-core split gains naught (seed S4)
