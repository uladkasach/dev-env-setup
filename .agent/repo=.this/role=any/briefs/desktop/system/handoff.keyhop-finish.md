# handoff.keyhop-finish

## .what

keyhop — this repo's own firefox extension (`f` hints, `j`/`k`, `gg`/`G`) — is built, tested, and
wired into `1.3.1.firefox`. it ships to no box until it is signed. this file lists what is owed to
finish it. delete this file once every step below is done.

the how of the mechanism: `howto.firefox-extensions-by-policy`, section `.our own extension`.

## .done

- source: `src/grove.provision/1.system/1.3.browser/1.3.1.firefox/firefox/keyhop/` (manifest v2, v0.1.0)
- key test: `firefox/keyhop.test/keyhop.play.ts` — 13 of 13 cases pass (chromium, headless)
- sign skill: `rhx firefox.addon.sign` — mozilla lint clean (0 errors, 0 warns)
- bundle: ships the signed package, `cmp`s it, names keyhop owed until firefox installs it.
  proven on the laptop with no package (🌙), a package with no policy pin (✋), and a pinned package (✔)

## .owed, in order

### 1. amo api keys — a human, once (~10 min)

addons.mozilla.org → developer hub → **manage api keys** → generate. then:

```sh
rhx keyrack set --owner ehmpath --org ahbode --env prep --key AMO_JWT_ISSUER
rhx keyrack set --owner ehmpath --org ahbode --env prep --key AMO_JWT_SECRET
```

⚠️ `ehmpath` is a best guess. if the amo account is personal, set the keys under that owner and
pass `--owner <owner>` to every `firefox.addon.sign` below.

### 2. sign, and drop vimium in the same change

```sh
rhx firefox.addon.sign --mode apply
```

then remove vimium (`{d7742d87-e61d-4b78-b8a1-b469842139fa}`) from `firefox/policies.json`, and
`vimium` from the declared list in `configure.verify.sh` (step 4).

⚠️ both claim `f`, `j`, `k`, `gg`. with both installed, every key acts twice. vimium leaves when
keyhop lands, never before (the box would have no key nav) and never after.

⚠️ a `force_installed` policy entry, once removed, leaves the addon installed but no longer forced.
confirm vimium is gone from `about:addons` after the next start; remove it by hand if not.

### 3. ship and confirm in firefox

```sh
rhx grove.provision --what 1.3.1.firefox --mode apply   # then fully quit + reopen firefox
```

- `about:addons` lists keyhop; `about:policies` shows its entry active
- on a real page: `f` shows hints, a hint clicks, `j`/`k` scroll, `gg`/`G` jump, keys in a text field type
- the next plan reports `all 4 declared extensions are installed ✔`

### 4. prove an upgrade — at the first version bump

raise `version` in `keyhop/manifest.json`, sign, apply, restart firefox. confirm `about:addons`
shows the NEW version.

⚠️ unproven: that firefox replaces an installed force-installed addon when its pinned
`install_url` changes. the version rides in the filename for exactly this. if firefox keeps the
old version, the fix belongs in the bundle (remove the prior install before the new one lands),
never in a hand step.

### 5. the github diff speed-up — v0.2.0

add `content-visibility: auto` to each file block of a github pull request diff, as keyhop css
scoped to `github.com/*/pull/*`. owed first: the real file-block selector, read from a slow pull
request page (`rhx browser.snapshot`), and a firefox profiler record that shows layout or paint is
the cost. no selector is guessed.

## .see also

- `howto.firefox-extensions-by-policy` — the mechanism, durable
- `rule.require.prove-changes-on-a-grove` — a grove run of `1.3.1.firefox` is owed before the bundle change is called proven
