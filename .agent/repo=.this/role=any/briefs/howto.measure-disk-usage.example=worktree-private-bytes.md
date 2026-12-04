# howto.measure-disk-usage.example: worktree private bytes

📜 2026-12-03 · repo `dev-env-setup` · a hetzner cloud grove, camper seat · ⇒ up: `howto.measure-disk-usage`

## .what happened

the grove's root disk sat at 91%: 373G of 435G. the first `du` of `/` hit its timeout and
named ~25G. the box had 16.5M inodes, so every whole-disk walk ran 30+ min.

a per-dir walk named `~/git/*/_worktrees` at ~208G across ~280 worktrees. each worktree
looked like ~2G of `node_modules` — the hardlink trap. pnpm shared most files through one
19G cache; a lone `du` charged each worktree for them anyway.

the link count gave the true split: **~152G private** (nlink=1), the rest shared.

## .the rank, per tree

| cause | ahbode (110) | ehmpathy (158) | others (21) | total |
|---|---|---|---|---|
| `onnxruntime-node` | 24.7G ¹ | 32.2G | 2.4G | ~59G |
| `.agent/.actors` | 7.6G | 12.9G | 0.6G | ~21G |
| `.terraform` providers | 12.7G (13 worktrees) | — | — | ~13G |
| `.log/bhrain` | 2.1G | 5.5G | 0.1G | ~8G |
| `node-pty` | 2.9G ¹ | 4.0G | 0.3G | ~7G |
| `.agent/.cache` | 2.5G | 3.4G | — | ~6G |
| `aws-sdk` | 5.4G (59 worktrees) | — | 0.1G | ~5.5G |
| bun bytecode `bin/run.bun.*.bc` | — | 3.0G (13 worktrees) | — | ~3G |
| tree total | 75.8G | 72.5G | 3.6G | ~152G |

¹ includes a copy outside `.pnpm`, at `node_modules/<pkg>`, in 26 ahbode worktrees.

## .the top cause, traced

- `onnxruntime-node` has a `postinstall`, so pnpm copied the whole 208–287M package into each
  worktree; 0 bytes of it were shared. most of it is native libs for every os and arch
- the chain: `rhachet-roles-ehmpathy` → `@atjsh/llmlingua-2` → `@huggingface/transformers`
  → `onnxruntime-node`
- `rhachet-roles-ehmpathy` lists `@atjsh/llmlingua-2` under `dependencies`. its sole caller,
  the librarian `brief.compress` llmlingua engine, loads it by `await import(...)` and already
  prints an install hint when it is absent. so the package is optional in fact, and required
  on paper

## .the cost, and the cure

- `rhx git.worktrees.package.del --pkg onnxruntime-node --mode apply`: 274 copies removed,
  disk 368G → 309G used, **59G freed**, 90% → 75%
- the cause stays upstream: each next `pnpm install` restores it, until
  `rhachet-roles-ehmpathy` drops the dep. see `handoff.rhachet-roles-ehmpathy.drop-llmlingua-dep`

## .what slowed the measurement

- `du -xh --max-depth=3 /` over 16.5M inodes hit a 240s timeout and printed a partial list
  that read like an answer. `df -i` first would have warned of the scale
- an admin seat glob over `/home/camper/git/*` came back empty: the glob expands as the seat,
  before `sudo` runs. the skills list dirs with `sudo -n find` instead
- a 10-of-110 sample scaled to ~116G; the full walk found ~152G. the sample missed the 13
  worktrees with `.terraform`
