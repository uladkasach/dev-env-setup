# F11 — the undo is an opt-out the bundle converges to, and its apply is human only

- fork: peer review r1 (blockers 1 and 6) found the undo is a second writer on the preload and a second path to the box outside `grove.provision`. the cure is an opt-out marker (`~/.config/grove/testbound.optout`) that the bundle reads and converges to: the inert stub when the marker is present, the real preload when it is absent. two sub-forks:
  - (a) may a driver run `rhx testbound.del --mode apply`? `rule.require.optin-bundles-converge-to-their-flag` says a `del` the fenced party can run unprompted is a blocker: a crew could lift its own fence. the director, though, has twice ordered the driver to run the undo on a fire
  - (b) the undo becomes two commands, the marker and then the apply, since a family verb never drives the converge
- taken: (a) human only on apply: a tty, or `__I_AM_HUMAN=true` for a test. (b) two commands, and the second is a live apply, so it passes the director's gate as every apply does
- rework: clean — one guard line in `testbound.del.sh`
- confidence: 60%. low because it changes the undo the director has used twice: in a future fire, a driver can no longer lift the bound alone, and must hand the human two commands
- where: `.agent/repo=.this/role=any/skills/testbound.{get,set,del,operations}.sh`, `1.6.8.testbound/_.sh` (the marker and its one reader)
- verdict: kept as taken, by the director (seed S16). the apply of the undo is human only, two commands. the no-manager fallback (F12: jest starts pinned, never exits) removes the refusal class that once needed a driver's undo; a future fire is stopped by a human's apply, and the driver hands up the two commands
