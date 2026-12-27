# domain.term: iron

term.chosen   = grove.iron
term.kind     = noun
term.boundary = grove
term.synonyms.forbidden:
- resources   (an aws resource, a terraform resource; it names too much)
- capacity    (what is left over, or the whole; it names no part)
- hardware    (the parts one can touch; ram in use is not a part)
- footprint   (one crew's share, never the grove's whole)

## .what
the disk, ram, and cpu of a grove, as one. a crew uses iron while it is on the grove; a freeze gives it back.

| part | what it is | the first tier that gives it back |
|---|---|---|
| `grove.iron.cpu` | the time its processors run | warm |
| `grove.iron.ram` | its memory, swap included | warm |
| `grove.iron.disk` | the bytes on its disk | cool in part, deep in full |

**a deep freeze gives the grove back all the iron that only that crew used.** iron two crews share, such as a package file linked into both trees, comes back with the last of them.

## .refs
- `.behavior/v2026_12_27.grove-freeze-and-deferred/1.vision.yield.md` — the ladder, by the iron each tier gives back
- `term=grove._.choice._.md` — what the iron belongs to

## .reason
- `term=grove.iron._.choice.reason.md`

---

written by human + seaturtle 🐢
