# i014 — enforcement: findsert accept (D4)

entry: `inventory.of=invariant.case=i014-a-proposal-lands-once.md`

## .kind

structural, by abstraction; plus a devtime proof. built in the follow-on behavior (D4), named here so its design starts from it

## .asserts

- the accept copies each subject of the proposal with the same findsert copy as the move (i012): a target already present is skipped, never overwritten
- a subject whose path the grove already has is refused by name, before any copy
- an expired proposal is refused whole, before any copy

## .covers

- a halted accept then a rerun, a second accept, an expired proposal, a path collision

## .code

planned (D4): the accept verb, built on the copy operation of this behavior

## .proof

planned (D4): `[i014] an accept run twice lays each subject once` — a play that offers 3 subjects from one grove to another, accepts twice; red if any subject lands twice or a collision overwrites.
