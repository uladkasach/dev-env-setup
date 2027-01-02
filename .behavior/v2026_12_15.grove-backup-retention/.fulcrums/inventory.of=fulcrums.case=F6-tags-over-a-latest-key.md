# F6 — tags, not a fixed `latest` key with prefix-expired history

## .the fork

- (a) tags: each snapshot keeps its dated key; a `ttl` tag carries its class; infra's rules read the tag
- (b) a fixed `latest` key per subject, overwritten each pass and never expired, beside a `history/` prefix that one prefix rule expires at 28 days. no tag grant, no class derivation

## .taken, why

(a). the wisher named tags and the day/week/month classes (S1); (b) keeps no month snapshot past 28 days, so it drops i002. (b) also cannot fit a chain: a chain is a base and segments under one `chain=<ts>/` prefix, never one overwritable key. and (b) gives a key a new sense each pass, against `rule.require.path-is-identity-lifecycle-is-metadata`.

## .what (b) does better

no tag grant, so no "a tag grant is a delete grant" hazard (`.what is awkward`); no derivation code; infra owes two rules, not five. if the wisher drops the month class (F4's (b)), (b) is the simpler build.

## .rework

dirty: a key-shape change touches the put, the restore, the lister, and the bound move (i010-i012), all shipped.

## .confidence, why low

85%. sure on S1 and on the chain; less sure the month class earns its cost under the $1 a year bar.

## .where

`1.vision.yield.md`, `.the mechanism`.

## .verdict

open — for the wisher.
