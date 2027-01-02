# rule.require.path-is-identity-lifecycle-is-metadata

## .what

a record's path (key, name, url) is its identity, so it never changes. where the record sits in its lifecycle (draft, archived, due for delete) is metadata on it.

a move or rename to change a lifecycle mixes identity with lifecycle. every reference to the old path breaks, and the move itself can fail half done.

## .why

- a reference outlives the lifecycle it was taken in; a path that moves strands it
- a move is a copy plus a delete: two writes, and a window where the record has two homes or none
- metadata changes in place, atomic, with every reference intact

## .the test

> does this change move the record, or describe it?

- describe (a tag, a status, a storage class) → metadata. fine
- move (a new key, a new dir, a new prefix) to mark a lifecycle → keep the path. set metadata

## .examples

### 👎 lifecycle as a path

- a backup moves `daily/x.tar.gz` to `weekly/x.tar.gz` once its week ends
- a surf school moves a lesson from `lessons/booked/` to `lessons/done/`

### 👍 lifecycle as metadata

- the object stays at its key; a tag names its tier; the storage class changes in place
- the lesson stays at its id; its status moves from `booked` to `done`

## .enforcement

- a path changed to mark a lifecycle = **blocker**
- a reference stranded by a lifecycle move = **blocker**

## .see also

- `rule.require.immutable-refs` (mechanic) — refs must be immutable; this extends it to paths
- `rule.forbid.identity-shaped-by-a-filter` — the pressure that tempts a lifecycle into the path
