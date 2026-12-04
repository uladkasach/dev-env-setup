# howto.measure-disk-usage

## .what

find what fills a disk, fast, and without a false answer. `df` says how full; `du` says what
fills it; the link count says what a worktree truly owns.

## .the order

| step | command | answers |
|---|---|---|
| 1. how full | `df -h /` | used, free |
| 2. how many files | `df -i /` | scale. 10M+ inodes → a whole-disk `du` takes 30+ min; narrow it |
| 3. where | `rhx machine.disk.usage.get --path <dir>` | a size tree; each level sums to its parent |
| 4. what worktrees own, by cause | `rhx machine.disk.private.get --sample 10`, then without `--sample` | private bytes per `<org>/_worktrees`, ranked by package or dir |
| 5. the gap | `df` used minus the tree's sum | see `.when the sums disagree` |
| 6. remove a package's copies | `rhx git.worktrees.package.del --pkg <name>`, then `--mode apply` | plan by default; the next `pnpm install` restores it where needed |

⚠️ `--sample` misses heavy outliers: a 10-of-110 sample scaled to ~116G where the full walk
found ~152G, since 13 worktrees with `.terraform` providers were absent from it. rank with
the sample; quote the full walk.

## 🛑 .the hardlink trap — a lone `du` lies about a pnpm worktree

pnpm hardlinks each package file from one shared cache (`pnpm store path`) into every
worktree. one copy on disk; hundreds of names.

`du` counts a hardlinked file once **per invocation**. so:

- `du -sh <one worktree>` charges that worktree the full size of every shared file
- two `du` runs summed by hand count each shared file twice
- one `du` over the parent of all worktrees counts it once — the only `du` sum to trust

⇒ a worktree's real cost is its files with `nlink == 1`. a file with `nlink` in the hundreds
costs it ~0.

📜 measured 2026-12-03 on a hetzner grove: a lone `du` said a worktree's `node_modules` was
2.0G. its private bytes were 0.5G; the rest sat in files with 250–900 links each.

## .what a worktree pays for alone

the files pnpm cannot link, since a step writes them into that worktree:

| source | why it is private |
|---|---|
| a package with an install step (`onnxruntime-node`, `puppeteer`, `node-pty`) | pnpm copies the WHOLE package into the worktree, so the step cannot alter the shared cache — not just the files the step writes |
| `.terraform/` | terraform fetches providers per dir, unless `TF_PLUGIN_CACHE_DIR` is set |
| `.next/cache`, `dist/`, `.log/` | build and run output |

## .when the sums disagree

`df` used minus the `du` tree sum is the gap. causes, cheapest check first:

1. a `du` cut short by its timeout — `rhx machine.disk.usage.get` refuses loud; a raw `du` does not
2. a dir the seat cannot read — run with root reach; the skill counts what it could not read
3. a deleted file still open — `sudo find /proc/[0-9]*/fd -lname '*(deleted)'`, then `stat -L` each
4. files hidden under a mount point — `findmnt`, then look beneath each mount

## .tactics

- probe on a grove with a play from `.play/temporary/`, sent by `rhx git.grove.send --play`;
  wait with `rhx git.grove.play.await --play <name>`
- run a probe as the seat that owns the files: camper for `~/git`, ground for box-wide reads
- never sum a `du` that hit a timeout; it prints only the dirs it finished

## .once a cause is ranked — find who pulls it in

a heavy package rarely belongs to the repo that pays for it. ask, in one worktree:

```sh
pnpm why <pkg> --depth 3
```

then read the upstream `package.json`: a dep listed under `dependencies` that its code
loads only by `await import(...)` belongs in `optionalDependencies` or out of the package.

## .see also

- `howto.measure-disk-usage.example=worktree-private-bytes` — a full run: 152G private, one package 59G
- `howto.diagnose-machine-slowness` — the same order, for cpu and memory
- `howto.attribute-memory-to-its-origin` — the memory twin of this brief
