# F14 — the put lands untagged, then one tag call sets `ttl=keep`

## .the fork

the vision sets `ttl=keep` in the put itself (the `x-amz-tagging` header), so no object is ever untagged. the put today is `aws s3 cp … --metadata sha256=<sha>` (`grove.backup.operations.sh:666-671`), which uploads a large tar in parts. either:

- **a.** move the put to `s3api put-object` with its tag flag (one request, a 5 GB cap per object), or to a hand-run multipart upload with the tag on its create call, or
- **b.** keep `s3 cp` and follow each put with one `put-object-tagging ttl=keep`.

## .taken, why

**b**, until the 3.1.1 answer on whether `s3 cp` can tag at all lands. a crash between the two calls leaves the object untagged, which i007 keeps; the next pass tags it. so the gap fails toward keep, and the put path (multipart, its retries, its progress) stays the one the backup already trusts. a refused tag call is the "no grant" decline; the backup has already landed, so the vision's fallback put (a tagged put refused, then put again untagged) is no longer needed.

## .what the research found (`3.1.1.research.external.product.flagged._.yield.md`, topic 4)

- `aws s3 cp` had no tag flag until cli v2 2.39.5 (2026-11-05), which adds `--tags key value`; how it tags a multipart upload is unconfirmed
- `s3api put-object` with a tag is capped at 5 GB per request, too small for a large tree tar
- a put then `put-object-tagging` is valid; the tag call bills as one PUT-class request (~$5 per million); strong read-after-write means no stale read between the two
- the one risk is a tag call that never lands, which leaves the object untagged, which i007 keeps

so **b** holds. the run lock (`grove-backup:279-283`) means no second put of the same key can land between the put and its tag. once the grove's cli is pinned at 2.39.5+ and `--tags` is proven on a multipart put, the tag can ride the put in one call: a change inside `grove_backup_s3_put` alone.

## .rework, why clean

the tag call sits in one function beside the put (`grove_backup_s3_put`); a move to a tagged put later changes that one function.

## .confidence, why 90%

a tree tar under 5 GB could ride one tagged `put-object` and skip a request; the cost of that request is ~$0.005 per 1,000, so the gain is cents.

## .where

`3.3.1.blueprint.product.yield.md`, the put codepath. the vision's `.one key, one tag` reads "in the same `PutObject`"; the blueprint says the deviation and why.
