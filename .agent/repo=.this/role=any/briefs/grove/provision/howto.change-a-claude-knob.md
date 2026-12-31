# howto.change-a-claude-knob

## .what

the one procedure to add, change, or retire a claude-code knob: a settings key, an env flag, or a
keybind. each step answers a question that was once reopened mid-session and cost an hour.

## 🛑 .the four facts, settled

| question | answer | why |
|---|---|---|
| where does a knob live? | `5.3.brains`, and nowhere else | `rule.require.brain-config-has-one-home` |
| may i edit `~/.claude/*` by hand? | **never** | the settings file is mode 400 by design; an apply is its one writer |
| does an enrolled crew read a different file? | **no** | the actor dir's `settings.json` and `.home/.claude/keybindings.json` are arrows to `~/.claude` (measured 2026-12-30). one write reaches every crew |
| does a shell export count? | no | the settings `env` block reaches `process.env` at startup (`define.claude-code-config`) |

## .the steps

### 1. pick the file

`settings.json` · `~/.claude.json` · `keybindings.json` — `define.5-3-brains.declared-keys`,
`the two files, and which one owns a key`. a key in the wrong file is stored and read by no one.

### 2. prove the name exists in the pinned cli

```sh
rhx brains.claude.strings --pattern 'THE_KEY_NAME' --window 0 --limit 5
```

absent → the key is dead or misspelled. stop. from 2.1.358 the app code is bytecode, so the string
table is the proof available; a read site is owed where one can be found.

### 3. a behavior a human FEELS — test it in a scratch config first

scroll, keys, render: a value read off a page has been wrong here twice. run the variant live:

- a scratch `CLAUDE_CONFIG_DIR` under `.temp/` (gitignored), seeded from `~/.claude`
  (settings, keybindings, `.credentials.json`, `.claude.json`)
- launch the REAL binary, `$(pnpm root -g)/@anthropic-ai/claude-code/bin/claude.exe`. the `claude`
  on PATH is the rhachet enroll shim, and it refuses a scratch dir (*"no .agent/ found"*)
- launch it with `exec`, so the pane holds claude itself
- drive it with `rhx term.open` / `term.send` / `term.read` in a FRESH window. never send into a
  window you did not open: one may hold a live session

⚠️ `term.send --keys` writes raw bytes. a mouse event (`\e[<64;col;rowM`) lands; a named key like F5
may not decode as that key. a human's own press is the proof for a key.

### 4. declare it — three edits and a resnap, in one change

1. the `patch` in `5.3.brains/configure.upsert.sh` (or the keybindings `add`)
2. its claim row in `configure.verify.sh` — the label says what the value buys
3. its section in `define.5-3-brains.declared-keys`
4. `rhx play.run --play prove.claude-home-settings-refuses-a-foreign-write --resnap`, then read the
   snap diff: it pins every claim label

### 5. apply, then roll out

```sh
rhx grove.provision --what 5.3.brains --mode apply     # laptop; twice, the second is [KEEP]
```

then each grove: push the bundle to its `.wip` and apply on the camper seat
(`howto.provision-a-grove`).

⚠️ a live session keeps the knobs it booted with. the change reaches the NEXT session; a crew
restart is the human's call, since it ends a live conversation.

## .see also

- `define.5-3-brains.declared-keys` — the why of every declared key
- `define.claude-code-config` — the resolution order, `zd()`, the model declared twice
- `rule.require.brain-config-has-one-home` — the one-bundle rule
- `rule.require.prove-changes-on-a-grove` — why the grove apply is owed, not optional
