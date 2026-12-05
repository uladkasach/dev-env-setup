/**
 * .what = bind a jest run to one test slot: its scope in test.slice, and its cores
 * .why  = jest sizes its pool from the cpus it may run on. pinned to a 4-cpu
 *         block, it spawns 3 workers beside its coordinator, inside test.slice,
 *         so a grove's seats keep their cores and their ram resident
 *
 * .how
 *   - loaded by every node, via NODE_OPTIONS `--require`; acts only in jest's own entry
 *   - a slot is a transient scope name; the user manager refuses a second unit of
 *     one name, so one call takes a slot. a slot is busy only while a live jest run
 *     sits in it: past a process a test left behind, it moves to `<slot>-g<N>`
 *   - jest's workers fork after this file runs, so they inherit the scope and the pin
 *   - a queue never stops a run: when every slot has a live jest run, this run starts
 *     at once in an overflow scope (`<slot>-o<pid>`), still in test.slice, and shares
 *     the cores of the slot with the fewest live runs
 *
 * owner: 1.6.8.testbound (provision.upsert copies it; provision.verify diffs it)
 * .refs = .behavior/v2026_11_29.fix-grove-test-worker-bound/1.vision.yield.md
 */
'use strict';

(() => {
  // a cheap first gate: every node on the box loads this file, and almost none is jest
  const entry = process.argv[1] || '';
  if (!entry.includes('jest')) return;

  const fs = require('fs');
  const path = require('path');
  const childProcess = require('child_process');

  // .what = is this error a file or process that is simply not there?
  // .why  = the one failure each read here expects; any other is rethrown, never hidden
  const isAbsentError = (error) =>
    error instanceof Error && ['ENOENT', 'ENOTDIR', 'ESRCH'].includes(error.code);

  // the real path of jest's own cli entry, wherever a door reaches it from
  const JEST_BIN = /[\\/](jest|jest-cli)[\\/]bin[\\/]jest\.js$/;

  // .what = is this process jest's own cli entry (never a worker, never a lib)?
  const isJestBin = () => {
    try {
      return JEST_BIN.test(fs.realpathSync(entry));
    } catch (error) {
      if (!isAbsentError(error)) throw error;
      return false;
    }
  };
  if (!isJestBin()) return;

  // a call that spawns no workers needs no slot (git.repo.test's scope check is one)
  const NO_WORKER_FLAGS = new Set([
    '--listTests',
    '--version',
    '-v',
    '--help',
    '-h',
    '--showConfig',
    '--clearCache',
  ]);
  const args = process.argv.slice(2);
  if (args.some((arg) => NO_WORKER_FLAGS.has(arg))) return;

  const SHARE_DIR = path.dirname(__filename);
  const SLOTS_FILE = path.join(SHARE_DIR, 'testbound.slots');
  const SLICE = 'test.slice';
  const FIX_APPLY = 'rhx grove.provision --what 1.6.8.testbound --mode apply';

  // .what = write lines to stderr; a stderr that cannot take them never stops the run
  // .why  = a closed or full stderr (`jest 2>&- `, a pipe whose reader left, a pty at
  //   teardown) throws here. a status line must never cost the run it describes, so
  //   these three are dropped and any other is rethrown
  const isStderrGoneError = (error) =>
    error instanceof Error && ['EAGAIN', 'EPIPE', 'EBADF'].includes(error.code);
  const say = (lines) => {
    try {
      fs.writeSync(2, `${lines.join('\n')}\n`);
    } catch (error) {
      if (!isStderrGoneError(error)) throw error;
    }
  };
  const sleep = (ms) =>
    Atomics.wait(new Int32Array(new SharedArrayBuffer(4)), 0, 0, ms);
  const asDuration = (ms) => {
    const total = Math.floor(ms / 1000);
    const m = Math.floor(total / 60);
    const s = String(total % 60).padStart(2, '0');
    return `${m}m${s}s`;
  };
  const asHomeShort = (dir) =>
    process.env.HOME && dir.startsWith(process.env.HOME)
      ? `~${dir.slice(process.env.HOME.length)}`
      : dir;
  // .what = the env the bus tools read: this process's, plus the runtime dir where absent
  // ⚠️ a shell with no login session (an ssh command, a cron job) carries no
  //    XDG_RUNTIME_DIR, so `systemctl --user` and `busctl --user` find no bus
  //    though the manager is up. the bus sits at a fixed path per uid, so the
  //    tools are handed it. only the children read it: jest's own env is untouched
  const RUNTIME_DIR_STANDARD = `/run/user/${process.getuid()}`;
  const busEnv =
    process.env.XDG_RUNTIME_DIR || !fs.existsSync(path.join(RUNTIME_DIR_STANDARD, 'bus'))
      ? process.env
      : { ...process.env, XDG_RUNTIME_DIR: RUNTIME_DIR_STANDARD };
  // .what = run one command within a bound, its output read as text
  const runWithin = ({ cmd, args: cmdArgs, timeoutMs }) =>
    childProcess.spawnSync(cmd, cmdArgs, { encoding: 'utf8', timeout: timeoutMs, env: busEnv });
  // .what = the one bound on each call to the manager or the kernel, and on each wait
  const CALL_BOUND_MS = 5000;
  const CALL_BOUND_SAID = `${CALL_BOUND_MS / 1000}s`;

  // .what = the outcome of one bounded call, as one of three kinds
  //           ok      it exited 0
  //           slow    it ran past its bound: the box is loaded, not wrong
  //           failed  it exited non-zero, or never ran; `said` names why
  // .why  = a caller reads the kind, never a bare status, so a slow call can never fall
  //   into the failed bucket by omission — a slow manager or kernel must not stop a run
  const asCallOutcome = (result) => {
    const said = `${result.stderr || ''}${result.error ? result.error.message : ''}`.trim();
    if (result.status === 0) return { kind: 'ok', stdout: result.stdout || '', said };
    if (result.error instanceof Error && result.error.code === 'ETIMEDOUT')
      return { kind: 'slow', stdout: '', said };
    return { kind: 'failed', stdout: result.stdout || '', said: said || `exited ${result.status}` };
  };

  // .what = run one command within the one call bound, read as an outcome kind
  const run = ({ cmd, args: cmdArgs }) =>
    asCallOutcome(runWithin({ cmd, args: cmdArgs, timeoutMs: CALL_BOUND_MS }));

  // .what = a file's text, or null where the file is absent
  const getOneFileText = (file) => {
    try {
      return fs.readFileSync(file, 'utf8');
    } catch (error) {
      if (!isAbsentError(error)) throw error;
      return null;
    }
  };

  // .what = the slot table the bundle declared: [{ name, cpus }]
  const getAllSlots = () => {
    const text = getOneFileText(SLOTS_FILE);
    if (text === null) {
      say([
        `   ✋ ConstraintError: ${SLOTS_FILE} is absent, so this jest run has no slot to take`,
        '      ⇒ the preload is present but the slot table is not: a half-done apply',
        '      ⇒ jest did not start, so no run went unbound',
        `      fix: ${FIX_APPLY}`,
      ]);
      process.exit(2);
    }
    const slots = text
      .split('\n')
      .map((line) => line.trim().split(/\s+/))
      .filter((cols) => cols.length === 2)
      .map(([name, cpus]) => ({ name, cpus }));
    if (slots.length === 0) {
      say([
        `   ✋ ConstraintError: ${SLOTS_FILE} names no slot, so this jest run has no slot to take`,
        '      ⇒ the table is empty or hand-edited; each line must read `<scope name> <cpus>`',
        '      ⇒ jest did not start, so no run went unbound',
        `      fix: ${FIX_APPLY}`,
      ]);
      process.exit(2);
    }
    return slots;
  };

  // .what = the cpus a block like `28-31` or `0,2-3` names, one number each
  // .why  = the one reader of the cpu-list grammar; the count and the key derive from it
  const asCpuList = (cpus) =>
    cpus.split(',').flatMap((part) => {
      const [lo, hi = lo] = part.split('-');
      return Array.from({ length: Number(hi) - Number(lo) + 1 }, (_, i) => Number(lo) + i);
    });

  // .what = how many cpus a block like `28-31` or `0` names
  const getOneCpuCount = (cpus) => asCpuList(cpus).length;

  // .what = the cpus a block names, as one sorted key
  // .why  = two blocks that name the same cpus compare equal, whatever their form
  const asCpuSetKey = (cpus) => [...asCpuList(cpus)].sort((x, y) => x - y).join(',');

  // .what = this process's own cgroup v2 path, or null where the box has no unified
  //         hierarchy (cgroup v1 names no `0::` line)
  const getOneOwnCgroup = () => {
    const line = (getOneFileText('/proc/self/cgroup') ?? '').split('\n').find((each) => each.startsWith('0::'));
    return line === undefined ? null : line.slice('0::'.length);
  };

  const slots = getAllSlots();

  // .what = does this process carry the bound its marker names?
  // .why  = the marker rides the env, and env outlives the bound: a process a test left
  //   behind can pass it to a shell that sits outside test.slice and is pinned to no
  //   slot. so the marker is honored only where the process proves it. the marker
  //   has two shapes, one proof each:
  //     <scope name>        set by a scope run: proven where this process sits in test.slice
  //     <slot name>-pinned  set by a run outside the slice whose pin landed: proven by a
  //                         pin on that slot's cpus. a run whose pin did not land sets none
  const isMarkerProven = ({ marker }) => {
    if ((getOneOwnCgroup() ?? '').includes(`/${SLICE}/`)) return true;
    if (!marker.endsWith('-pinned')) return false;
    const allowed = /Cpus_allowed_list:\s*(\S+)/.exec(getOneFileText('/proc/self/status') ?? '');
    const slotNamed = slots.find((slot) => slot.name === marker.slice(0, -'-pinned'.length));
    return allowed !== null && slotNamed !== undefined && asCpuSetKey(slotNamed.cpus) === asCpuSetKey(allowed[1]);
  };

  // .what = size the parallelism read jest asks for to the slot's cores, on every node
  // .why  = the worker count must never rest on taskset alone: a slow or failed pin
  //   would leave jest to read all of the box's cores, the incident's own 35 workers.
  //   so the count is bound here, by a field, and the pin only places the workers
  // ⚠️ jest 29 and 30 each read `require('os').availableParallelism` at call time
  //    (`(0, _os().availableParallelism)()`), after this file runs, so a definition
  //    here reaches it, on a node that has the function and on one that lacks it
  const setOsParallelismToSlot = ({ cpus }) => {
    const os = require('os');
    os.availableParallelism = () => getOneCpuCount(cpus);
  };

  // .what = the slot a marker names: `<slot>`, `<slot>-g<N>`, `<slot>-o<pid>…`, `<slot>-pinned`
  const getOneSlotOfMarker = ({ marker }) =>
    slots.find((slot) => marker === slot.name || marker.startsWith(`${slot.name}-`));

  // a jest inside a run rides its parent's slot: it must never wait on its own parent.
  //   it still sizes its own worker count to that slot, since its parent's pin may be
  //   absent (a slow taskset) and an old node reads every box cpu. a marker this
  //   process cannot prove is dropped, and the run takes a slot of its own
  if (process.env.GROVE_TESTBOUND_SLOT) {
    const marker = process.env.GROVE_TESTBOUND_SLOT;
    const slotRidden = getOneSlotOfMarker({ marker });
    if (slotRidden && isMarkerProven({ marker })) return setOsParallelismToSlot({ cpus: slotRidden.cpus });
    delete process.env.GROVE_TESTBOUND_SLOT;
  }

  // .what = the worker count jest will read, for the one status line
  // .why "by jest's default": the pin sets what jest's default reads; a repo config's
  //   own maxWorkers sizes the pool apart from it, and the preload cannot see that, so
  //   the label names the default and never claims the count. the default itself is
  //   cores - 1, or half the cores under --watch / --watchAll
  const isWorkersFlag = (a) =>
    a === '-w' || a.startsWith('-w=') || a === '--maxWorkers' || a.startsWith('--maxWorkers=');
  const isWatchFlag = (a) => a === '--watch' || a === '--watchAll';
  const getOneWorkersLabel = (cpus) => {
    if (args.some((a) => a === '-i' || a === '--runInBand')) return '1 worker';
    if (args.some(isWorkersFlag)) return 'workers per its own flag';
    const cores = getOneCpuCount(cpus);
    const workers = Math.max(1, args.some(isWatchFlag) ? Math.floor(cores / 2) : cores - 1);
    return `${workers} worker${workers === 1 ? '' : 's'} by jest's default`;
  };

  // .what = the user manager's cgroup root: `.../user@<uid>.service`
  // ⚠️ read from this process's own cgroup only where it sits under the manager (a
  //    crew seat). a shell from a login session sits in `session-N.scope`, and one
  //    with no session in sshd's own cgroup — neither is the manager's, so the
  //    standard path for this uid answers there
  // .returns null where the box has no unified cgroup v2 hierarchy [a002]: no slice,
  //   no scope, and no count could be read there, so the run takes the pinned path.
  //   unified = a `0::` line for this process AND a v2 root at /sys/fs/cgroup — the
  //   root the verify reads (`cgroup2fs`). a hybrid box has the line, not the root
  const getOneManagerCgroup = () => {
    const uid = process.getuid();
    const cg = getOneOwnCgroup();
    if (cg === null || !fs.existsSync('/sys/fs/cgroup/cgroup.controllers')) return null;
    const own = new RegExp(`^(.*/user@${uid}\\.service)(/|$)`).exec(cg);
    if (own) return path.join('/sys/fs/cgroup', own[1]);
    return path.join('/sys/fs/cgroup/user.slice', `user-${uid}.slice`, `user@${uid}.service`);
  };
  const managerCgroup = getOneManagerCgroup();
  const getOneScopeDir = (name) => path.join(managerCgroup, SLICE, `${name}.scope`);

  // ⚠️ a scope lives while ANY process lives in it, so a child a test leaves
  //    behind (a detached tunnel, a crash handler) would keep its slot forever.
  //    so a slot is busy only while a jest RUN lives in one of its scopes; a
  //    scope left only to strays keeps them, still capped, and the slot moves
  //    on to its next generation name
  const GENERATION_MAX = 20;

  // .what = the scope-name grammar of a slot, as one encode/decode pair:
  //           <slot>              its own name
  //           <slot>-g<N>         its Nth name, past scopes left to strays
  //           <slot>-o<pid>[-<i>] an overflow run that shares its cores
  // .why  = the builders and the reader of live names must agree; one pair keeps them so
  const asScopeName = ({ slot, generation = 0, overflowPid = null, retry = 0 }) => {
    if (overflowPid !== null) return `${slot.name}-o${overflowPid}${retry === 0 ? '' : `-${retry}`}`;
    return generation === 0 ? slot.name : `${slot.name}-g${generation}`;
  };
  const isScopeOfSlot = ({ slot, entryName }) =>
    new RegExp(`^${slot.name.replace(/[.*+?^${}()|[\]\\]/g, '\\$&')}(-g\\d+|-o\\d+(-\\d+)?)?\\.scope$`).test(entryName);

  // .what = the scope names one slot may take, in order: its own, then -g1, -g2, …
  const getAllScopeNames = (slot) =>
    Array.from({ length: GENERATION_MAX }, (_, generation) => asScopeName({ slot, generation }));

  // .what = the pids in a scope; null where the scope is gone
  const getAllScopePids = (scopeName) => {
    const text = getOneFileText(path.join(getOneScopeDir(scopeName), 'cgroup.procs'));
    return text === null ? null : text.split('\n').filter(Boolean);
  };

  // .what = is this error a process that seals its /proc links from its own uid?
  // ⚠️ a process that marks itself non-dumpable (`op daemon`, ssh-agent, gpg-agent)
  //    has its cwd link owned by root, so a read by camper fails EACCES. a jest run
  //    never seals itself, so such a pid is a stray, never a run
  const isSealedError = (error) =>
    error instanceof Error && ['EACCES', 'EPERM'].includes(error.code);

  // .what = does one arg of a pid's argv name jest's bin, from that pid's cwd?
  const isJestBinArg = ({ cwd, arg }) => {
    try {
      return JEST_BIN.test(fs.realpathSync(path.resolve(cwd, arg)));
    } catch (error) {
      // the arg names no file: a flag's value, a module name (`-r ts-node/register`)
      if (!isAbsentError(error) && !isSealedError(error)) throw error;
      return false;
    }
  };

  // .what = is this pid a jest run's own entry, not a worker and not a stray?
  // .why  = every non-flag arg is tried, never the first alone: node's own flags take
  //   values (`-r ts-node/register`, `--require dotenv/config`), and a guess at the
  //   first would read a live run as a stray, so the next run would take its cores
  const isJestRunPid = (pid) => {
    try {
      const argv = fs.readFileSync(`/proc/${pid}/cmdline`, 'utf8').split('\0');
      const cwd = fs.readlinkSync(`/proc/${pid}/cwd`);
      return argv.slice(1).some((arg) => arg && !arg.startsWith('-') && isJestBinArg({ cwd, arg }));
    } catch (error) {
      // the pid can exit between two reads, or it is sealed
      if (!isAbsentError(error) && !isSealedError(error)) throw error;
      return false;
    }
  };

  // .what = the jest run's pid in a scope, or null where none lives there
  const getOneJestPidIn = (scopeName) =>
    (getAllScopePids(scopeName) ?? []).find((pid) => isJestRunPid(pid)) ?? null;

  // .what = is this scope left only to strays: processes live there, and no jest run?
  // .why  = an EMPTY scope is not stray-only: a run may have just taken it, before
  //         the manager moved its pid in. that reads as busy, and frees in a poll
  const isScopeLeftToStrays = (scopeName) => {
    const pids = getAllScopePids(scopeName);
    return pids !== null && pids.length > 0 && getOneJestPidIn(scopeName) === null;
  };

  // .what = every live scope on a slot's cores: its own names, -g<N>, and overflow -o<pid>
  const getAllLiveScopeNames = (slot) => {
    // no unified hierarchy: no scope can live, so none is counted
    if (managerCgroup === null) return [];
    try {
      return fs
        .readdirSync(path.join(managerCgroup, SLICE))
        .filter((entryName) => isScopeOfSlot({ slot, entryName }))
        .map((entryName) => entryName.slice(0, -'.scope'.length));
    } catch (error) {
      if (!isAbsentError(error)) throw error;
      return [];
    }
  };

  // .what = how many jest runs live on a slot's cores right now
  const getOneRunCount = (slot) =>
    getAllLiveScopeNames(slot).filter((name) => getOneJestPidIn(name) !== null).length;

  // .what = the jest runs on a slot's cores, for the overflow line: scope · pid · age · cwd
  const getAllSlotRunsSaid = (slot) =>
    getAllLiveScopeNames(slot).flatMap((scopeName) => {
      const pid = getOneJestPidIn(scopeName);
      if (!pid) return [];
      try {
        const age = Date.now() - fs.statSync(`/proc/${pid}`).ctimeMs;
        const cwd = asHomeShort(fs.readlinkSync(`/proc/${pid}/cwd`));
        return [`${scopeName} · pid ${pid} · ${asDuration(age)} · ${cwd}`];
      } catch (error) {
        // the run can exit between two reads; that is the one expected miss
        if (!isAbsentError(error)) throw error;
        return [];
      }
    });

  // .what = does the user manager answer on its bus? polled within the one call bound
  // .why  = a mute manager can be one that is still at start; past the bound it is no
  //   answer. the bound is one deadline across every try, so a bus that hangs costs one
  //   bound, not one a try
  const isManagerAnswered = () => {
    const deadline = Date.now() + CALL_BOUND_MS;
    while (Date.now() < deadline) {
      const timeoutMs = Math.max(100, Math.min(1000, deadline - Date.now()));
      const call = asCallOutcome(runWithin({ cmd: 'systemctl', args: ['--user', 'show-environment'], timeoutMs }));
      if (call.kind === 'ok') return true;
      if (Date.now() < deadline) sleep(Math.min(500, Math.max(0, deadline - Date.now())));
    }
    return false;
  };

  // .what = ask the user manager for one scope, with this pid inside it
  // .returns { kind: 'taken' | 'busy' | 'slow' | 'refused', said }
  //   a slow manager neither took nor refused: the caller sends the run down the pinned
  //   path, as on a mute one — a manager under page-in pressure can answer the first
  //   poll and then stall, and a run must never stop on it
  const setScopeStarted = (scopeName) => {
    const call = run({ cmd: 'busctl', args: [
      '--user',
      'call',
      'org.freedesktop.systemd1',
      '/org/freedesktop/systemd1',
      'org.freedesktop.systemd1.Manager',
      'StartTransientUnit',
      'ssa(sv)a(sa(sv))',
      `${scopeName}.scope`,
      'fail',
      '5',
      // a worker the kernel kills for ram must not stop the run: the default
      //   OOMPolicy=stop sends jest a SIGTERM, so it dies before it can say why
      'OOMPolicy',
      's',
      'continue',
      'PIDs',
      'au',
      '1',
      String(process.pid),
      'Slice',
      's',
      SLICE,
      'CollectMode',
      's',
      'inactive-or-failed',
      'Description',
      's',
      `jest in ${asHomeShort(process.cwd())}`,
      '0',
    ] });
    if (call.kind === 'ok') return { kind: 'taken', said: '' };
    if (call.kind === 'slow') return { kind: 'slow', said: call.said };
    // busy is read from the scope's own cgroup, never from the manager's words alone: a
    //   reworded systemd must not turn a busy slot into a refusal that stops the run.
    //   the words stay as a second signal, for a unit loaded with no live cgroup
    if (getAllScopePids(scopeName) !== null) return { kind: 'busy', said: call.said };
    if (/already exists|already loaded|has a fragment/i.test(call.said)) return { kind: 'busy', said: call.said };
    return { kind: 'refused', said: call.said };
  };

  // .what = take a slot: its first scope name that is free, past each one left to strays
  // .returns { kind: 'taken', scopeName } | { kind: 'slow' } | { kind: 'busy' }
  //          | { kind: 'refused', scopeName, said } — busy when a jest run has the slot,
  //          or every name is left to strays: the run then overflows. data only; the
  //          main flow alone decides what each kind does to the run
  const setSlotTaken = (slot) => {
    for (const scopeName of getAllScopeNames(slot)) {
      const outcome = setScopeStarted(scopeName);
      if (outcome.kind === 'taken') return { kind: 'taken', scopeName };
      if (outcome.kind === 'slow') return { kind: 'slow' };
      if (outcome.kind === 'refused') return { kind: 'refused', scopeName, said: outcome.said };
      if (!isScopeLeftToStrays(scopeName)) return { kind: 'busy' };
      // only strays live there: they keep their scope; the slot moves to its next name
    }
    return { kind: 'busy' };
  };

  // .what = take an overflow scope on a slot's cores, named for this pid
  // .why  = a pid is unique while it lives, so the name is free; a stray of an
  //         older run with this pid may still sit in it, so a suffix steps past
  // .returns { kind: 'taken', scopeName } | { kind: 'slow' } | { kind: 'refused', scopeName, said }
  //          — data only; the main flow alone decides what each kind does to the run
  const setOverflowTaken = (slot) => {
    for (let i = 0; i < GENERATION_MAX; i++) {
      const scopeName = asScopeName({ slot, overflowPid: process.pid, retry: i });
      const outcome = setScopeStarted(scopeName);
      if (outcome.kind === 'taken') return { kind: 'taken', scopeName };
      if (outcome.kind === 'slow') return { kind: 'slow' };
      if (outcome.kind === 'refused') return { kind: 'refused', scopeName, said: outcome.said };
    }
    return {
      kind: 'refused',
      scopeName: asScopeName({ slot, overflowPid: process.pid }),
      said: `all ${GENERATION_MAX} overflow names for pid ${process.pid} are taken`,
    };
  };

  // .what = wait, within the one call bound, until the manager has moved this pid in
  const awaitScopeEntered = (scopeName) => {
    const deadline = Date.now() + CALL_BOUND_MS;
    while (Date.now() < deadline) {
      if ((getOneOwnCgroup() ?? '').includes(`/${SLICE}/${scopeName}.scope`)) return true;
      sleep(50);
    }
    return false;
  };

  // .what = say why, then stop jest before it starts — the one exit past the gates
  const setRunStopped = ({ lines }) => {
    say([...lines, `      read why: rhx grove.provision --what 1.6.8.testbound --mode plan`, `      fix: ${FIX_APPLY}`]);
    process.exit(1);
  };

  // .what = say the manager refused this scope, then stop jest before it runs unbound
  const sayRefused = ({ scopeName, said }) =>
    setRunStopped({
      lines: [
        `   💥 MalfunctionError: the user manager refused to start ${scopeName}.scope for pid ${process.pid}`,
        `      ⇒ it said: ${said.split('\n')[0]}`,
        '      ⇒ jest did not start, so no run went unbound',
      ],
    });

  // .what = the slot with the fewest live jest runs — read from the cgroup files alone
  // .why  = a tie breaks by this pid, never to the first slot: two runs that start at
  //   once read the same counts, since neither scope exists yet. by pid, most such pairs
  //   spread with no coordination; a pair whose pids share a remainder still meet
  const getOneSlotLeastRun = () => {
    const counted = Array.from(slots, (slot) => ({ slot, runs: getOneRunCount(slot) }));
    const fewest = counted.reduce((min, each) => Math.min(min, each.runs), Infinity);
    const tied = counted.filter((each) => each.runs === fewest);
    return tied[process.pid % tied.length].slot;
  };

  // .what = start the run pinned to a slot's cores, outside test.slice, and say why
  // .why  = a mute, slow, or absent manager never stops a run: its worker count is
  //   bound and its memory is not. said, never silent
  // .note = `slot` is the slot of a scope the manager took but never moved this pid
  //   into: a late move lands the run there, so its pin must name the same cores
  const setRunPinnedOutsideSlice = ({ cause, slot = null }) => {
    const slotPinned = slot ?? getOneSlotLeastRun();
    const pinned = run({ cmd: 'taskset', args: ['-a', '-cp', slotPinned.cpus, String(process.pid)] });
    // the marker says what it proves: a pin. a run whose pin did not land carries none,
    //   so a nested jest of it takes the gate itself rather than ride an unproven mark
    if (pinned.kind === 'ok') process.env.GROVE_TESTBOUND_SLOT = `${slotPinned.name}-pinned`;
    setOsParallelismToSlot({ cpus: slotPinned.cpus });
    say([
      `   🌙 testbound: ${cause}, so this run starts outside ${SLICE}`,
      pinned.kind === 'ok'
        ? `      ⇒ pinned to ${slotPinned.name}'s cores ${slotPinned.cpus} · ${getOneWorkersLabel(slotPinned.cpus)} · memory not capped`
        : `      ⇒ not pinned (taskset ${pinned.kind}: ${pinned.said.split('\n')[0]}) · ${getOneWorkersLabel(slotPinned.cpus)}, sized to ${slotPinned.name} · memory not capped`,
      '      ⇒ a queue, a mute bus, or a slow one never stops a run',
      `      read why: rhx machine.journal.read --scope system --unit user@${process.getuid()}.service --since today`,
    ]);
    // no scope, so no oom count to read at exit: a red run says a ram kill is possible.
    //   a manager that moved this pid in late put it under the cap after all, so the
    //   line is said only where the run still sits outside the slice
    process.on('exit', (code) => {
      if (code === 0) return;
      if ((getOneOwnCgroup() ?? '').includes(`/${SLICE}/`)) return;
      say([
        `   🌙 testbound: this run exited ${code} with no ram cap, so a worker the kernel killed for ram reads as a test fault`,
        "      read why: rhx machine.journal.read --scope kernel --grep 'oom|killed' --since today",
      ]);
    });
  };
  const SLOW_CAUSE = `the user manager answered, then took more than ${CALL_BOUND_SAID} on the next call`;

  // no unified cgroup v2 hierarchy [a002]: no scope could cap the run
  if (managerCgroup === null)
    return setRunPinnedOutsideSlice({ cause: 'this box has no unified cgroup v2 hierarchy' });
  if (!isManagerAnswered())
    return setRunPinnedOutsideSlice({
      cause: `no user manager answers on ${busEnv.XDG_RUNTIME_DIR || '$XDG_RUNTIME_DIR'}/bus`,
    });

  // take a free slot; when every slot has a run, overflow at once — a queue never stops a run
  // the first slot that takes this run, and no further: each try may start a scope
  const slotFree = (() => {
    for (const slot of slots) {
      const taken = setSlotTaken(slot);
      if (taken.kind !== 'busy') return { ...taken, slot };
    }
    return null;
  })();
  // the policy, in one place: a slow call degrades to the pinned path; a refusal stops
  //   the run, said, so no run goes unbound (F12, F27). no leaf exits the process.
  //   a slow call may still land in the manager after its bound, so the pin names the
  //   slot of the scope it asked for: a late move then lands the run on its own cores
  if (slotFree?.kind === 'slow') return setRunPinnedOutsideSlice({ cause: SLOW_CAUSE, slot: slotFree.slot });
  if (slotFree?.kind === 'refused') return sayRefused(slotFree);
  const slotShared = slotFree ? null : getOneSlotLeastRun();
  const overflow = slotShared ? setOverflowTaken(slotShared) : null;
  if (overflow?.kind === 'slow') return setRunPinnedOutsideSlice({ cause: SLOW_CAUSE, slot: slotShared });
  if (overflow?.kind === 'refused') return sayRefused(overflow);
  const slotOfScope = slotFree ? slotFree.slot : slotShared;
  const slotTaken = { name: slotFree ? slotFree.scopeName : overflow.scopeName, cpus: slotOfScope.cpus };
  if (slotShared)
    say([
      `   🌙 testbound: every slot has a run, so this run shares ${slotShared.name}'s cores, at once`,
      ...getAllSlotRunsSaid(slotShared).map((said) => `      ⇒ ${said}`),
      `      ⇒ it runs in ${slotTaken.name}.scope, still in ${SLICE}; a queue never stops a run`,
      '      ⇒ each run on these cores is slower than alone; a timeout here may be load, not a fault',
    ]);

  // the manager accepted the scope but never moved this pid in: a slow manager, so the
  //   run takes the pinned path, on the cores of the scope it took — a late move then
  //   lands it on the cores it is pinned to; an empty scope collects on its own
  if (!awaitScopeEntered(slotTaken.name))
    return setRunPinnedOutsideSlice({
      cause: `the user manager took ${slotTaken.name}.scope but did not move pid ${process.pid} in within ${CALL_BOUND_SAID}`,
      slot: slotOfScope,
    });

  // ⚠️ the manager makes an implicit test.slice for any name, with no bounds — so a
  //    deleted unit file never refuses the scope. the cap the manager applied to the
  //    slice is the proof: an implicit slice reads MemoryMax=infinity
  const capShown = run({ cmd: 'systemctl', args: ['--user', 'show', SLICE, '-p', 'MemoryMax', '--value'] });
  const sliceMemoryMax = capShown.kind === 'ok' ? capShown.stdout.trim() || 'empty' : null;
  const capSaid =
    sliceMemoryMax === null ? 'its cap' : `MemoryMax=${Math.round(Number(sliceMemoryMax) / 1024 ** 3)}G`;
  // a read of the cap that never answered, slow or failed: the run is already in its
  //   scope, so it keeps it, and says the cap went unread — never "no cap", a cause
  //   the read did not see
  if (sliceMemoryMax === null)
    say([
      capShown.kind === 'slow'
        ? `   🌙 testbound: the user manager took more than ${CALL_BOUND_SAID} to say ${SLICE}'s cap, so the cap is unread`
        : `   🌙 testbound: the user manager could not say ${SLICE}'s cap (${capShown.said.split('\n')[0]}), so the cap is unread`,
      `      ⇒ the run keeps ${slotTaken.name}.scope; the plan proves the cap`,
      '      read why: rhx grove.provision --what 1.6.8.testbound --mode plan',
    ]);
  if (sliceMemoryMax !== null && !/^\d+$/.test(sliceMemoryMax))
    setRunStopped({
      lines: [
        `   💥 MalfunctionError: ${SLICE} carries no memory cap (MemoryMax = ${sliceMemoryMax})`,
        '      ⇒ its unit file is absent or unloaded, so the manager made an implicit slice with no bounds',
        '      ⇒ jest did not start, so no run went uncapped',
      ],
    });

  // pin every thread of this process; the workers fork later and inherit it
  const pin = run({ cmd: 'taskset', args: ['-a', '-cp', slotTaken.cpus, String(process.pid)] });
  // a pin that did not land, slow or failed: no bound breaks. the run keeps its scope,
  //   so test.slice still caps its cpu and ram, and its worker count stays sized to the
  //   slot below. so it degrades, said, and never blames the manager that took the scope
  if (pin.kind !== 'ok')
    say([
      pin.kind === 'slow'
        ? `   🌙 testbound: taskset took more than ${CALL_BOUND_SAID}, so this run is not pinned to cores ${slotTaken.cpus}`
        : `   🌙 testbound: taskset could not pin cores ${slotTaken.cpus} (${pin.said.split('\n')[0]}), so this run is not pinned`,
      `      ⇒ it keeps ${slotTaken.name}.scope, so ${SLICE} still caps its cpu and ram; its workers stay sized to the slot`,
      '      ⇒ a queue, a mute bus, or a slow one never stops a run',
    ]);

  // the marker: every child of this run — workers, a nested jest — rides this slot
  process.env.GROVE_TESTBOUND_SLOT = slotTaken.name;
  setOsParallelismToSlot({ cpus: slotTaken.cpus });

  say([
    `   • testbound: ${slotTaken.name} · cores ${slotTaken.cpus}${slotShared ? ' (shared)' : ''}${pin.kind !== 'ok' ? ' (unpinned)' : ''} · ${getOneWorkersLabel(slotTaken.cpus)} · ${SLICE} ✔`,
  ]);

  // at exit: name a ram kill, since jest's own crash text never says "ram"
  // ⚠️ a SIGKILL of the coordinator itself runs no exit hook, so jest's bare `Killed`
  //    is all the crew sees; `rhx testbound.slots.get` reads the scope's oom count
  const eventsFile = path.join(getOneScopeDir(slotTaken.name), 'memory.events');
  const getOneOomKillCount = () => {
    const match = /^oom_kill (\d+)$/m.exec(getOneFileText(eventsFile) ?? '');
    return match ? Number(match[1]) : 0;
  };
  // the other jest runs in the slice right now: they share the one cap, so a kill may
  //   be their load and not this run's; this run's own scope is the one subtracted.
  //   every crew run takes its scope from the one slot table, so the table's scopes
  //   are every run the cap counts
  const getOneOtherRunCount = () =>
    Math.max(0, slots.reduce((sum, slot) => sum + getOneRunCount(slot), 0) - 1);
  const oomAtStart = getOneOomKillCount();
  // a red run on shared cores: the crew decides "fault or load" at the red summary, so
  //   the load is named there too, not only in the header above the log
  process.on('exit', (code) => {
    if (code === 0 || !slotShared) return;
    if (getOneOomKillCount() - oomAtStart > 0) return; // the ram line below names it
    say([
      `   🌙 testbound: this run exited ${code} on cores it shared with another run`,
      '      ⇒ a timeout here may be load, not a fault; re-run once the other runs end',
      '      read why: rhx testbound.slots.get',
    ]);
  });
  process.on('exit', () => {
    const kills = getOneOomKillCount() - oomAtStart;
    if (kills <= 0) return;
    const others = getOneOtherRunCount();
    say([
      `   ✋ ConstraintError: a jest worker in ${slotTaken.name} was killed for ram, not for a test fault`,
      `      ⇒ ${SLICE} reached ${capSaid}; the kernel reaped ${kills} worker${kills === 1 ? '' : 's'} (oom_kill ${kills})`,
      others > 0
        ? `      ⇒ ${others} other jest run${others === 1 ? '' : 's'} share${others === 1 ? 's' : ''} this cap, so ${others === 1 ? 'its' : 'their'} load counts too`
        : '      ⇒ no other jest run is live now; a run that ended first may have shared the load',
      '      ⇒ the seats in claude.slice were not touched',
      '      read why: rhx testbound.slots.get',
      others > 0
        ? `      fix: re-run once the other run${others === 1 ? ' ends' : 's end'}, or with --maxWorkers=2`
        : '      fix: re-run with --maxWorkers=2, or split the heaviest suite',
    ]);
  });
})();
