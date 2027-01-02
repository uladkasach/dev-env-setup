# rule.always.fix-forward-under-scouts-honor

> **repair now is the default. to repair later is forbidden if it is hazardous, pointless, or bothersome.**

you see a defect, in a review or on your own. three questions decide it, and no other:

| a deferral is | when |
|---|---|
| **hazardous** | it exposes a behavioral issue |
| **pointless** | to explain and run the followup is more work than to do it now |
| **bothersome** | it needs instant rework: it makes work out of what is still greenfield |

any one is `yes` → repair it now. three `no` → later is all right, and it owes a file (`rule.always.itemize-the-cascades`).

"i was not asked", "out of scope", and "a later stone" are not among the questions.

| when… | then… |
|---|---|
| typo, stale comment, dead line, wrong path in a file you touched | pointless to defer. repair it |
| about to write "we should also…" or "i'll flag that" | ask the three, this turn |
| the part, test, or name is one this change created | bothersome to defer. repair it |
| a rename across files, a contract change, a migration of code from before this change | likely three `no`. itemize it |
| unsure it is small | try it; a revert is cheap |
| a round ends with more deferrals than repairs | the default was inverted; audit |

a large repair that ripples is never smuggled in as a small one. it is either owed now, by one of the three, and said so; or it waits.

blocker: a defect put off with any of the three a `yes`, or not asked · a deferral with no file · a rippled change smuggled in · the batch (small repairs saved for the end).

for a reviewer's concern: `--as conceded --repair now|later` (`rule.always.prove-each-disposition`).
