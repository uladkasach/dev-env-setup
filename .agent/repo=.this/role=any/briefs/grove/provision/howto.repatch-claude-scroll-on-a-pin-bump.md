# howto.repatch-claude-scroll-on-a-pin-bump

## .what

`5.3.brains` patches claude's binary so a submit never moves the view
(`claude.scroll.patch.mjs`). the patch must follow every bump of `GROVE_BRAIN_CLAUDE_PIN`.
this is how to carry it across one.

## .the patch, in one table

| edit | 2.1.330 reads | patched reads | effect |
|---|---|---|---|
| `onSubmit` | `if(!En)co.repin(!1,"onSubmit")` | `if(!1 )co.repin(!1,"onSubmit")` | a submit no longer repins |
| `promptLanded` | `if(T\|\|!this.#c)this.repin(!1,T?"ownSubmitLanded"` | `if(0\|\|!this.#c)this.repin(…` | the prompt's line repins only where the view was not scrolled away |

with `autoScrollEnabled: true`, a view at the bottom stays sticky and follows the reply.
a view scrolled up stays put. pastes, images, and @file ride no edited path.

## .why a bump usually costs naught

- each edit matches the code's SHAPE by regex, never its minified names
- a rename reads `unpatched`, and the apply patches it
- the condition is padded with spaces to its old length, so no offset in the binary moves

⇒ the common bump: raise the pin, run the bundle, done.

```sh
rhx grove.provision --what 5.3.brains --mode apply
```

## .when the bump reads `unknown`

`unknown` means a shape no longer matches, or only one edit matched. the logic moved. the
verify fails loud with ✋, and claude stays unpatched until you re-read it.

1. find the call sites in the new binary:
   ```sh
   rhx brains.claude.strings --pattern 'ownSubmitLanded'
   rhx brains.claude.strings --pattern '"onSubmit"'
   ```
2. read what each repin now guards. the question per site: *does a typed submit still
   force the view to the bottom, past a person who scrolled up?*
3. upstream fixed it (#98580 closed, or a submit that respects the scroll) → delete the
   edit and its line in the table above; drop the patch once both are gone
4. it moved → change that edit's `shape`, `isPatched`, and `asPatched` in
   `claude.scroll.patch.mjs`, then add a fixture arm for the new form to
   `prove.claude-scroll-patch-survives-renames`
5. prove it: the play, then plan → apply → apply on a laptop and a grove
   (`rule.require.prove-each-bundle-plan-apply-apply`)

## .why the binary is renamed, never written in place

pnpm hardlinks `claude.exe` from its content cache. a write in place would corrupt the cache
for every install that shares it. so the bundle writes a patched copy, smokes it with
`--version` against the pin, then `mv -f`s it over the link. the cache stays pristine. a
`pnpm add` of the pin restores the original.

## .see also

- `define.5-3-brains.declared-keys` — why neither value of `autoScrollEnabled` works alone
- `prove.claude-scroll-patch-survives-renames` — the clamp: rename, prior form, moved logic
- `prove.tmux-scroll-sends-no-arrows` — ctrl+down reaches claude to jump to the bottom
