# F1 — the chain lane under bound=inside/

- **fork:** the handoff's unit shape ends in `date=<YYYY-MM-DD>.tar.gz`; the writer puts `chain=<ts>/seg=NNNN.tar.gz`. either the writer reverts to the dated key, or infra admits the chain lane.
- **taken:** insert `bound=inside/` in front of the chain lane, and ask infra to widen `rule.require.grove-backup-key-pattern` to admit `…/chain=<ts>/seg=<NNNN>.tar.gz`. a revert would discard the efficiency route's append-only lane.
- **rework:** clean. one key helper (`grove_backup_chain_key`) and its parse.
- **confidence:** 70%. infra wrote the pattern before the chain lane shipped, and its intent (a unit under its own seat and grove) fits the chain lane; but infra has not agreed.
- **where:** `grove.backup.operations.sh` line 1976.
- **verdict:** open; owed by infra.
