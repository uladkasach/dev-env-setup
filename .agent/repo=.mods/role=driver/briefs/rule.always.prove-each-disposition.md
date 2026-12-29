# rule.always.prove-each-disposition

> **each concern is conceded or disputed, and a concession is repaired now or later. each choice has
> its own questions, and none is free. ask them before you choose, and write each answer where you
> explain it: a concession in the `.taken`, a deferral in its cascade, a dispute in its fulcrum.**

to concede each point that sounds true grows a design and never converges: each added part gives the
next round more to find. to dispute what you would rather not do ships the defect.

## .is it real, and ours?

| question | it asks | evidence |
|---|---|---|
| **reachable** | can it occur? | the steps from a real start to the harm, each with a cite |
| **rational** | is its chance well above zero? | a count, a rate, or a past case. "it could" is none |
| **relevant** | is it inside the scope, or exposed by it? | the line of the promise it breaks, quoted; or what this change makes newly possible |

three `yes` → concede. any `no` → dispute.

one line per question: `- rational: yes. three deploys a day`.

⚠️ weigh the chance against the harm. a loss that cannot be undone, or a breach, is worth a repair at
a chance that a cosmetic fault is not.

## .to dispute, a dispute is

yours to decide: you are trusted with it, and no human is asked. record it as a fulcrum, with `disputes: <reviewer>/<round>/<concern>` and `confidence: NN%` at its head, and drive on. one under 90% is named in the pull description, under "disputes to check", so the sponsor rules on it there; its `CR` waits for that.

name which of the three fails. then doubt yourself. the dispute is forbidden while it is any of these:

| it is | when | the way out |
|---|---|---|
| **baseless** | you argued it away, and did not check it in the code or the docs | go and check |
| **reckless** | if you are wrong, the harm cannot be undone | concede it |
| **orphaned** | what it leaves behind has no cascade | write its `CR`, and name it by path (`rule.always.itemize-the-cascades`) |

each dispute leaves one of two behind, as a `CR`:

- real, but another's → a cascade to the owner of the **defect**
- not real → a cascade to the owner of the **rule** that misled the reviewer, so it is not raised again. one per rule, however many times it misfired. no rule did → `none`, and why

## .to concede: now, or later

now is the default. later is forbidden if the deferral is any of these:

| it is | when |
|---|---|
| **hazardous** | it exposes a behavioral issue |
| **pointless** | to explain and run the followup is more work than to do it now |
| **bothersome** | it needs instant rework: it makes work out of what is still greenfield |

three `no` → later, and name its `CL` by path (`rule.always.itemize-the-cascades`). "out of scope", "its own
pr", and "the budget is low" answer none of the three.

## .then collapse, before you add

a repair climbs `rule.require.complexity-collapse` (architect): eliminate → reuse → constrain → add.
write which rung, and why no earlier one could work.

## .the cues

| when… | then… |
|---|---|
| a concern is about a part you added to answer an earlier concern | 🔴 sharpest cue. remove that part before you repair it |
| the same theme comes back in a second round | ask whether the theme belongs at all |
| you concede a whole round, with no dispute | ask again on each. a round of all true, all ours is rare |
| the design grew this round, and the blocker count did not fall | cut before you arrive again |
| the scenario ends in "then the human would have to choose" | the choice may be the human's, and the tool has outgrown its job |
| you can already write the exact repair for what you would defer | the deferral is pointless |
| you would defer a part, a test, or a name that this change created | the deferral is bothersome |

## .examples

`cancelLesson` promises: the lesson is off, and its board is free.

- 👎 "the surfer may not see the email" → concede, add a read receipt. next round: "the receipt can be late" → concede, add a timer
- 👍 "the surfer may not see the email" → dispute. fails **relevant**: the promise is *"the lesson is off, and its board is free"*. not baseless: the notifier sends it (`notify.ts:12`). not reckless: a resend cures it. not orphaned: `.cascades/CR001-notify-resend.md`, for the notifier's repo
- 👍 "a cancel cut midway leaves the board taken" → concede, now. reachable: a deploy ends the process between two writes. rational: three deploys a day. relevant: *"its board is free"*. rung: eliminate, one transaction
- 👍 "the audit of a cancel uses an old field name" → concede, later. not hazardous: the audit reads both names. not pointless: nine readers in four other services. not bothersome: this change wrote none of them. `.cascades/CL001-audit-field-name.md`
- 👎 "a cancel shows an error, then works" → later, "cosmetic". it is **hazardous**
- 👎 "the new lock has no test" → later, "its own pr". it is **bothersome**: this change wrote the lock

## .enforcement

- a concession or a dispute with a question of its own unanswered = **blocker**
- a dispute that is baseless, reckless, or orphaned = **blocker**
- a halt for a human to settle a concern = **blocker**. decide it, record it, drive on
- a deferral that is hazardous, pointless, or bothersome = **blocker**
- a repair by an added part, with no word on the earlier rungs = **blocker**

## .see also

- `rule.always.concede-with-a-severity` — the grade, once you concede. an `urgent` one is never deferred
- `rule.always.absorb-every-concern` — each concern owes a disposition; this says which
