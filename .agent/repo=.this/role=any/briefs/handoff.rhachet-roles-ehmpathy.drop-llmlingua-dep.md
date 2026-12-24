# handoff: rhachet-roles-ehmpathy — drop `@atjsh/llmlingua-2` from `dependencies`

owner: `ehmpathy/rhachet-roles-ehmpathy` · raised 2026-12-03 · status: QUEUED as
[#1795](https://github.com/ehmpathy/rhachet-roles-ehmpathy/issues/1795) · tracked in
`inventory.upstream-disk-repairs`

## .the defect

every repo that installs `rhachet-roles-ehmpathy` installs an ML runtime it never runs:

```
rhachet-roles-ehmpathy → @atjsh/llmlingua-2 → @huggingface/transformers → onnxruntime-node
```

`onnxruntime-node` has a `postinstall`, so pnpm copies the whole package into each install:
208–287M per worktree, never shared. measured: ~59G across ~280 worktrees on one grove
(`howto.measure-disk-usage.example=worktree-private-bytes`).

## .why the fix is small

- the sole caller is `src/domain.roles/librarian/skills/brief.compress/compress.via.llmlingua.ts`
- it loads the package lazily: `await import('@atjsh/llmlingua-2')` (line 63)
- it already names the install on absence: `install: 'npm install @atjsh/llmlingua-2'` (line 172)
- its integration test is `describe.skip`
- the librarian role is already slated for removal from this repo on a tree in flight

⇒ the code already treats the package as optional. only `package.json` disagrees.

## .the proposal, in order

1. **now, one patch release:** move `@atjsh/llmlingua-2` from `dependencies` to
   `devDependencies` (or delete it). confirm the absent-package path throws a ConstraintError
   that names the install, not a bare module error. `pnpm why onnxruntime-node` in a consumer
   then returns no path
2. **with the librarian purge:** delete `compress.via.llmlingua.ts` and the dep together, so
   the purge cannot leave the dep behind
3. **consumers:** bump `rhachet-roles-ehmpathy`; their next `pnpm install` prunes
   `onnxruntime-node`

## .done when

- `pnpm why onnxruntime-node` in a fresh consumer install prints no path
- `rhx machine.disk.private.get --sample 10` on a grove shows no `pkg onnxruntime-node` line

## .stopgap, until the release lands

```sh
rhx git.worktrees.package.del --pkg onnxruntime-node --mode apply
```

each `pnpm install` brings it back, so this only buys time.
