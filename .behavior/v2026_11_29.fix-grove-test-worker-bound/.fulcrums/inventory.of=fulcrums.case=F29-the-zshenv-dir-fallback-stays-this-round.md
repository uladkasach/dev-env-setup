# F29 — the zshenv.d dir fallback in `_.sh` stays this round

- fork: drop the fallback in `grove_provision_1_6_8_testbound_zshenv_file` now, so the dir has
  two homes (`grove.env.sh`, and `zshenv.sh` outside a checkout); or keep it and catch a dream
- taken: keep it; the dream `v2026_12_02.reseed.testbound-zshenv-dir-one-home` names the fix
- why:
  - eleven callers source `_.sh` without `grove.env.sh`: the `testbound.*` skills and ten plays.
    a drop, measured 2026-12-02, turned the provision play red with 7 claims
  - the fix reaches every one of them and the parse play's fixture tree: not clean at a
    verification stone
  - the fallback cannot drift unseen: the verify reads the file the upsert wrote through the same
    function, and the provision play snaps its path
- rework: clean — the dream names the shape: `_.sh` sources `grove.env.sh` from its own location
- confidence: 80%. a reviewer may read three homes as a defect owed now
- where: `src/grove.provision/1.system/1.6.procs/1.6.8.testbound/_.sh`
- verdict: open
