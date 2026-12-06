# i009 — enforcement: one key parse

entry: `inventory.of=invariant.case=i009-a-proposal-is-never-a-subject.md`

## .kind

structural, by abstraction (a parse at the boundary); plus a devtime proof

## .asserts

every walk (pass, `get --list`, `get --from`, restore) turns listed keys into subjects through one parse. the parse admits a key only as `grove=<g>/bound=inside/user=<seat>/…` or the old `grove=<g>/user=<seat>/…`; any other key, an intake key or a probe key among them, parses to no subject. no walk parses keys on its own.

## .covers

- a grove with a proposal: subject list and count unchanged
- a whole-grove restore lays no proposal
- a proposal that arrives mid-pass
- a probe key under the bound

## .code

planned: one parse that replaces today's `grove_backup_key_unit` and `grove_backup_chain_units_of_keys`, called by the pass, `grove.backup.get.sh`, and `grove.backup.restore.sh`

## .proof

planned: `[i009] an intake key and a probe key beside the subjects change no walk` — a fixture list with one proposal and one probe key, run through each walk; red if any walk counts either as a subject.
