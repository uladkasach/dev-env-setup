# F4 — a dead grove's units, left in the unbound lane

- **fork:** a successor that adopts a grove which died before its first post-release pass finds no bounded unit. either this repo reads the unbound lane on the successor's behalf (it cannot: infra's grant decides), or infra widens the successor's read, or infra moves the dead grove's units under `bound=inside/`.
- **taken:** this repo names the case in the refusal and points at infra; it does not try a read the grant forbids.
- **rework:** clean on this side: one refusal text.
- **confidence:** 60%. infra's purge plan already refuses to delete a unit with no bounded latest, so the copy survives; but no path in the handoff makes it readable by the successor.
- **where:** `grove.backup.restore.sh`, the refusal when the bounded list is empty for a `--from` other than the own grove.
- **verdict:** open; owed by infra.
