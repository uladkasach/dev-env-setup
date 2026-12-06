# i012 — enforcement: findsert copy

entry: `inventory.of=invariant.case=i012-the-move-converges.md`

## .kind

structural, by abstraction (a findsert); plus a devtime proof

## .asserts

- each copy first asks whether its target exists; present → skip, absent → copy. a present target is never overwritten
- the target is a pure function of the source address (i011), so two runs at once aim at one target and land one object
- the extant pass lock in `~/.cache/grove-backup/` keeps a pass and a restore apart on one box; the findsert stays correct even without it

## .covers

- a second run, a halted run then a rerun, two runs at once, a subject already fresh in the bound

## .code

planned: the move operation in `grove.backup.operations.sh`

## .proof

planned: `[i012] the move run three times leaves one copy each, unchanged` — the round-trip play runs the move thrice, compares the bound's key list and each object's etag between runs; red on any change after the first.
