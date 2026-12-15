# i010 — enforcement: copy, never drop; restore reads what the move could not copy

entry: `inventory.of=invariant.case=i010-a-subject-stays-restorable-across-the-move.md`

## .kind

structural, by abstraction (no delete path exists); plus a devtime proof

## .asserts

- the move only copies; this repo has no operation that deletes an old address. the drop is infra's purge alone (a004)
- a restore runs the move first. for a subject whose copy still did not land (refused, archived, halted), it reads the subject's old address and names it, so no subject is skipped in silence
- the move is reported per subject, so a grove can list which subjects remain unmoved before infra's purge

## .covers

- before the move, a halted move, a restore before any pass, after the move
- a refused copy (a003 break) and an archived newest (a005 break)

## .code

planned: the move operation in `grove.backup.operations.sh`; its call at the head of the pass and of `grove.backup.restore.sh`

## .proof

planned: `[i010] a move halted after 2 of 4 subjects still restores all 4` — the round-trip play stops the move midway, then restores; red if any subject is absent from disk. and `[i010] the repo has no delete of an old address` — a grep clamp over the backup bundle.
