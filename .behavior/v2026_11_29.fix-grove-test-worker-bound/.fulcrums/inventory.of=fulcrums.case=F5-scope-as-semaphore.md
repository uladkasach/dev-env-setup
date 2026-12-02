# F5 — a slot is a named transient scope, not a lockfile

- fork: a `flock` on one of two slot files (the repo's extant lock shape, `brains.auth.sh:968-978`), or the exclusive name of a transient scope unit
- taken: the scope name. one call both takes the slot and moves the run into its cgroup; the manager frees it when the run dies. a flock needs an open fd kept for the run's life, and node has no native flock, so the preload would need a helper process to keep it
- rework: clean — the slot-take is one function
- confidence: 80%. low because it rests on q1 (adopt a live pid into a new scope)
- where: `1.vision.yield.md` `.why it works` item 3
- verdict: —
