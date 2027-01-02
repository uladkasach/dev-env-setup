# rule.require.treat-a-deletion-trigger-as-a-delete-grant

## .what

a permission to set metadata that triggers a delete IS a permission to delete. guard it as one.

a ttl, an expiry tag, a "drop" status, or a lifecycle class that a platform acts on turns a write of metadata into a delete, once the platform runs. a principal that may write that metadata may delete, with a delay.

## .why

- the delete happens later, by the platform, so a deny on the delete verb does not stop it
- the grant reads harmless in review ("it may only tag"), so it slips past the guard a delete grant would meet
- a compromised principal with that grant can erase what it was meant to protect

## .the test

> if this principal sets this field to its worst value, what does the platform drop?

- naught → an ordinary write grant
- a record → a delete grant. apply every guard a delete grant gets

## .the guards

- keep a recoverable version: versioned storage, with deleted versions kept for a fixed window
- deny the principal any delete of those kept versions
- restrict the values it may set (`daily` / `weekly` / `monthly`, never an arbitrary ttl)
- alarm on a burst of trigger writes

## .examples

### 👎 the trigger treated as a write

a backup grove may tag its objects; a lifecycle rule deletes `ttl=daily` objects at 14 days. the grove has no delete grant, so review calls it safe. a hacked grove tags its own latest copy `ttl=daily`, and it is gone two weeks later.

### 👍 the trigger treated as a delete

the same grant, plus: the bucket keeps deleted versions for 30 days, the grove may not delete a version, and it may set only the three tier values. a mis-tag is recoverable for a month.

## .enforcement

- a grant to set a delete trigger, with none of the guards = **blocker**
- a review that calls a trigger grant "no delete rights" = **blocker**

## .see also

- `rule.require.retention-fails-toward-keep` — the default this grant can override
- `rule.forbid.identity-shaped-by-a-filter` — the trade that moved policy from an immutable key to a mutable tag
