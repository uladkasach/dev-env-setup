# i008 — enforcement: one key builder, one put path

entry: `inventory.of=invariant.case=i008-a-grove-writes-only-its-own-bound.md`

## .kind

structural, by abstraction; plus a devtime proof

## .asserts

every key a pass writes comes from the two key builders, both of which open with `grove=<this grove>/bound=inside/`; every write goes through the one put operation, and no caller passes it a key it built by hand. the grove slug comes from the box's own name declaration, never from an argument.

## .covers

- a pass writes a dated subject
- a pass writes a chain segment
- the move copies an old snapshot (its target comes from the same builder)

## .code

planned: `grove_backup_key`, `grove_backup_chain_key`, `grove_backup_s3_put`, and a new copy operation, in `src/grove.provision/5.devtools/5.27.backup/grove.backup.operations.sh`

## .proof

planned: `[i008] every key a pass writes opens with its own grove's inside bound` — the round-trip play records each put key and matches it against g001's shapes; red if any key misses.
