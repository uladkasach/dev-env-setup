# F16 — the node shim exits 127 under a ✋ header

## .the fork

r2 nitpick.2: the shim prints `✋ ConstraintError: no node on PATH past the testbound shim`, then exits 127,
not 2.

- (a) exit 2, per `rule.require.exit-code-semantics`
- (b) exit 127: the shim stands in for `node`, and a shell that finds no `node` exits 127

## .taken: (b)

the shim's caller is any program that ran `node`: npm, a shebang, a skill. each already reads 127 as
"command not found", which is what the shim found. an exit 2 would read as node's own "bad usage". the ✋
header still names who fixes it: the caller installs node. a comment beside the exit says so.

## .rework

clean: one line.

## .confidence: 80%

## .where

`src/grove.provision/1.system/1.6.procs/1.6.8.testbound/_.sh`, `shim_text`

## .verdict

ruled: kept (director review, clean rework), seed S19; taste goes to the commander at the pr
