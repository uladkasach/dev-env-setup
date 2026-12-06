# i013 — enforcement: a closed verdict, chosen by who reads

entry: `inventory.of=invariant.case=i013-a-read-names-the-edge-of-its-reach.md`

## .kind

structural (a closed set of verdicts, each with one render); plus a devtime proof

## .asserts

a list or restore picks its verdict for each grove from one transformer, whose inputs are the reader's seat (own or successor), what the reader saw in the bound, and whether the grove ever backed up. its output is one of four verdicts; `complete` is reachable only from the grove's own seat, and `none-yet` only for a grove that never wrote. each verdict has one render, and the two edge verdicts name what is out of reach and who can read it.

## .covers

- own seat: complete
- successor, predecessor fully moved: complete within reach, no edge to name
- successor, never moved: empty-in-reach
- successor, partly moved: partial-in-reach
- a grove named before its first backup: none-yet

## .code

planned: one verdict transformer in `grove.backup.operations.sh`, called by `grove.backup.get.sh` and `grove.backup.restore.sh`

## .proof

planned: `[i013] each reader and bound gets its one verdict` — a data-driven unit test over the five cases; red if a successor ever gets `complete` over an empty bound.
