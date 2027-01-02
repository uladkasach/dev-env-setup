---
disputes: enroll-blueprint-arch-defects/i011/nitpick.4
confidence: 92%
verdict: null
---
# F46 — the engine is installed file by file, as it is today

- the fork: install each version into a dir named by its hash and switch one link; or keep the copy, file by file, that the bundle has now
- taken: keep it

which of the three fails:

- reachable: yes. a provision cut between two copies leaves an old file beside a new one
- rational: **no**. a dozen small files are copied in well under a second, by one run a human or a driver reads to its end, a handful of times in all. no such cut is on record
- relevant: yes

and doubt:

- baseless: no. `provision.verify.sh` diffs each installed file against the checkout, and prints ✋ with the fix for each that differs. it runs in every plan and after every apply, so a cut install is named, and the rerun mends it
- reckless: no. a wrong pack is caught where it matters: the proof at cold lays it aside and compares it with the tree before the tree goes
- orphaned: none. no rule misled here

rework: clean. the bundle can take a dir per version later, with no change to a caller
