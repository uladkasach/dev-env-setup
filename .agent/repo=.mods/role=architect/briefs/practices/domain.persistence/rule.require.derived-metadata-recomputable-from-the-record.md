# rule.require.derived-metadata-recomputable-from-the-record

## .what

derived metadata must be a pure function of records that persist. then any pass can recompute it and reach the same answer.

a tag, a status, a rank, or a flag derived from other records must not depend on the moment it was set, the order of events, or a value kept only in memory.

## .why

- a crash between a write and its derived mark leaves a gap; a pure derivation lets the next pass close it
- a recompute that always agrees is idempotent, so a retry is safe
- a derivation that reads only the record can be audited: anyone can check a mark against its inputs

## .the test

> could a fresh process, with only the persisted records, compute this mark?

- yes, and the same value each time → recomputable. fine
- no, it needs the moment, the order, or memory → re-derive it from the records

## .examples

### 👎 bound to the moment

- a backup tags a copy "weekly" because it was the second upload this run
- a surf school marks a lesson "rescheduled" from a flag kept only in a request handler

### 👍 a pure function of the records

- a copy's tag is a function of its own date and its successor's date; every pass recomputes it for every untagged copy
- a lesson is "rescheduled" when its history has a second slot; any read derives it

## .enforcement

- derived metadata that depends on the moment, the order, or memory = **blocker**
- a derived mark with no path to recompute it after a crash = **blocker**

## .see also

- `rule.require.idempotent-operations` — the contract a recompute satisfies
- `rule.require.fewer-paths-via-idempotency` — a recompute on every pass needs no "was it missed?" branch
- `rule.require.decide-at-the-event-that-settles-it` — when to first set the mark
