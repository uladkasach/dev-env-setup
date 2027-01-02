# a004 — the purge spares an unmoved snapshot

## .claim

infra's purge of the old addresses keeps the newest snapshot of each subject until its copy exists in the bound, and each chain until the backfill has made it one whole file there (`git.grove.backup.backfill --what chains`, which lists both addresses). every older snapshot in the old lane is redundant [i016]: the purge may drop it at once, and the 30-day recovery covers a mistake [i005].

## .about

ahbode/infrastructure — the admin purge

## .why not converted

the purge runs on infra's tools and grant. this repo cannot stop a delete; it can only say which subjects remain unmoved.

## .evidence

| evidence | strength | source |
|---|---|---|
| the handoff's purge plan refuses the old keys of a subject with no bounded newest | their contract (prose) | the handoff, purge step |

## .blast radius

a subject's newest snapshot deleted before its copy lands: that subject is lost, with no restore and no trace in the bound. older history beyond the archive is lost alike if the purge drops it (a005).

## .on break

| break | required response |
|---|---|
| a snapshot is purged before its copy | cannot be absorbed: a delete is final past recovery (i005, i006). surfaced before the purge: each grove reports which of its subjects remain unmoved, so the purge has a list to check against |
| the purge keeps a moved snapshot | absorbed: a read from the bound never sees the old address |

## .feeds

- `i010-a-subject-stays-restorable-across-the-move`

## .review by

before the purge runs
