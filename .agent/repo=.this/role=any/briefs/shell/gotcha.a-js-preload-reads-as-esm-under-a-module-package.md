# gotcha: a `.js` preload reads as esm under a `"type": "module"` package

## .what

node picks a `.js` file's module kind from the nearest `package.json` above it. under
`"type": "module"`, a `.js` loaded by `NODE_OPTIONS --require` is esm, and its first
`require(...)` throws `ReferenceError: require is not defined`.

⇒ **a preload's kind then rides on where it sits, not on what it says.** the same bytes are
CommonJS in `~/.local/share/…` and esm in a checkout whose root says `"type": "module"` —
this repo's does.

## .the fix

name it `.cjs`. node reads a `.cjs` as CommonJS under any package. never lean on the
install dir to lack a `package.json`.

## .why a start check did not see it

📜 measured 2026-11-30, `1.6.8.testbound`. the preload returns at a first cheap gate for every
non-jest node. so `node -e 0`, `claude`, and `rhx` all started green under it, from the
checkout, while every real jest would have died at line 23.

⇒ **a clamp for a preload must drive the code PAST its first gate**, or it proves only that the
file parses. `prove.testbound-spares-every-start` now runs a fake jest bin with `--listTests`
and a jest-named file that is not jest's bin; both went red on `.js` and green on `.cjs`.

## .see also

- `evidence/gotcha.a-check-that-cries-wolf-gets-silenced` — the adjacent shape: a check that
  reads green while blind to the defect
- `grove/provision/rule.require.prove-changes-on-a-grove` — what counts as proof
