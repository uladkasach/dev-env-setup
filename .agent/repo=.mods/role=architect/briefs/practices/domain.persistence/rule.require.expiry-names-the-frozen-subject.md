# rule.require.expiry-names-the-frozen-subject

## .what

every expiry rule must say what happens to a subject that will never be written again. and an age rule alone can never express "keep the newest".

an age rule ("delete after 14 days") reads fine while its subjects keep writing. a subject that stops (a quiet record, a retired source, a closed account) ages past the rule, and its last copy goes with the rest.

## .why

- the newest copy of a quiet subject is also its oldest: an age rule cannot tell it from stale history
- a frozen subject is rare in a test and common in production: every retired source becomes one
- the loss is silent: the rule worked as written

## .the test

> take a subject that stops today. what does this rule keep of it a year from now?

- its newest copy, at least → the rule names the frozen subject. fine
- naught → add an exempt class for the newest copy, or a rule that does not count age alone

## .examples

### 👎 an age rule over everything

- a backup deletes every object older than 30 days. a tree untouched for two months loses its only copy; a retired grove loses its whole backup
- a surf school purges lesson records after a year. a surfer who stopped two years ago loses the record of every lesson

### 👍 the frozen subject named

- the newest copy carries no expiry tag, and no rule matches an untagged object; only a copy superseded by a newer one can expire
- the school keeps each surfer's last lesson; only history behind it expires

## .enforcement

- an expiry rule with no answer for a subject that stops = **blocker**
- an age rule used to express "keep the newest" = **blocker**

## .see also

- `rule.require.retention-fails-toward-keep` — the peer: failure keeps
- `rule.require.decide-at-the-event-that-settles-it` — "superseded" is the settle event that makes the newest exempt
