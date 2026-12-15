# g001 — every key takes an allowed shape

## .surface

the backup bucket's key layout, as read by ahbode/infrastructure's put deny, successor grant, and purge

## .promise

every object a grove writes to the bucket has one of these keys:

- a dated subject: `grove=<slug>/bound=inside/user=<seat>/<subject path>/date=<YYYY-MM-DD>.tar.gz`
- a chain segment: `grove=<slug>/bound=inside/user=<seat>/<chain subject>/chain=<ts>/seg=<nnnn>.tar.gz`
- a proposal, into a peer's intake: `grove=<peer>/bound=intake/…` (its inner shape is set by D4)

no grove writes an object at an old address once this behavior ships.

## .since

the release of this behavior

## .relies on

- `i008-a-grove-writes-only-its-own-bound`
- `a002-the-policy-admits-the-chain-shape`

## .exclusions

observable today, promised never; infra must not build on these:

- the order in which a pass puts its objects
- the layout of files inside an archive
- any object metadata except `sha256`
- the `<subject path>` vocabulary (`org=`, `repo=`, `tree=`, `home=`): new subject kinds may appear under the same shapes
