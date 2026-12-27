# F7 — a frozen keeper tags `ttl=frozen` and archives to `GLACIER_IR`

## .the fork

a frozen tree's dir is gone, so the 21-day refresh can never re-put its keeper. either it rides as `ttl=keep` (to `DEEP_ARCHIVE` at 30 days: 12–48h thaw, admin past 90 days), or it carries a sixth tag, `ttl=frozen`, that archives to `GLACIER_IR` (read at once, ~$0.004 per GB-month, 90-day minimum).

## .taken, why

`ttl=frozen`: the freeze plan wants an instant restore (its F3 named standard-ia), and `GLACIER_IR` gives one at a lower price. the tag is one more grant value and one more rule.

## .rework, why clean

a tag value and a rule; no key moves. a swap to `DEEP_ARCHIVE` is a rule edit.

## .confidence, why 75%

the cheaper `ttl=keep` path trades thaw time for cents; the wisher may accept a slow thaw for an idle tree. whether `GLACIER_IR` accepts a transition under 30 days is [research].

## .verdict

settled by the wisher (S15): `ttl=frozen`, `GLACIER_IR` at 30 days, then `DEEP_ARCHIVE` at 365.

## .where

`1.vision.yield.md`, `.a frozen tree` and rule 6.
