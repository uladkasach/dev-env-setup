# inventory.of=behaviors.via=jest.case=testbound

## .what

on a cloud grove, every jest run a crew starts takes a test slot: a scope in `test.slice`, pinned
to one block of the top 8 cores. the seats keep every core. owner: bundle `1.6.8.testbound`.

the surface is jest itself: a crew touches no new command, and reads the bound on jest's stderr.

## .the behaviors a crew can observe

| behavior | what the crew reads | proven by |
|---|---|---|
| a run takes a free slot | `• testbound: test-slot0 · cores 28-31 · 3 workers by jest's default · test.slice ✔` on jest's stderr | `prove.test-runs-keep-their-bound` |
| every slot has a run → shares one at once | `🌙 testbound: every slot has a run, so this run shares test-slot0's cores, at once`, then `⇒ each run on these cores is slower than alone; a timeout here may be load, not a fault` | `prove.testbound-queues-turn-no-test-red` |
| a timeout-bound suite on a shared slot | it can go red where it passed alone; the 🌙 above names load as a cause, and at exit `🌙 testbound: this run exited 1 on cores it shared with another run` names it again | `prove.testbound-queues-turn-no-test-red` |
| a jest started from a stray that still carries a run's mark [i001] | it takes a slot of its own: the mark counts only inside test.slice, or pinned to the cores of the slot it names | `prove.testbound-queues-turn-no-test-red`, `prove.testbound-spares-every-start` |
| a stderr that refuses the preload's lines (`EPIPE`, `EAGAIN`, `EBADF`) | the line is lost; the run starts and keeps its bound | `prove.testbound-queues-turn-no-test-red` |
| a red run through `git.repo.test` | its kept stderr log opens with the preload's lines, the bind line last | `prove.test-runs-keep-their-bound` |
| a test left a process behind → the slot moves on | the next run lands in `test-slot0-g1`; the stray stays in its old scope, capped | `prove.testbound-strays-free-their-slot` |
| a sealed stray (non-dumpable, as `op daemon`) sits in a slot | the next run lands in `test-slot0-g1`; a cwd link it cannot read marks a stray, never a run | `prove.testbound-strays-free-their-slot` |
| the zshenv.d file is present and its preload is absent | every node starts: the export waits on the file | `prove.testbound-spares-every-start` |
| an apply on a manager with a stale test.slice | `• the user manager reloaded test.slice …` in the apply; a second apply reloads naught | `prove.testbound-reloads-a-stale-manager` |
| a shell with no login session | the run keeps its bound: the bus answers at `/run/user/<uid>/bus` | `prove.testbound-queues-turn-no-test-red` |
| no user manager answers | `🌙 … starts outside test.slice` · pinned to a slot's cores · memory not capped | `prove.testbound-queues-turn-no-test-red` |
| the user manager's bus hangs | the same 🌙 within 5s: the poll shares one deadline across its tries | `prove.testbound-queues-turn-no-test-red` |
| the manager answers its first poll, then stalls past 5s on the scope call | the same pinned path: `🌙 testbound: the user manager answered, then took more than 5s on the next call, so this run starts outside test.slice`; never a 💥 | `prove.testbound-queues-turn-no-test-red` |
| a box with no unified cgroup v2 hierarchy [a002] | the same pinned path: `🌙 testbound: this box has no unified cgroup v2 hierarchy, …`; the verify fails and cites `[a002]` | `prove.testbound-queues-turn-no-test-red`, `prove.testbound-verify-names-slice-drift` |
| a systemd older than 243 [a003] | the verify fails and cites `[a003]`; a run there stops with 💥 and the manager's own words | `prove.testbound-verify-names-slice-drift` |
| a run on a mute manager goes red | at exit, `🌙 testbound: this run exited 1 with no ram cap, so a worker the kernel killed for ram reads as a test fault`, with where to read | `prove.testbound-queues-turn-no-test-red` |
| a second uid has a live test.slice [a001] | the verify fails: `✋ ConstraintError: uid <uid> also has a live test.slice, on the same slot cores` | `prove.testbound-verify-names-slice-drift` |
| a renderer fails mid-write | `💥 MalfunctionError: <renderer> failed (rc N), so <file> was left as it was`; no half lands | `prove.testbound-writes-land-whole` |
| an apply from a checkout whose preload node cannot parse | `💥 MalfunctionError: node cannot parse the preload this checkout renders`, with node's SyntaxError; no file written | `prove.testbound-refuses-a-preload-node-cannot-parse` |
| a node < 18.14 | jest reads the pin's size, not every box cpu | `prove.testbound-queues-turn-no-test-red` |
| `taskset` stalls past 5s once the scope is taken | `🌙 testbound: taskset took more than 5s, so this run is not pinned to cores …`; the run keeps its scope, the bind line reads ` (unpinned)`, and jest still reads the slot's size | `prove.testbound-queues-turn-no-test-red` |
| a mute manager, and `taskset` stalls too | `⇒ not pinned (taskset slow: …) · 3 workers by jest's default, sized to …`; the worker count never rests on the pin | `prove.testbound-queues-turn-no-test-red` |
| `taskset` fails (not by timeout) once the scope is taken | `🌙 testbound: taskset could not pin cores … (…), so this run is not pinned`; the run keeps its scope, unpinned, never a 💥 that blames the manager | `prove.testbound-queues-turn-no-test-red` |
| a run started as `node -r <module> jest` [i003] | it reads as a run, never a stray: the next run takes the other slot, never its cores under `-g<N>` | `prove.testbound-queues-turn-no-test-red` |
| a nested jest on a node with no `availableParallelism` | it rides its parent's slot and still reads the slot's size, never every box cpu | `prove.testbound-queues-turn-no-test-red` |
| the read of test.slice's cap fails or stalls | `🌙 testbound: the user manager could not say test.slice's cap (…), so the cap is unread`; the run keeps its scope | `prove.testbound-queues-turn-no-test-red` |
| a no-worker argv (`--listTests`, `--help`) | starts at once, unbound | `prove.test-runs-keep-their-bound` |
| the manager refuses the scope | `💥 MalfunctionError: the user manager refused to start test-slot0.scope`, exit 1, jest never ran | `prove.testbound-faults-say-their-cause` |
| test.slice is implicit (its unit absent) | `💥 MalfunctionError: test.slice carries no memory cap (MemoryMax = infinity)`, exit 1 | `prove.testbound-faults-say-their-cause` |
| a worker dies of ram | `✋ ConstraintError: a jest worker in test-slot1 was killed for ram`, with the kernel's count, and how many other runs share the one cap | `prove.testbound-faults-say-their-cause` |
| the coordinator itself dies of ram (SIGKILL) | jest's bare `Killed`; no exit hook runs. `rhx testbound.slots.get` reads the scope's oom count | not clamped: a declared boundary, below |
| a box off the cloud tier | the bundle declines with its 🌙 and drives no phase; jest keeps its own workers | `prove.testbound-splits-every-box` |

every line in the middle column is snapped, masked per run: the preload's lines in the queues,
faults, and spares plays; the plan and apply lines in `prove.testbound-provision-says-each-line`.

## .boundaries — what the bound does not do

| boundary | why |
|---|---|
| a run started from a shell older than the apply stays unbound | its `NODE_OPTIONS` predates the zshenv.d file; the apply says so, and a fresh shell binds |
| a repo that names `maxWorkers` (flag or config) keeps it | jest reads its own config over the pin's size; the pin still keeps its cores |
| an overflow run shares a slot's cores | two runs on one block slow each other, by design: no run waits (F10), and a slow one can go red on a timeout |
| a box off the cloud tier carries no bound | the director scoped it to cloud groves (F3) |
| a caller that wipes `NODE_OPTIONS` binds only through the shim | the shim re-adds the preload where `node` resolves through it; a node by absolute path skips it |
| a run on a mute manager has no ram cap | no scope can be asked for, so it is pinned and said (F12) |
| a repo's own node file that calls jest's api (`require('jest').run()`) is not bound | the gate reads `process.argv[1]`, which names that file, not jest's bin; the bound covers jest's CLI doors only, and no line says so (vision case 30) |
| the coordinator's `os.availableParallelism()` reads the slot's size, process-wide | the bound sets the field jest sizes its pool by, so all else in the coordinator reads it too: an in-band test, `globalSetup`, a `jest.config.js` that sizes itself. each reads 4 where the box has 36. workers are exempt: they fail the jest-bin gate |
| a coordinator killed for ram says no line of its own | SIGKILL runs no exit hook, so the preload cannot speak; the shell prints jest's bare `Killed`. a play that drives it would push a real coordinator past `MemoryMax` on a shared box, which takes ram from every crew there. the scope's oom count, read by `slots.get`, is the trace; the worker case, which the preload does see, is proven by the faults play |
| a run pinned outside test.slice is counted by no slot reader | it sits in no scope, so `getOneRunCount`, `slots.get`, and the overflow line never see it; a healthy run may then take the cores it is pinned to, and neither says so. a manager fault is rare and said at once (F12) |

## .lives in

| behavior | file · procedure |
|---|---|
| take a slot, past strays | `testbound.preload.cjs` · `setSlotTaken`, `isScopeLeftToStrays`, `isJestRunPid` |
| overflow at once | `testbound.preload.cjs` · `setOverflowTaken`, `getOneSlotLeastRun` |
| the bus for a session-less shell | `testbound.preload.cjs` · `busEnv`, `getOneManagerCgroup` |
| a mute, slow, or absent manager | `testbound.preload.cjs` · `isManagerAnswered`, `asCallOutcome`, `setRunPinnedOutsideSlice` |
| a nested run's marker | `testbound.preload.cjs` · `isMarkerProven` |
| the worker count, pinned or not | `testbound.preload.cjs` · `setOsParallelismToSlot` |
| stop or degrade, per outcome | `testbound.preload.cjs` · the main flow alone; each leaf returns its kind as data; `setRunStopped` is the one exit past the gates |
| a refused scope | `testbound.preload.cjs` · `sayRefused` |
| an implicit slice, or a cap unread | `testbound.preload.cjs` · the `capShown` read in the main flow |
| a ram kill | `testbound.preload.cjs` · the `exit` handler over `memory.events` |
| the cloud-tier gate | `1.6.8.testbound/_.sh` · `grove_provision_1_6_8_testbound_is_applicable` |
| the slot blocks | `1.6.8.testbound/_.sh` · `grove_provision_1_6_8_testbound_blocks` |

## .the verbs on the bound

| verb | who | what it does |
|---|---|---|
| `rhx testbound.get` | anyone | reads the election (in / out) and whether the box converged to it |
| `rhx testbound.del --mode apply` | a human only | places the opt-out marker; the bundle then converges the preload to an inert stub |
| `rhx testbound.set --mode apply` | anyone | removes the marker |
| `rhx testbound.slots.get` | anyone | every scope on each slot's cores, and the processes inside |
| `rhx testbound.runs.peak.get` | anyone | the most jest runs at once, per minute, from the usage record |
| `rhx testbound.runs.watch` | anyone | waits for the next crew run, then samples its workers, cores, cpu, ram; a scope named for a slot of the box's own table; a play's run only by an explicit `--scope`; with no table, ✋ exit 2 and the apply fix |
| `rhx testbound.sessionless.probe` | anyone with an ssh key to the box | runs a fixture jest over ssh with no `XDG_RUNTIME_DIR`, and says whether it started in `test.slice`; `--here` needs an sshd among the shell's ancestors |

an election changes no process; `rhx grove.provision --what 1.6.8.testbound --mode apply` converges the box.

## .see also

- `.behavior/v2026_11_29.fix-grove-test-worker-bound/1.vision.yield.md` — the design and its reads
- `testbound/inventory.of=invariant._.md` — what the bound keeps true: `i001`–`i003`
- `testbound/inventory.of=assumption._.md` — what the world keeps for it: `a001`–`a003`
