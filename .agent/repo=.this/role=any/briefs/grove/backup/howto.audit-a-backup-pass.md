# howto.audit-a-backup-pass

## .what

find what a grove backup pass costs, and which dirs make it cost that. two reads, cheap first.

```sh
rhx git.tree.backup.cost.get                 # each recent pass: verdict · put · skipped · bytes · time
rhx git.tree.backup.cost.get --why           # the dirs that moved since the last pass began
```

run both on the grove, from its checkout: `cd ~/git/more/dev-env-setup`.

## .why bytes, never counts

a pass's unit counts carry no bytes (the status line now appends the bytes when it has them: read that figure, not the counts alone). `✓ · 170 put` read as health for weeks while
each pass moved ~11 GB: a tree unit repacks WHOLE when any file under it moves, so a clone that
appends one line to its transcript repacked its whole tree each pass.

⇒ a count says how many units moved. only bytes say whether the pass is lean.

## .read 1 — what each pass cost

`rhx git.tree.backup.cost.get` reads the pass log the agent keeps (`passes.jsonl`, the last `GROVE_BACKUP_PASSES_KEPT`; `--help` prints the count). it
walks no tree, so it is safe at any hour.

| the read shows | it means |
|---|---|
| bytes near the sum of every tree, pass after pass | units repack whole each pass: find the dir that moves (read 2) |
| one unit at the head of `heaviest`, pass after pass | that unit moves each pass; read 2 names the dir |
| `home=.claude` or a tree's `/actors` heavy | a conversation goes up whole each time it grows; past 1 GB packed, once a day at most |
| a pass time near the 3-hour cadence | passes overlap the next; the bytes are the cause, never the cadence |
| every unit put, once, the pass after an upgrade | the pack rules moved: each tree and each conversation repacks, once. the journal's top line names it — `⏳ the pack rules moved` (`sudo journalctl -u grove-backup -n 5`). judge the pass after it, never this one |

## .read 2 — which dirs moved

`rhx git.tree.backup.cost.get --why` walks each unit for the files changed since the last pass
began, sums their bytes by top dir, and lists the heaviest 16. it runs at idle priority
(`nice 19`, `ionice -c3`) and skips `node_modules` and `.git`, so it never slows a clone.

- `--since <iso time>` measures from another moment, e.g. the pass before a heavy one
- a dir marked `(a file of its own: the tree does not repack)` costs that conversation, whole,
  and naught of the tree beside it
- any other dir that moved costs its WHOLE unit: the tree repacks. that dir is the lever

## .what to do with the answer

| the dir that moved | the lever |
|---|---|
| a conversation, a transcript, a cache under `.agent/.actors` | it goes up as a file of its own beside the tree; confirm the tree's own bytes are small |
| a build output, a cache a tool regenerates | cut it from the unit, in the bundle's cut rules (`grove.backup.pack.sh`) |
| real work a human typed | the cost is the point: the backup exists for it |

⚠️ a cut is a choice about what a dead grove may lose. cut only what a box can regenerate.

## .see also

- `howdoes.a-grove-backs-up-and-restores` — the units, the restore
- `rule.require.name-what-you-measured` — name bytes where you measured bytes
- `prove.grove-backup-cost-get` — the clamp on both reads
