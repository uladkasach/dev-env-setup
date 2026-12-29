# draft dispatch: ehmpathy/rhachet-roles-bhrain

status: a draft, for review. not sent.

title: `feat(driver): each concern is conceded, deferred, or disputed on proof, and what is not done here leaves a cascade`

---

## .what

one behavior: a driver answers a reviewer's concern, and `route.stone.set` refuses the answer until it is thought through, and until the work it leaves behind has a file.

1. each answer has questions of its own. one unanswered, or one that fails → refused
2. each deferral names its `.cascades/CL…` file by path, and each dispute its `.cascades/CR…` file. no path, or no file at it → refused

a deferral is a concession, repaired later. so `--repair now|later` is new, and `now` is its default.

| answer | it wants | read from |
|---|---|---|
| `--as conceded` | reachable, rational, relevant: each `yes` | the `.taken` |
| `--as conceded --repair later` | those three; and hazardous, pointless, bothersome: each `no` | the `.taken`; and its cascade |
| `--as disputed` | at least one of the first three `no`; and baseless, reckless, orphaned: each `no` | its fulcrum, which `--why` names today |

| question | it asks |
|---|---|
| **reachable** | can it occur, from a real start? |
| **rational** | is its chance well above zero? |
| **relevant** | is it inside the scope, or exposed by it? |
| **hazardous** | does the deferral expose a behavioral issue? |
| **pointless** | is it more work to explain and run the followup than to do it now? |
| **bothersome** | does it need instant rework, and so make work from what is already greenfield? |
| **baseless** | did you argue it away, and not check it in the code or the docs? |
| **reckless** | if you are wrong, is the harm one that cannot be undone? |
| **orphaned** | does it leave work behind with no cascade? |

## .the set

six tasks, one proposal. each names the others:

| # | task | what it does | waits on |
|---|---|---|---|
| 1 | ehmpathy/rhachet-roles-bhuild#875 | the behaver collapses the ask. its promise is what `relevant` is judged by | |
| 2 | ehmpathy/rhachet-roles-ehmpathy#1935 | the architect collapses the design. each repair climbs its order | |
| **3** | ehmpathy/rhachet-roles-bhrain#957 | **this one** | |
| 4 | ehmpathy/rhachet-roles-bhuild#876 | `6.preship` refuses an unsent cascade, or an unsure dispute that is not flagged | 3, and pull ehmpathy/rhachet-roles-bhuild#601 |
| 5 | ehmpathy/rhachet-roles-bhuild#874 | the pioneer mechanizes the reminder first. the check below is its case | |
| 6 | ehmpathy/rhachet-roles-bhrain#956 | each fulcrum says whether its call can be taken back. it changes the same briefs, so one lands first. a dispute is a fulcrum: where `revoke` is there, `reckless` is read from it, and not asked twice | |

## .why a dispute has its own three

a dispute does not ask the inverse of a concession, since it goes wrong the other way. a driver concedes wrongly when it agrees too fast. it disputes wrongly when it wants out of the work.

## .the check

the driver writes these docs already. so no answer flags: the command opens the doc and looks. in the `.taken`:

```md
## blocker.1
- reachable: yes. a deploy ends the process between the two writes (cancelLesson.ts:18, :23)
- rational: yes. three deploys a day
- relevant: yes. it breaks "its board is free"
```

with `--repair later`, one more line:

```md
- later: .cascades/CL001-audit-field-name.md
```

in the fulcrum of a dispute:

```md
---
disputes: <reviewer>/<round>/<concern>
confidence: 70%
verdict: null         # upheld or overturned, once the sponsor rules. under 90% alone
---
- relevant: no. the promise is "the lesson is off, and its board is free"
- baseless: no. the notifier sends it (notify.ts:12)
- reckless: no. a resend cures it
- orphaned: no. .cascades/CR001-notify-resend.md
```

with one absent:

```
✋ ConstraintError: blocker.1 has not been considered in full
   ├─ in: .reviews/peer/….taken.by_self.<reviewer>.md
   ├─ reachable    yes
   ├─ rational     ?   is its chance well above zero?
   ├─ relevant     ?   is it inside the scope, or exposed by it?
   └─ answer each there, with a yes or a no and why, then run this again
```

where an answer fails, it prints the way out:

| choice | refused when |
|---|---|
| `--as conceded` | any of the three is `no` → dispute it |
| `--repair now` | its section names a `CL` → it is a later one: `--repair later` |
| `--repair later` | any of its three is `yes` → `--repair now` · it names no `CL`, or no file is there → write it |
| `--as disputed` | none of the first three is `no` → concede it · `baseless: yes` → go and check · `reckless: yes` → concede it · `orphaned: yes`, or it names no `CR` and does not say `none` with a why, or no file is there → write it · `disputes` or `confidence` is absent → add it |

`yes` and `no`, never `pass` and `fail`: "hazardous: pass" can be read both ways.

## .the cascades

a **cascade** = work the route found, and does not do. `.seeds/` is what came in, `.fulcrums/` is what was decided, `.cascades/` is what goes out.

| | kind | it is | from |
|---|---|---|---|
| **CL** | cascade, later | ours, put off | a concession with `--repair later`, or the driver's own eye |
| **CR** | cascade, reseed | not this route's: a defect another owns, or a rule that misled a reviewer | a dispute, or the driver's own eye |

