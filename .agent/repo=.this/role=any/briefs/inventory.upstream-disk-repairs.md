# inventory.upstream-disk-repairs

## .what

the ledger of disk waste whose cause lives in ANOTHER repo. each entry names the owner, the
radio task that asks for the fix, what it costs a grove, and the stopgap that buys time until
the fix lands. a human owns this page; an entry closes only when its done-when is true on a grove.

## .why a ledger

a stopgap delete refills on its own: the next `pnpm install` or clone boot brings the bytes
back. without a ledger, each sweep rediscovers the same cause and the upstream ask is never
made. the cause is upstream, so the cure is a radio task, never a local workaround
(`rule.require.solve-at-cause`).

## .repairs

| repair | owner | radio task | grove cost | stopgap | status |
|---|---|---|---|---|---|
| drop `@atjsh/llmlingua-2` from `dependencies`, so no install pulls `onnxruntime-node` | `ehmpathy/rhachet-roles-ehmpathy` | [#1795](https://github.com/ehmpathy/rhachet-roles-ehmpathy/issues/1795) | 208–287M per worktree; ~24G regrew in six days | `rhx git.worktrees.package.del --pkg onnxruntime-node --mode apply` | QUEUED |
| bound the clone-say debug log: off by default, or a size cap plus retention | `ehmpathy/rhachet` | [#934](https://github.com/ehmpathy/rhachet/issues/934) | 200–355M per worktree per day | delete `*/skill=clone-say/debug.*` over a day old | QUEUED |
| stop the plugin marketplace clone into each actor's config dir | `ehmpathy/rhachet` | [#935](https://github.com/ehmpathy/rhachet/issues/935) | ~11M per actor; 6.5G across 592 actors | delete `.agent/.actors/*/brain/.claude/plugins` | QUEUED |
| ship one small bytecode bundle, not two runtime-embedded `.bc` executables | `ehmpathy/rhachet` | [#936](https://github.com/ehmpathy/rhachet/issues/936) | ~262M per release per box; 6.3G of unlinked copies | none safe — rhachet is in use | QUEUED |
| investigate: compress old clone transcripts and keep `--resume` intact | `ehmpathy/rhachet` | [#937](https://github.com/ehmpathy/rhachet/issues/937) | ~30G of transcripts, est. from a sample | none — transcripts are kept | QUEUED |

## .how to re-measure an entry

- the per-worktree causes: `rhx machine.disk.private.get --sample 10`, then the full run
- one package: `rhx git.worktrees.package.del --pkg <name>` — plan mode reports copies and size
- the method and its traps: `howto.measure-disk-usage`

## .see also

- `howto.measure-disk-usage` — how each grove cost above was measured
- `howto.measure-disk-usage.example=worktree-private-bytes` — the first sweep, with its table
- `handoff.rhachet-roles-ehmpathy.drop-llmlingua-dep` — the full case for the first entry
