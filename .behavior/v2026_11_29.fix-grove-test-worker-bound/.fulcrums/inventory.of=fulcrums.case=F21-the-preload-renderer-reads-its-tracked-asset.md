# F21 — the preload renderer reads its tracked asset, and a checkout gap is caught before it

- fork: split `preload_text` into a named asset reader that names a checkout gap, or keep the
  `cat` of the tracked asset inside the renderer
- taken: keep it
- why:
  - the asset is tracked beside the renderer in the bundle dir; a checkout that lacks it is a
    broken checkout, and the upsert's own guard names that case first:
    `💥 MalfunctionError: this checkout lacks …/testbound.preload.cjs`
  - the verify runs inside the same `grove.provision` call, after that upsert; it never meets a
    partial checkout on the path a human runs
  - the preload is 300+ lines of node; a heredoc copy would make the renderer pure and the asset
    unreadable as a `.cjs` file a linter and a reader can open
- rework: clean — one named reader and a call in two places
- confidence: 75%. low because a `--mode plan` run skips the upsert's guard, so a plan from a
  broken checkout would read the gap as box drift
- where: `grove_provision_1_6_8_testbound_preload_text` in `1.6.8.testbound/_.sh`; raised as r4
  nitpick.4 and r7 nitpick.6 in round i003
- verdict: ruled: kept (director review, clean rework), seed S19; taste goes to the commander at the pr
