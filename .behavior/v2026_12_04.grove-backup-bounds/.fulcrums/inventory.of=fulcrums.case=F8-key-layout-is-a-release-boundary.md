# F8 — the key layout is a release boundary to infra

- **fork:** the bucket's key layout is either internal to this repo (no guarantee, no entry) or a contract with ahbode/infrastructure, which releases apart and builds its put deny, successor grant, and purge on it (a guarantee).
- **taken:** a guarantee, g001, with its exclusions, so infra knows which parts of a key it may build on.
- **rework:** clean: one entry.
- **confidence:** 70%. no package or endpoint carries the layout; the boundary is the shared bucket and the handoff between two repos.
- **where:** `constraints/inventory.of=guarantee.case=g001-every-key-takes-an-allowed-shape.md`
- **verdict:** open.