so a later one never names a `CR`, and a dispute never names a `CL`. the path of each is `$route/.cascades/CL$00N-$slug.md` or `$route/.cascades/CR$00N-$slug.md`, with its kind in the name and nowhere else:

```md
---
from: self            # or <reviewer>/<round>/<concern>
repo: <org>/<repo>    # who owes the repair
task: null            # its task, once sent
hazardous: no         # these three in a CL alone
pointless: no
bothersome: no
---
# what is owed
```

- never deleted. one that is repaired after all, or no longer so, says `task: dropped. <why>`
- the approval halt that is there today lists each file, and each dispute under 90%: the list ehmpathy/rhachet-roles-bhrain#746 asks for, derived, so nobody keeps it by hand. it refuses no approval
- a `CL` the driver found by its own eye meets no `--as` command, so `--as arrived` asks the three of it
- where a rule misled the reviewer: one per rule, however many times it misfired. where none did, the dispute says `orphaned: no. none, <why>`

bhrain itemizes them, and no more: it says no word on how a task is sent, per ehmpathy/rhachet-roles-bhrain#655. they wait in the route while it builds, since what it decides may change. bhuild sends them at the shipgate and checks that none is left at `task: null` (task 4).

inside a route this replaces the dream and its `$route/dreams/` symlink. a dream stays for work found with no route.

## .no more humans in the loop

no answer here halts for a human. the driver is trusted to decide a dispute, records it as a fulcrum with how sure it is, and drives on.

this and task 4 take the place of ehmpathy/rhachet-roles-bhrain#744:

| a dispute | #744 asks | now |
|---|---|---|
| at 90% or more | a task to fix the rule that misled the reviewer | the same, as its `CR` |
| under 90% | a halt for a human | no halt. it is flagged in the pull description, and `6.preship` refuses while it is not. its `CR` is not sent until the sponsor rules on it there (task 4) |
| its attributes | a set in frontmatter, and a linter at each stop | three, `disputes`, `confidence`, and `verdict`, checked by the command that records it |

## .the engine reminds, the reviewer judges

the engine sees that an answer is there, and that it fits. it cannot see whether it is true, and does not try: no cites, no rates, no quotes. the next round's reviewer reads the why, and an untrue one is a blocker. if drivers are seen to answer by reflex, a check of the why is the next step, with that as its evidence.

## .why

- to concede is the easy answer today, so a driver concedes all of it, and each repair that adds a part gives the next round more to find. one route conceded about 270 points and disputed none, over 21 rounds (ehmpathy/rhachet-roles-bhrain#953)
- "later" has no home of its own. it hides as a dream, or as a dispute parked on a fulcrum (ehmpathy/rhachet-roles-bhrain#746), and is found again only if a human asks. in one change a lock was new, and its test was put off as a dream (a pull review, 2026-12-09)

a brief alone is skipped under load. a question at the moment of the choice is not. #953 and ehmpathy/rhachet-roles-bhrain#954 asked for proposals: this is the first, cheap step. #494, #498, #478, ehmpathy/rhachet-roles-bhuild#462, and ehmpathy/rhachet-roles-ehmpathy#1278 each say in part when later is all right. the three tests gather them.

## .the briefs that go with it

written, and live as mods in `uladkasach/dev-env-setup` (on its branch `beav/feat-grove-reorg`, until that merges), under `.agent/repo=.mods/`:

| role | brief | what it does |
|---|---|---|
| driver | `rule.always.prove-each-disposition` (new) | which answer, and now or later |
| driver | `rule.always.itemize-the-cascades` (new) | one file per piece of work left behind |
| driver | `rule.always.absorb-every-concern` (amended) | a concession is no longer the default |
| driver | `rule.always.fix-forward-under-scouts-honor` (amended) | the three tests decide now or later, in place of "safe" and "clean" |
| driver, learner | `rule.always.catch-dreams-for-followups` (amended) | only for work found with no route |
| reviewer | `rule.require.blockers-prove-their-harm` (new) | a blocker arrives with its three questions answered |
| reviewer | `rule.require.grade-each-disposition` (new) | is each answer true? |

one word to watch: a rewind "cascades" to later stones, as a verb. if the two blur, reword the rewind.

## .done when

each is red with the check removed, and green with it:

1. an answer whose doc leaves a question open → refused, and each open question is printed, with the path to the doc
2. a concession with a `no` on its three → refused, and the dispute command is printed
3. a dispute with no `no` on the first three, or a `yes` on any of its own → refused, and the way out is printed
4. `--repair later` with a `yes` on any of its three → refused, and `--repair now` is printed
5. `--repair later` with no path to a `CL`, or a dispute with no path to a `CR` and no `none` → refused, and the path it is owed at is printed. the same where no file is at that path, or it is of the other kind. `--repair now` beside a `CL` → refused
6. an arrival with a `CL` that lacks one of the three, or says `yes` → refused, and the file is named
7. an approval halt lists each cascade, with its kind and its repo, and each dispute under 90%. a route with none → no word of them, and an approval is never refused for one
8. a dispute whose fulcrum lacks `disputes` or `confidence` → refused, and the absent one is named
9. each answer that passes → let through, and the drive goes on with no halt
