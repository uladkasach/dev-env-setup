# F12 — a run no user manager answers starts pinned, its memory uncapped

- fork: the sessionless fire (seeds S13, S14) asks that a run with no bus start. three shapes:
  - (a) start unbound — jest picks 35 workers, the load the bound exists to stop
  - (b) start pinned to a slot's cores with `taskset`, no scope: its worker count is bound (jest reads the affinity), its memory is not capped
  - (c) refuse, as before — a red test no code broke
- taken: (b), with a 🌙 line that names why the run sits outside `test.slice`. the slot is the one with the fewest live runs, read from the cgroup files, which need no bus
- and the common case never reaches it: a shell with no login session still finds the bus at `/run/user/<uid>/bus`, so it keeps the full bound
- rework: clean — one branch in the preload
- confidence: 80%. a run that no manager answers can still page the seats out, so a cap of some other shape (a `ulimit -v`, or a `systemd-run` by the system manager) is a defensible alternative
- where: `testbound.preload.cjs` (`isManagerAnswered`, the branch after `getAllSlots`); claims 5 and 6 of `prove.testbound-queues-turn-no-test-red`
- verdict: kept as taken, by the director (seed S16); the redo is granted
