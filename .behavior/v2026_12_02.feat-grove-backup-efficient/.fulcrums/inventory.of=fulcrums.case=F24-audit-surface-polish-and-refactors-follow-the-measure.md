# F24 — audit-surface polish and refactors follow the measure

## .the fork

the l3 round 2 asks for: a ✗ status line with counts and bytes; a base-versus-segment label in `passes.jsonl`; a collapsed journal; a by-dir read in the default `cost.get`; a cost note for a rules-digest change; claims for base-put failure, base resume and the 3× disk need; snaps for `cost.get` and the no-chain restore outputs; a scan of the packed copy for credentials; and refactors (one mark file, one ownership query, record-parse leaves, result lines, one unlayable-name definition).

## .taken, why

fix what a read proved wrong (done: append-only by name, a unique chain id, `cost.get --why` by ctime). leave the rest as follow-ups: each is a render, a refactor, or a claim with its own diff and clamp, and none changes a byte that is backed up or restored. the ✗ line names its cause; `status.json` carries the counts and bytes. the credential-scan gap is shared with the tree unit and needs one fix across both lanes.

## .rework

clean. each is local.

## .confidence, why not higher

60%. a council may want the ✗ counts and the base label before merge.

## .where

`grove.backup.operations.sh` (`grove_backup_status_line`, `grove_backup_pass_note`, `grove_backup_chain_once`) · `grove.backup.cost.get.sh` · the vision's case=4
