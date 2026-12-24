# plan.worktree-freeze-tiers

status: proposed · raised 2026-12-15 · owner: a human · review: with the grove backup behavior, since the `deep` tier lands in its bucket

## .what

a worktree moves down a ladder of tiers as it goes idle. each tier frees more and costs more to
restore. a freeze never loses work; a thaw restores the worktree exactly.

| tier | the worktree is | frees | thaw cost |
|---|---|---|---|
| **hot** | live: clones, panes, browsers run | — | — |
| **warm** | files untouched; no process runs | RAM, swap | restart its crew |
| **cool** | warm, minus `node_modules` | its private package copies; and the shared versions only it pinned | `pnpm install` |
| **cold** | cool, with the rest packed into one `zstd` archive on the box | ~90% of what cool left | unpack + install |
| **deep** | cold, with the archive moved to s3; one ledger entry left on the box | all of it | download + unpack + install |

## .why — measured 2026-12-15, one grove, 381 worktrees

| fact | value |
|---|---|
| disk | 348G of 435G; `/home` 262G, `/swapfile` 72G, the os ~11G |
| what worktrees own alone (nlink=1) | 113G |
| — claude transcripts | 25.2G across 373 worktrees |
| — package copies, from packages with an install step | ~32G: rhachet 8.9, node-pty 9.5, aws-sdk 7.6, protobufjs 1.9, onnx + tensorflow 3.1 |
| package content shared via pnpm links | ~82G |
| worktrees idle 14+ days | 115, which own 17.1G alone; none clean + pushed + merged |
| swap in use | 57G of 72G, up from 38G seven hours earlier |

⇒ a delete is not available: every idle worktree has uncommitted files, unpushed commits, or an
unmerged branch. a freeze is the safe form of the same win.

### .why cool matters most

pnpm links `node_modules/<pkg>` (symlink) to `.pnpm/` files (hardlinks into one shared cache).
a link costs naught per worktree, except:

1. a package with an install step is COPIED whole, never linked. that is the ~32G above
2. a link keeps its version alive in the shared cache. once no worktree links a version, the
   cache prune can delete it. the share of the ~82G that only idle worktrees pin is unmeasured;
   it is the real payoff of cool
3. each `node_modules` adds ~100–300k directory entries, which cost inodes and slow every scan

## .invariants

- [i1] a freeze never loses work: uncommitted files, untracked files, unpushed commits, the branch
  ref, `.agent/` (transcripts, actor config, cache), `.env*`, and any file git ignores that is not
  rebuildable, all survive every tier
- [i2] a thaw restores the worktree byte-equal for every file [i1] names, at the same path, on the
  same branch
- [i3] every frozen worktree has exactly one ledger entry, and the entry names its tier and where
  its archive lives
- [i4] a worktree with a live process is never frozen past hot; warm is the only tier that stops
  a process, and it stops only that worktree's own crew
- [i5] freeze and thaw are idempotent: a re-run at the same tier converges, with no extra effect

## .what survives where

- committed work lives in the repo's shared `.git`, never in the worktree dir. `git worktree
  remove` drops the dir and keeps the branch and its commits. so cold and deep archive only what
  git does not already have
- the archive: `git status --porcelain` files (with untracked), `.agent/`, `.env*`, plus a
  manifest of branch, HEAD sha, and the list of ignored paths dropped as rebuildable
- rebuildable, never archived: `node_modules`, `.next/cache`, `.terraform`, `dist`, `.log/`

## .operations

```sh
rhx git.worktree.freeze --name <worktree> --to warm|cool|cold|deep [--mode plan|apply]
rhx git.worktree.thaw   --name <worktree>                          [--mode plan|apply]
rhx git.worktree.tiers.get                    # every worktree, its tier, idle days, bytes
rhx git.worktree.freeze --idle 14d --to cool  # the sweep; plan by default
```

- plan by default; apply on `--mode apply`
- each freeze reports bytes freed; each thaw reports what came back
- a freeze checks [i1] before it removes a byte: it writes the archive, reads it back, and
  compares the manifest, then deletes
- after a cool sweep, one prune of pnpm's shared cache, via its `prune` subcommand

## .the ledger

one file per box, one entry per frozen worktree: worktree name, repo, branch, HEAD sha, tier,
frozen-at, archive path or s3 key, archive sha256, bytes. a thaw reads it; `tiers.get` reads it.
a worktree with no entry is hot or warm.

## .rollout

1. `tiers.get` — read-only; sizes each tier's win per worktree, and the share of the shared cache
   only idle worktrees pin
2. warm + cool — no new infra; the cache prune after the first sweep
3. cold — the archive and the ledger
4. deep — s3, after review with the grove backup behavior

## .fulcrums

| # | question | best guess | rework |
|---|---|---|---|
| F1 | tier names: is `warm` vs `cool` too close in plain english? | keep them; the ladder reads in order | clean |
| F2 | idle threshold for the sweep | 14 days, by the newest mtime outside `node_modules` | clean |
| F3 | s3 class for deep | standard-ia: instant restore; at these sizes the cost gap is cents | clean |
| F4 | does deep reuse the grove backup bucket and its credentials? | yes, a `worktrees/` prefix; settle in review | dirty if the backup's retention would expire an archive |
| F5 | how warm stops a crew safely, with no lost transcript | `rhx clone` stop verbs, never a kill; settle with rhachet | clean |
| F6 | ledger home | `~/.local/share/git.worktree.freeze/ledger.jsonl` | clean |

## .done when

- a cool sweep of the 115 idle worktrees frees their package copies, and the cache prune after it
  reports the shared bytes freed
- a cold then thaw round trip on one dirty worktree passes [i2], clamped by a test
- `tiers.get` names every worktree's tier

## .see also

- `howto.measure-disk-usage` — the method behind each number above
- `inventory.upstream-disk-repairs` — the causes this plan does not fix: each refills until its
  owner fixes it upstream
