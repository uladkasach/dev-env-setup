# rule.forbid.identity-shaped-by-a-filter

## .what

never reshape a record's identity to fit what a tool can filter on. keep the identity natural; feed the tool the dimension it can match.

a tool's filter has limits (a prefix with no wildcard, an index on one column, a route with one segment). to bend a key to those limits trades a durable identity for one tool's convenience.

## .why

- the identity outlives the tool; the next tool has other limits
- a bent identity reads backward to every human and every other reader
- the tool usually offers a second dimension (a tag, a label, a metadata field) built for exactly this

## .the test

> would this key be shaped this way if the tool did not exist?

- yes → natural identity. fine
- no → find the dimension the tool can match on, and leave the key alone

## .examples

### 👎 the key bent to the filter

a lifecycle rule matches only a key prefix, with no wildcard, so the backup key becomes `tier=daily/grove=<g>/<unit>/…`: tier first, grove second, against how every reader thinks of it.

a dashboard filters by one url segment, so lessons move to `/lessons/<status>/<id>`.

### 👍 the key natural, the filter fed

the key stays `grove=<g>/<unit>/date=…`; a tag carries the tier, and the lifecycle rule filters by tag.

the url stays `/lessons/<id>`; the dashboard filters on a status field.

## .the caveat

the second dimension may carry a trade of its own. a tag can be changed after write; a key cannot. name that trade, and guard it (`rule.require.treat-a-deletion-trigger-as-a-delete-grant`).

## .enforcement

- a key reshaped to fit a tool's filter, where the tool offers another dimension = **blocker**

## .see also

- `rule.require.path-is-identity-lifecycle-is-metadata` — the parent: a path is identity
- `rule.prefer.platform-native-policy-over-a-maintenance-burden` — use the tool, but on its own terms
