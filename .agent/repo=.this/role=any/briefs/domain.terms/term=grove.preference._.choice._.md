# domain.term: preference

term.chosen   = preference
term.kind     = noun
term.boundary = grove        # of WHAT? of a grove — one box and its human
term.synonyms.forbidden:
- config
- option
- override
- toggle

## .what
a choice the repo OFFERS, among a closed set of values with one declared default, that a
human sets per box. every bundle runs on every box; only the value it converges to differs.

| part | owner | where |
|---|---|---|
| the name, values, default, owner bundle | the repo | `GROVE_PREFS` in `src/grove.prefs.sh` |
| the box's choice | the human | `~/.config/grove/prefs/<name>=<value>` |
| the box's notes about its choices | the human | `~/.config/grove/prefs/handoff.md` |

`prefs` is the short form, in the skill family (`grove.prefs.get/set/del`) and the dir. it
names the same concept, never a second one.

## .what it is not — its three neighbours

| term | the question it answers | absent marker means | per box differs in |
|---|---|---|---|
| **preference** | which of N values does THIS box want? | the repo default | the converged VALUE |
| `bundle.opt-in` (`term=opt-in`) | did THIS box ask for the subject at all? | none — torn down | the converged value (on / off) |
| a decline | can THIS box class run it at all? | — (not a choice) | whether the bundle does any work |
| a repo default | what every box gets, absent a choice | — | naught; one value for all |

⚠️ an opt-in is a preference with two values whose default is OFF and whose OFF tears the
subject down. it keeps its own name, since its teardown rules
(`rule.require.optin-bundles-converge-to-their-flag`) do not bind a preference.

## .refs
- src/grove.prefs.sh                                   # GROVE_PREFS, grove_pref_get
- src/grove.provision/3.cosmic/3.3.desktop/_.sh        # desktop.super-tap, touchpad.scroll
- src/grove.provision/1.system/1.3.browser/1.3.1.firefox/_.sh  # firefox.close-tab
- .agent/repo=.this/role=any/skills/grove.prefs.get.sh
- .agent/repo=.this/role=any/briefs/grove/provision/howto.choose-a-per-box-preference.md

## .reason
- `term=grove.preference._.choice.reason.md`
