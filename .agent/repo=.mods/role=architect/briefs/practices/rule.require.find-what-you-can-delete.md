# rule.require.find-what-you-can-delete

## .what

before you add, look for what you can delete. a byte, a copy, a step, or a process not kept is the cheapest one to own.

every design pass asks two questions, in order: what can go? then: what must come?

## .why

- what you keep, you pay for forever: storage, review, upkeep, a failure surface
- addition is the default reflex; deletion must be asked for, or it is never found
- a deletion often removes a whole class of later work (a sync, a cleanup, a migration)

## .the test

> for each part of this design: if it vanished, what would break?

- naught → delete it
- aught → keep it, and say what

## .examples

### 👎 grown by addition

- a backup uploads 1.5 GB per tree each day; most of it is a package cache that any install rebuilds
- the answer to "old copies pile up" was a scheduled pruner: a new process to own
- a surf school adds a second reminder job beside the first, rather than fix the first

### 👍 shrunk by deletion

- the cache dir is cut from the pack; the daily upload drops to a fraction
- old copies expire by a platform rule; no pruner exists
- the school deletes the broken reminder job and fixes the one left

## .enforcement

- a design that adds where a deletion would serve = **nitpick**
- a kept part with no answer to "what would break?" = **nitpick**

## .see also

- `rule.prefer.platform-native-policy-over-a-maintenance-burden` — delete the process; declare the policy
- `rule.forbid.duplicate-identities` — delete the copy; keep the one home
- `rule.require.solve-at-cause` — a deletion at the cause beats a fix at the symptom
