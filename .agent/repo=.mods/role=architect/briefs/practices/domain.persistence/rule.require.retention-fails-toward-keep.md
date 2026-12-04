# rule.require.retention-fails-toward-keep

## .what

design every retention step so its failure keeps data, never deletes it.

a retention step marks what to drop. if the mark fails, the record must stay. a failure that drops a record is unrecoverable; one that keeps it costs only storage.

## .why

- a kept record can be dropped later; a dropped one cannot be kept later
- retention steps fail in the dark: a crash, a timeout, a lost permission
- the cost asymmetry is total: storage is cheap, lost work is not

## .the test

> if this step crashes halfway, what happens to the record it touched?

- it stays → fails toward keep. fine
- it is dropped, or dropped later by default → invert the default

## .examples

### 👎 fails toward delete

- every object carries a default ttl; a step must extend it for the ones to keep. a crash in that step expires them
- a surf school drops a lesson record unless a job marks it "keep"

### 👍 fails toward keep

- an object with no tag is kept forever; only a tag set on purpose lets it expire. a crash before the tag leaves it kept
- a lesson record stays unless a job marks it "drop"

## .enforcement

- a retention step whose failure deletes, or lets a default delete = **blocker**

## .see also

- `rule.require.derived-metadata-recomputable-from-the-record` — how a missed mark heals on the next pass
- `rule.require.expiry-names-the-frozen-subject` — a retention rule must also cover a record that will never be written again
