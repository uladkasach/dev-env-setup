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

  // a jest inside a run rides its parent's slot: it must never wait on its own parent
  if (process.env.GROVE_TESTBOUND_SLOT) return;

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

  const say = (lines) => fs.writeSync(2, `${lines.join('\n')}\n`);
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
  // .what = run one command, bounded at 5s, its output read as text
  const run = ({ cmd, args: cmdArgs }) =>
    childProcess.spawnSync(cmd, cmdArgs, { encoding: 'utf8', timeout: 5000, env: busEnv });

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

  // .what = how many cpus a block like `28-31` or `0` names
  const getOneCpuCount = (cpus) =>
    cpus
      .split(',')
      .map((part) => part.split('-').map(Number))
      .reduce((sum, [a, b]) => sum + ((b ?? a) - a + 1), 0);

  // .what = give an old node the parallelism read jest asks for, sized to the pin
  // ⚠️ jest sizes its pool by `os.availableParallelism()` where node has it (≥ 18.14),
  //    else by `os.cpus().length`, which ignores affinity: 35 workers on 4 cores. jest
  //    reads the `os` module's own field at call time, after this file runs, so a
  //    definition here reaches it. a node that has the function is left untouched
  const setOsParallelismToPin = ({ cpus }) => {
    const os = require('os');
    if (typeof os.availableParallelism === 'function') return;
    os.availableParallelism = () => getOneCpuCount(cpus);
  };

  // .what = the worker count jest will read, for the one status line
  const getOneWorkersLabel = (cpus) => {
    if (args.some((a) => a === '-i' || a === '--runInBand')) return '1 worker';
    const flag = args.find((a) => a.startsWith('--maxWorkers') || a.startsWith('-w'));
    if (flag) return 'workers per its own flag';
    const workers = Math.max(1, getOneCpuCount(cpus) - 1);
    return `${workers} worker${workers === 1 ? '' : 's'}`;
  };

  // .what = the user manager's cgroup root: `.../user@<uid>.service`
  // ⚠️ read from this process's own cgroup only where it sits under the manager (a
  //    crew seat). a shell from a login session sits in `session-N.scope`, and one
  //    with no session in sshd's own cgroup — neither is the manager's, so the
  //    standard path for this uid answers there
  const getOneManagerCgroup = () => {
    const uid = process.getuid();
    const line = fs.readFileSync('/proc/self/cgroup', 'utf8').trim().split('\n').pop();
    const cg = line.slice(line.indexOf('::') + 2);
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

  // .what = the scope names one slot may take, in order: its own, then -g1, -g2, …
  const getAllScopeNames = (slot) =>
    Array.from({ length: GENERATION_MAX }, (_, g) => (g === 0 ? slot.name : `${slot.name}-g${g}`));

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

  // .what = is this pid a jest run's own entry, not a worker and not a stray?
  const isJestRunPid = (pid) => {
    try {
      const argv = fs.readFileSync(`/proc/${pid}/cmdline`, 'utf8').split('\0');
      const entryArg = argv.slice(1).find((arg) => arg && !arg.startsWith('-'));
      if (!entryArg) return false;
      const cwd = fs.readlinkSync(`/proc/${pid}/cwd`);
      return JEST_BIN.test(fs.realpathSync(path.resolve(cwd, entryArg)));
    } catch (error) {
      // the pid can exit between two reads, its arg names no file, or it is sealed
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
    const own = new RegExp(`^${slot.name.replace(/[.*+?^${}()|[\]\\]/g, '\\$&')}(-g\\d+|-o\\d+(-\\d+)?)?\\.scope$`);
    try {
      return fs
        .readdirSync(path.join(managerCgroup, SLICE))
        .filter((entryName) => own.test(entryName))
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

  // .what = does the user manager answer on its bus? polled up to 5s
  // .why  = a mute manager can be one that is still at start; past 5s it is no answer
  const isManagerAnswered = () => {
    for (let i = 0; i < 10; i++) {
      if (run({ cmd: 'systemctl', args: ['--user', 'show-environment'] }).status === 0) return true;
      sleep(500);
    }
    return false;
  };

  // .what = ask the user manager for one scope, with this pid inside it
  // .returns 'taken' | 'busy' | the manager's refusal text
  const setScopeStarted = (scopeName) => {
    const result = run({ cmd: 'busctl', args: [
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
    if (result.status === 0) return 'taken';
    const said = `${result.stderr || ''}${result.error ? result.error.message : ''}`.trim();
    if (/already exists|already loaded|has a fragment/i.test(said)) return 'busy';
    return said || `busctl exited ${result.status}`;
  };

  // .what = take a slot: its first scope name that is free, past each one left to strays
  // .returns the scope name taken, or null when a jest run has the slot (or every
  //          name is left to strays — then the run overflows, as it would on a busy slot)
  const setSlotTaken = (slot) => {
    for (const scopeName of getAllScopeNames(slot)) {
      const outcome = setScopeStarted(scopeName);
      if (outcome === 'taken') return scopeName;
      if (outcome !== 'busy') sayRefused({ scopeName, said: outcome });
      if (!isScopeLeftToStrays(scopeName)) return null;
      // only strays live there: they keep their scope; the slot moves to its next name
    }
    return null;
  };

  // .what = take an overflow scope on a slot's cores, named for this pid
  // .why  = a pid is unique while it lives, so the name is free; a stray of an
  //         older run with this pid may still sit in it, so a suffix steps past
  const setOverflowTaken = (slot) => {
    for (let i = 0; i < GENERATION_MAX; i++) {
      const scopeName = `${slot.name}-o${process.pid}${i === 0 ? '' : `-${i}`}`;
      const outcome = setScopeStarted(scopeName);
      if (outcome === 'taken') return scopeName;
      if (outcome !== 'busy') sayRefused({ scopeName, said: outcome });
    }
    return sayRefused({
      scopeName: `${slot.name}-o${process.pid}`,
      said: `all ${GENERATION_MAX} overflow names for pid ${process.pid} are taken`,
    });
  };

  // .what = wait until the manager has moved this pid into the scope
  const awaitScopeEntered = (scopeName) => {
    for (let i = 0; i < 100; i++) {
      const cg = fs.readFileSync('/proc/self/cgroup', 'utf8');
      if (cg.includes(`/${SLICE}/${scopeName}.scope`)) return true;
      sleep(50);
    }
    return false;
  };

  // .what = say the manager refused this scope, then stop jest before it runs unbound
  const sayRefused = ({ scopeName, said }) => {
    say([
      `   💥 MalfunctionError: the user manager refused to start ${scopeName}.scope for pid ${process.pid}`,
      `      ⇒ it said: ${said.split('\n')[0]}`,
      '      ⇒ jest did not start, so no run went unbound',
      `      read why: rhx grove.provision --what 1.6.8.testbound --mode plan`,
      `      fix:      ${FIX_APPLY}`,
    ]);
    process.exit(1);
  };

  const slots = getAllSlots();

  // .what = the slot with the fewest live jest runs — read from the cgroup files alone
  const getOneSlotLeastRun = () =>
    slots
      .map((slot) => ({ slot, runs: getOneRunCount(slot) }))
      .reduce((least, each) => (each.runs < least.runs ? each : least)).slot;

  // a mute manager never stops a run: jest starts pinned to a slot's cores, with no
  // scope, so its worker count is bound and its memory is not. said, never silent
  if (!isManagerAnswered()) {
    const slotPinned = getOneSlotLeastRun();
    const pinned = run({ cmd: 'taskset', args: ['-a', '-cp', slotPinned.cpus, String(process.pid)] });
    process.env.GROVE_TESTBOUND_SLOT = `${slotPinned.name}-nobus`;
    if (pinned.status === 0) setOsParallelismToPin({ cpus: slotPinned.cpus });
    say([
      `   🌙 testbound: no user manager answers on ${busEnv.XDG_RUNTIME_DIR || '$XDG_RUNTIME_DIR'}/bus, so this run starts outside ${SLICE}`,
      pinned.status === 0
        ? `      ⇒ pinned to ${slotPinned.name}'s cores ${slotPinned.cpus} · ${getOneWorkersLabel(slotPinned.cpus)} · memory not capped`
        : `      ⇒ not pinned either (taskset said: ${(pinned.stderr || '').trim().split('\n')[0]}); jest picks its own workers`,
      '      ⇒ a queue or a mute bus never stops a run',
      `      read why: rhx machine.journal.read --scope system --unit user@${process.getuid()}.service --since today`,
    ]);
    return;
  }

  // take a free slot; when every slot has a run, overflow at once — a queue never stops a run
  // the first slot that takes this run, and no further: each try may start a scope
  const slotFree = (() => {
    for (const slot of slots) {
      const scopeName = setSlotTaken(slot);
      if (scopeName) return { slot, scopeName };
    }
    return null;
  })();
  const slotShared = slotFree
    ? null
    : slots
        .map((slot) => ({ slot, runs: getOneRunCount(slot) }))
        .reduce((least, each) => (each.runs < least.runs ? each : least)).slot;
  const slotTaken = slotFree
    ? { name: slotFree.scopeName, cpus: slotFree.slot.cpus }
    : { name: setOverflowTaken(slotShared), cpus: slotShared.cpus };
  if (slotShared)
    say([
      `   🌙 testbound: every slot has a run, so this run shares ${slotShared.name}'s cores, at once`,
      ...getAllSlotRunsSaid(slotShared).map((said) => `      ⇒ ${said}`),
      `      ⇒ it runs in ${slotTaken.name}.scope, still in ${SLICE}; a queue never stops a run`,
    ]);

  if (!awaitScopeEntered(slotTaken.name))
    sayRefused({
      scopeName: slotTaken.name,
      said: `pid ${process.pid} never appeared in ${slotTaken.name}.scope within 5s`,
    });

  // ⚠️ the manager makes an implicit test.slice for any name, with no bounds — so a
  //    deleted unit file never refuses the scope. the cap the manager applied to the
  //    slice is the proof: an implicit slice reads MemoryMax=infinity
  const getOneSliceMemoryMax = () => {
    const shown = run({ cmd: 'systemctl', args: ['--user', 'show', SLICE, '-p', 'MemoryMax', '--value'] });
    if (shown.status !== 0) return `unread (systemctl exited ${shown.status})`;
    return (shown.stdout || '').trim() || 'empty';
  };
  const sliceMemoryMax = getOneSliceMemoryMax();
  if (!/^\d+$/.test(sliceMemoryMax)) {
    say([
      `   💥 MalfunctionError: ${SLICE} carries no memory cap (MemoryMax = ${sliceMemoryMax})`,
      '      ⇒ its unit file is absent or unloaded, so the manager made an implicit slice with no bounds',
      '      ⇒ jest did not start, so no run went uncapped',
      `      read why: rhx grove.provision --what 1.6.8.testbound --mode plan`,
      `      fix:      ${FIX_APPLY}`,
    ]);
    process.exit(1);
  }

  // pin every thread of this process; the workers fork later and inherit it
  const pin = run({ cmd: 'taskset', args: ['-a', '-cp', slotTaken.cpus, String(process.pid)] });
  if (pin.status !== 0)
    sayRefused({
      scopeName: slotTaken.name,
      said: `taskset could not pin cores ${slotTaken.cpus}: ${(pin.stderr || '').trim()}`,
    });

  // the marker: every child of this run — workers, a nested jest — rides this slot
  process.env.GROVE_TESTBOUND_SLOT = slotTaken.name;
  setOsParallelismToPin({ cpus: slotTaken.cpus });

  say([
    `   • testbound: ${slotTaken.name} · cores ${slotTaken.cpus}${slotShared ? ' (shared)' : ''} · ${getOneWorkersLabel(slotTaken.cpus)} · ${SLICE} ✔`,
  ]);

  // at exit: name a ram kill, since jest's own crash text never says "ram"
  const eventsFile = path.join(getOneScopeDir(slotTaken.name), 'memory.events');
  const getOneOomKillCount = () => {
    const match = /^oom_kill (\d+)$/m.exec(getOneFileText(eventsFile) ?? '');
    return match ? Number(match[1]) : 0;
  };
  const oomAtStart = getOneOomKillCount();
  process.on('exit', () => {
    const kills = getOneOomKillCount() - oomAtStart;
    if (kills <= 0) return;
    say([
      `   ✋ ConstraintError: a jest worker in ${slotTaken.name} was killed for ram, not for a test fault`,
      `      ⇒ ${SLICE} reached MemoryMax=${Math.round(Number(sliceMemoryMax) / 1024 ** 3)}G; the kernel reaped ${kills} worker${kills === 1 ? '' : 's'} (oom_kill ${kills})`,
      '      ⇒ the seats in claude.slice were not touched',
      '      read why: rhx testbound.slots.get',
      '      fix:      re-run with --maxWorkers=2, or split the heaviest suite',
    ]);
  });
})();
