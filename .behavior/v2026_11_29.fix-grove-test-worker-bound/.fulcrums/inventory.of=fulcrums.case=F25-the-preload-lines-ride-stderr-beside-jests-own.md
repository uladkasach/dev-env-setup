# F25 — the preload's lines ride stderr, beside jest's own

## .the fork

a pipeline that merges jest's streams (`jest --json 2>&1 | jq`) reads the preload's lines as part of its input. the preload could:
- (a) write to stderr, as it does
- (b) stay silent when it sees a machine-read flag (`--json`, `--outputFile`, `--ci`)

## .taken

(a). jest itself writes its progress and its `PASS`/`FAIL` lines to stderr, so a merged stream was never parse-safe. `--json` writes its report to stdout, and a pipeline that reads stdout alone stays untouched. (b) would hide the bound's status line from exactly the runs a crew cannot watch.

## .rework

clean: one flag check before `say`, no ripple.

## .confidence

80%. it rests on jest's own stderr output, read from jest's reporters, not on a play that passes `--json`.

## .where

`testbound.preload.cjs` · `say`; review i006 r010 nitpick.7

## .verdict

ruled: kept (director review, clean rework), seed S19; taste goes to the commander at the pr
