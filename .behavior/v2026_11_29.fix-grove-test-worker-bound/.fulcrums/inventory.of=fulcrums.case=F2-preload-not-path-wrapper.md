# F2 — the bind is a preload with two entries, not a jest PATH wrapper

- fork: a `jest` wrapper first on PATH (the wish's one named path), or a `--require` preload that acts only when `argv[1]` is jest's bin
- taken: the preload, with two entries. `git.repo.test.sh:1256-1264` reaches jest via `npm run`, and `npm run` prepends `node_modules/.bin` to PATH, so a `jest` wrapper misses the crews' main door. entry one is `NODE_OPTIONS`, set by `~/.zshenv`. entry two is a `node` shim first on PATH, which adds the `--require` where a repo's `test` command overwrote `NODE_OPTIONS` (case 12)
- rework: dirty — the clamp, the env line, the shim, and the in-process cgroup move all assume the preload; a swap to a jest wrapper rewrites the bind
- confidence: 75%. low because the in-process move into a scope (q1) and the shim's reach on every door (q13) are not yet proven on the grove, and the preload widens blast radius to every node (case 8)
- where: `1.vision.yield.md` `.what this builds`, `.why it works` item 2, `.what is awkward`
- verdict: kept by the director, under a bound. before any apply to a live grove: the clamp proves claude and rhx each start with the preload present and with its file absent, and q2 and q10 are measured. a dead preload stops every seat start on the box (seed S5)
