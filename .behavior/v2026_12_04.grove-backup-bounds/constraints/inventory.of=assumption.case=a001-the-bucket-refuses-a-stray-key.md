# a001 — the bucket refuses a stray key

## .claim

the backup bucket refuses any put whose key is not one of its allowed shapes, from any principal, the admin included.

## .about

ahbode/infrastructure — the bucket policy (the put deny of the isolation handoff)

## .why not converted

the bucket is infra's; this repo cannot make the bucket refuse aught. our own side of the line is i008, which we keep regardless.

## .evidence

| evidence | strength | source |
|---|---|---|
| the isolation handoff declares the put deny | their contract (prose) | the handoff from ahbode/infrastructure, D1 |
| a put of a stray key from the grove seat is refused | a test against the real dependency (owed) | a play that cites `[a001]` |

## .blast radius

a stray key accepted: it sits outside every bound, beyond retention and purge; a defect in our key build would go unseen.

## .on break

| break | required response |
|---|---|
| a stray key is accepted | absorbed for this repo's writes: every key we build takes an allowed shape (i008); surfaced by the a001 play, which fails if the stray put lands |

## .feeds

- `i008-a-grove-writes-only-its-own-bound`

## .review by

2027-03-01
