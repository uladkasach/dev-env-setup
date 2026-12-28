# howto.choose-a-per-box-preference

## .what

a **preference** is a choice the repo offers, with a default, that a human may
set differently on their own box. the choice survives every repo update.

| owner | what it declares |
|---|---|
| the repo — `src/grove.prefs.sh`, `GROVE_PREFS` | each preference: name, default, allowed values, owner bundle |
| the box — `~/.config/grove/prefs/<name>=<value>` | the human's choice; presence of the path is the contract |

a box with no marker follows the repo default. a box with a marker follows the
marker, whatever default a later update declares.

## .use

```sh
rhx grove.prefs.get                                          # every preference, its value here, and its source
rhx grove.prefs.set --pref desktop.super-tap --to workspace-overview --mode apply
rhx grove.prefs.del --pref desktop.super-tap --mode apply    # back to the repo default
rhx grove.provision --what <owner bundle> --mode apply       # converge; set/del name the bundle
```

## .the guarantees

- **every box runs every bundle.** only the converged value differs, so
  `rule.require.identical-bundle-composition` stands
  (`rule.require.optin-bundles-converge-to-their-flag` has the same shape)
- **a bundle reads a marker and never writes one.** only a human, through
  `grove.prefs.set`, makes a choice
- **an unusable marker is a ✋, never a fall back.** two markers for one name, or
  a value an update retired, stops the owner bundle with the fix named. a silent
  fall back to the default would undo the choice this exists to keep
- **one reader.** the upsert, the verify, and the skills all call
  `grove_pref_get`, so no two of them can read a choice two ways

## .to add a preference

1. one entry in `GROVE_PREFS` (`src/grove.prefs.sh`)
2. in the owner bundle's `_.sh`, a mapper from the value to what the bundle writes
3. the upsert AND the verify read it through that mapper, before any write
4. prove both values on a box: set one, apply, verify; set the other, apply, verify

## .a box's own notes live beside its markers, never in the repo

`~/.config/grove/prefs/` is the one place for what belongs to ONE box and its
human: the markers, and any note about them, such as `handoff.md` — a prompt
for the robot that applies the next update to that box.

- **before you apply an update to a box, read `~/.config/grove/prefs/handoff.md`
  if it exists.** it names the choices its human expects to survive
- the marker reader matches `<name>=<value>` alone, so a note there is inert
- 🛑 never commit a box's note into `.agent/`: every robot in every checkout reads
  the repo's briefs, so a note there speaks for one human to all of them

### .the link you may see: `briefs/grove/prefs.this-box.md`

a symlink to this box's `handoff.md`, so a robot that boots in this checkout on
this box reads the note among the briefs. `grove.prefs.set --mode apply` makes it
when the note exists, and removes it when the note is gone.

- **it is per box and never committed.** `.gitignore` lists it: its target is an
  absolute path under one human's home, so a committed link would name that home
  in a public repo (`rule.forbid.dox-in-public-repo`) and dangle on every other box
- **only the note is linked**, never the dir, so no marker reads as a brief
- **absent on a box?** that box's human wrote no note, or never ran
  `grove.prefs.set` in this checkout. none is owed

## .the catalog

`rhx grove.prefs.get` lists it; `GROVE_PREFS` declares it. no list is copied here.

## .see also

- `rule.require.optin-bundles-converge-to-their-flag` — the shape this generalizes
- `howto.opt-into-openhours` — the first per-box election, as a presence flag
- `howto.firefox-ctrl-tab-keys` — the `firefox.close-tab` preference in full
