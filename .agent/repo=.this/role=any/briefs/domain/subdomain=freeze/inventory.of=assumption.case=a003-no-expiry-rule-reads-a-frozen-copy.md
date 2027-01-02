# a003 — no expiry rule reads a frozen copy

## .claim

no expiry rule of the backup bucket reads the class of a frozen copy, nor an object with no class.

## .about

ahbode/infrastructure — ours, across a release boundary.

## .why not converted

the rules sit on the bucket, and a grove may not set them.

## .evidence

| evidence | strength | source |
|---|---|---|
| infra's main expires no current object at all, and names no expiry for a frozen one | their contract | a test here reads it at each run, first on 2026-12-30 |
| infra is asked for this same claim, with the policy line that proves it | owed | their answer a007, due before any expiry rule turns on |

## .blast radius

a crew in the backup for longer than the rule's time is lost, with no copy on any grove.

## .on break

| break | required response |
|---|---|
| infra declares a rule that expires an object by its age alone, or a frozen one | surfaced at our next test run |

## .feeds

- `[freeze.i001]`
- `[freeze.i002]`

## .review by

2027-06-30, and before infra turns its expiry rules on
