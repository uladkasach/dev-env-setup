# draft dispatch: ehmpathy/rhachet-roles-bhuild

status: a draft, for review. not sent.

title: `feat(behaver): 6.preship refuses while a cascade is not sent, or an unsure dispute is not flagged in the pull description`

---

## .what

a route may ship only when what it put off, and what it was unsure of, is in the open. one judge, with two checks:

| check | it refuses while | on |
|---|---|---|
| `dispatched?` | a cascade that is decided has no task | `6.preship`, `7.reflect` |
| `flagged?` | a dispute under 90% is not named in the pull description | `6.preship` |

```yaml
judges:
  - $rhachet run --repo bhuild --skill route.ship.judge --mechanism dispatched? --stone $stone --route $route
  - $rhachet run --repo bhuild --skill route.ship.judge --mechanism flagged? --stone $stone --route $route
```

both settle a fact: there is a task, or there is not. the line is there, or it is not. so neither needs a reviewer, or a brief to remember. any other guard can add them.

## .the set

six tasks, one proposal. each names the others:

| # | task | what it does | waits on |
|---|---|---|---|
| 1 | ehmpathy/rhachet-roles-bhuild#875 | the behaver collapses the ask | |
| 2 | ehmpathy/rhachet-roles-ehmpathy#1935 | the architect collapses the design | |
| 3 | ehmpathy/rhachet-roles-bhrain#957 | the driver proves each answer, and leaves a cascade | |
| **4** | ehmpathy/rhachet-roles-bhuild#876 | **this one** | 3, and pull ehmpathy/rhachet-roles-bhuild#601 |
| 5 | ehmpathy/rhachet-roles-bhuild#874 | the pioneer mechanizes the reminder first | |
| 6 | ehmpathy/rhachet-roles-bhrain#956 | each fulcrum says whether its call can be taken back | |

## .dispatched?

a **cascade** is work the route found and does not do: a **CL** (cascade, later: ours, put off) or a **CR** (cascade, reseed: another owner's). the driver writes one file each, `$route/.cascades/CL$00N-$slug.md` or `CR$00N-$slug.md`, with `repo:` and `task:` (task 3). this check reads them.

| each file | it says |
|---|---|
| `task:` names an issue that exists | passed |
| `task: dropped.`, with a why | passed, and listed |
| `task: null`, from a dispute under 90% that the sponsor has not ruled on | not to be sent yet. passed at `6.preship`, and listed as undecided · refused at `7.reflect`, until it is ruled |
| any other `task: null`, and the radio is open | refused, and it prints: still true? then the push command for that file. if not, `dropped`, and why |
| a file that an answer names is gone | refused, and it names the concern it was owed for |
| its push waits in `$route/.radio/` | refused, and it prints the one command a human runs: `rhx radio.uses --global allow` |
| none | passed |

when they are sent:

| the route is | a cascade is |
|---|---|
| up to and through verification | enqueued in the route, and not sent. what the route decides may still change as it builds |
| at `6.preship`, the shipgate | read again, one by one: still true → sent · repaired, or no longer so → `task: dropped. <why>`. never deleted |
| at `7.reflect` | new ones appear: a lesson, or a cure, for the repo that owns it is a **CR**. each is sent before the route closes |

so reflect needs no way of its own to carry a lesson out, and a task never goes out for a thought the route later drops. one exception: harm that is live at its owner now, and will not wait.

**an unsure one is never sent until it is decided.** its dispute may be wrong, and then the task would ask another repo to fix a rule that was right. the sponsor rules where they review the pull already, and the driver writes it on the fulcrum, `verdict: upheld | overturned`:

| the sponsor | then |
|---|---|
| upholds the dispute, by a word on it or by approval of the pull that names it | its `CR` is sent |
| overturns it | the driver concedes and repairs it in the same pull, and the `CR` says `task: dropped. overturned` |

so no work halts for it: the route is built, green, and open for review. its close alone waits, on a review that was owed anyway.

`rhx radio.task.push --from <cascade file>` takes the title, the body, and the repo from the file, and writes the task's number back into `task:`. so no one copies a link by hand, and a second push of the same file finds the first (ehmpathy/rhachet-roles-bhuild#669 and ehmpathy/rhachet-roles-bhuild#574 ask for the same on a dream).

## .flagged?

the driver settles each dispute itself, and no dispute halts the drive (task 3). so the sponsor must see the unsure ones where the change is reviewed: in the pull description.

each dispute has a fulcrum, with `disputes:` and `confidence:` at its head (task 3). under 90% → it owes a line in the description:

```md
## disputes to check

| confidence | the reviewer said | we said | |
|---|---|---|---|
| 70% | the surfer may not see the email | not ours: the notifier sends it | [F12](<link>) |
```

| the description | the check |
|---|---|
| names each one, by its fulcrum and its confidence | passed |
| lacks one, or has another confidence for it | refused, and it prints the whole section, ready to paste, with `rhx git.pull.description.set` |
| the route has no dispute under 90% | passed, and no section is owed |
| there is no pull, since the push was refused (F10 of pull 601) | passed, and it prints the section for whoever opens the pull |

- it reads the live description, never a copy in the route
- it lists the unsure ones alone. a sure one waits on no verdict, so its `CR` is sent at the shipgate

## .why

- a cascade nobody sent is work nobody does. today it ships only if a human asks "what have we dispatched?" (ehmpathy/rhachet-roles-bhuild#379 measured six of them, up to five days each)
- a dispute nobody sees ships under a human's approval, and is found later by hand (ehmpathy/rhachet-roles-bhrain#744, where three of them were)

## .its peers

- pull ehmpathy/rhachet-roles-bhuild#601, for ehmpathy/rhachet-roles-bhuild#590: the two stones this judge sits on. it follows that pull, with the judge lines on its two guards
- a repo with no push opt-in (F1 of pull 601, for pii) sends no task on its own: `dispatched?` passes, and lists each file for a human to send
- ehmpathy/rhachet-roles-bhrain#744: `flagged?` takes the place of its halt under 90%
- ehmpathy/rhachet-roles-bhrain#655: why the driver writes the files, and the sends live here
- ehmpathy/rhachet-roles-bhuild#508: a followup for another repo goes from the route, never through a dream. that stands. it asks for the push at the moment the followup is found; this moves the push to the shipgate
- ehmpathy/rhachet-roles-bhuild#379: the nudge at each stop. before the shipgate it should stay quiet on a cascade: to wait is right there

## .done when

1. a route with a cascade at `task: null` → `6.preship` is refused, and the push command is printed
2. the same route, once pushed → `task:` is filled, and the stone passes
3. the same route, at `task: dropped.` with a why → passes, and lists it. with no why, or with the file deleted → refused
4. a push that waits on the radio → refused, and the human's command is printed
5. a stone before `6.preship`, with a cascade at `task: null` → passes
6. a cascade raised at `7.reflect` with `task: null` → `7.reflect` is refused
7. a dispute at 70% that the description does not name → `6.preship` is refused, and the section is printed. once pasted → passes
8. a dispute at 95% → no line is owed
9. the `CR` of a dispute at 70%, not ruled on → `6.preship` passes and lists it, and prints no push command for it. `7.reflect` is refused. ruled `upheld` → the push command is printed. ruled `overturned` → `dropped` is asked for, never a push
10. a route with no cascades and no unsure dispute → passes with no word
11. each judge line, added to another stone's guard → works there with no other change
