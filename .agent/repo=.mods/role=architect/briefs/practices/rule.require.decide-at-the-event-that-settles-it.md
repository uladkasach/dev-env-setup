# rule.require.decide-at-the-event-that-settles-it

## .what

decide a fact at the event that makes it certain, never at the write that first records its subject.

some facts about a record depend on the future: "the newest copy of its week", "the last lesson of the season", "the final bid". at write time they are a guess. the event that settles them comes later: the next copy, the season close, the auction close. decide there.

## .why

- a fact decided too early is a guess; the system then pays to hedge it
- the two usual hedges each cost: duplicate the record into every slot it might fill, or settle for a weaker fact that is knowable early ("first of the week" in place of "newest")
- at the settle event, the fact is a pure read of two records; no hedge, no copy

## .the test

> does this fact depend on a record not yet written?

- yes → find the event that writes that record. decide there
- no → decide at write

## .examples

### 👎 decided at write

a backup tags each upload "weekly" in case it ends up the newest of its week. it cannot know, so it writes a copy into every tier, and lets each tier's last write win.

a surf school marks each lesson "season final" when it is booked, then must unmark it each time a later lesson is booked.

### 👍 decided at the settle event

when a new upload lands, it tags its predecessor: same week → `daily`, new week of the same month → `weekly`, new month → `monthly`. the predecessor's place is now certain.

when the season closes, the school marks its last lesson. one write, no unmark.

## .enforcement

- a fact that depends on a later record, decided at write = **blocker**
- a hedge (duplicate record, weaker fact) taken where the settle event was available = **blocker**

## .see also

- `rule.forbid.duplicate-data-to-express-a-policy` — the hedge this rule removes
- `rule.require.derived-metadata-recomputable-from-the-record` — why the settled fact can always be re-derived
