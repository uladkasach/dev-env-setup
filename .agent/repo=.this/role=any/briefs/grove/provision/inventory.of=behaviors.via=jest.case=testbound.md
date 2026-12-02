# inventory.of=behaviors.via=jest.case=testbound

## .what

on a cloud grove, every jest run a crew starts takes a test slot: a scope in `test.slice`, pinned
to one block of the top 8 cores. the seats keep every core. owner: bundle `1.6.8.testbound`.

the surface is jest itself: a crew touches no new command, and reads the bound on jest's stderr.

## .the behaviors a crew can observe

| behavior | what the crew reads | proven by |
|---|---|---|
| a run takes a free slot | `• testbound: test-slot0 · cores 28-31 · 3 workers · test.slice ✔` on jest's stderr | `prove.test-runs-keep-their-bound` |
| every slot has a run → shares one at once | `🌙 testbound: every slot has a run, so this run shares test-slot0's cores, at once` | `prove.testbound-queues-turn-no-test-red` |
| a test left a process behind → the slot moves on | the next run lands in `test-slot0-g1`; the stray stays in its old scope, capped | `prove.testbound-strays-free-their-slot` |
| a shell with no login session | the run keeps its bound: the bus answers at `/run/user/<uid>/bus` | `prove.testbound-queues-turn-no-test-red` |
| no user manager answers | `🌙 … starts outside test.slice` · pinned to a slot's cores · memory not capped | `prove.testbound-queues-turn-no-test-red` |
| a node < 18.14 | jest reads the pin's size, not every box cpu | `prove.testbound-queues-turn-no-test-red` |
| a no-worker argv (`--listTests`, `--help`) | starts at once, unbound | `prove.test-runs-keep-their-bound` |
| the manager refuses the scope | `💥 MalfunctionError: the user manager refused to start test-slot0.scope`, exit 1, jest never ran | `prove.testbound-faults-say-their-cause` |
| test.slice is implicit (its unit absent) | `💥 MalfunctionError: test.slice carries no memory cap (MemoryMax = infinity)`, exit 1 | `prove.testbound-faults-say-their-cause` |
| a worker dies of ram | `✋ ConstraintError: a jest worker in test-slot1 was killed for ram`, with the kernel's count | `prove.testbound-faults-say-their-cause` |
| a box off the cloud tier | the bundle declines with its 🌙 and drives no phase; jest keeps its own workers | `prove.testbound-splits-every-box` |

## .boundaries — what the bound does not do

| boundary | why |
|---|---|
| a run started from a shell older than the apply stays unbound | its `NODE_OPTIONS` predates the zshenv.d file; the apply says so, and a fresh shell binds |
| a repo that names `maxWorkers` (flag or config) keeps it | jest reads its own config over the pin's size; the pin still keeps its cores |
| an overflow run shares a slot's cores | two runs on one block slow each other, by design: a queue never turns a test red (F10) |
| a box off the cloud tier carries no bound | the director scoped it to cloud groves (F3) |
| a caller that wipes `NODE_OPTIONS` binds only through the shim | the shim re-adds the preload where `node` resolves through it; a node by absolute path skips it |
| a run on a mute manager has no ram cap | no scope can be asked for, so it is pinned and said (F12) |

## .lives in

| behavior | file · procedure |
|---|---|
| take a slot, past strays | `testbound.preload.cjs` · `setSlotTaken`, `isScopeLeftToStrays` |
| overflow at once | `testbound.preload.cjs` · `setOverflowTaken`, `getOneSlotLeastRun` |
| the bus for a session-less shell | `testbound.preload.cjs` · `busEnv`, `getOneManagerCgroup` |
| a mute manager | `testbound.preload.cjs` · `isManagerAnswered`, the no-bus branch |
| an old node's parallelism | `testbound.preload.cjs` · `setOsParallelismToPin` |
| a refused scope | `testbound.preload.cjs` · `sayRefused` |
| an implicit slice | `testbound.preload.cjs` · `getOneSliceMemoryMax` |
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
| `rhx testbound.runs.watch` | anyone | waits for the next crew run, then samples its workers, cores, cpu, ram; a play's `test-proof-*` run only by an explicit `--scope` |
| `rhx testbound.sessionless.probe` | anyone with an ssh key to the box | runs a fixture jest over ssh with no `XDG_RUNTIME_DIR`, and says whether it started in `test.slice`; `--here` needs an sshd among the shell's ancestors |

an election changes no process; `rhx grove.provision --what 1.6.8.testbound --mode apply` converges the box.

## .see also

- `.behavior/v2026_11_29.fix-grove-test-worker-bound/1.vision.yield.md` — the design and its reads
