# rule.forbid.duplicate-data-to-express-a-policy

## .what

never copy a record to express a policy about it. attach the policy to the one record.

a copy per policy slot (one per tier, one per audience, one per report) declares a policy as a location. the policy belongs on the record, as metadata.

## .why

- each copy costs storage, a write, and a delete
- the copies drift: a fix to one does not reach the rest
- the copy count grows with the policy count, not with the data

## .the test

> is this copy here because the data differs, or because a policy differs?

- the data differs → a distinct record; fine
- only a policy differs → cut the copy. put the policy on the record

## .examples

### 👎 a copy per slot

- a backup writes each version as `latest`, `daily`, `weekly`, and `monthly` copies, so a lifecycle rule can match each tier by name
- a surf school keeps one lesson record for the instructor view and one for the surfer view

### 👍 one record, the policy on it

- one object per version; a tag says how long to keep it
- one lesson record; each view reads the fields it needs

## .enforcement

- a record copied only to express a policy = **blocker**

## .see also

- `rule.forbid.duplicate-identities` — the parent: one fact, one home
- `rule.require.decide-at-the-event-that-settles-it` — how a policy that depends on the future avoids the copy
