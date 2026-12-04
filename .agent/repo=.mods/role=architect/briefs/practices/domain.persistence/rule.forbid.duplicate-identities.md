# rule.forbid.duplicate-identities

## .what

one fact, one home. never persist two records that claim the same identity; every other view derives from the one.

two copies of one fact are two sources of truth. they drift, and no reader can tell which one is right.

## .why

- a duplicate must be kept in sync by every writer, forever; one missed write and the two disagree
- a reader that meets two answers must guess, or carry logic to pick
- a delete must find every copy; one left behind is a leak, or a ghost that a reader still trusts

## .the test

> if I change this fact, how many records must I write?

- one → one home
- more than one → a duplicate identity. keep one; derive the rest at read

## .examples

### 👎 one fact, many homes

- a backup writes each version under four names, one per retention tier
- a surfer's skill level sits on the surfer, on each lesson, and on each instructor's roster

### 👍 one home, derived views

- a backup keeps one object per version; its tier is a tag on that object
- the skill level lives on the surfer; a lesson and a roster read it

## .the caveat

a cache or a read replica is not a duplicate identity: it declares itself derived, names its source, and may be dropped and rebuilt at any moment.

## .enforcement

- two records that claim one identity, with no declared source = **blocker**
- a cache that does not name its source, or cannot be rebuilt from it = **blocker**

## .see also

- `rule.forbid.duplicate-data-to-express-a-policy` — the specialization: a copy made to express a policy
- `rule.require.path-is-identity-lifecycle-is-metadata` — where the policy goes in place of the copy
