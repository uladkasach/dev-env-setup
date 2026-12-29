# draft dispatch: ehmpathy/rhachet-roles-bhuild

status: a draft, for review. not sent.

title: `feat(behaver): requirement-collapse and its forbid peer: one promise, what is not ours, and no growth after the vision`

---

## .what

two rules for the behaver, and one amended:

| rule | it says |
|---|---|
| `rule.require.requirement-collapse` (new) | before design, collapse the ask: disown → eliminate → merge → refuse → require. the vision has a one-sentence promise, and a "not ours" list with owners |
| `rule.forbid.requirement-expansion` (new) | after the vision, nobody but the sponsor widens what the behavior must do |
| `rule.require.experience-catalog-evolution` (amended) | a new experience is first asked "is it ours?". only then does it enter the catalog |

## .why

today the catalog rule says only to grow: each experience found at a later stage must enter the contract. no rule asks whether it belongs. so a reviewer's "what if" becomes a criterion, then a part, then tests, and the next round finds the corners of that part.

one route measured it: a tool that puts a crew to sleep and wakes it grew to track pull requests, read approvals, and tell the crew what to do next. each step looked sane. the sponsor cut it in one line: that is the director's choice, not the tool's. it had cost a third of the blockers over five review rounds.

## .where

`src/domain.roles/behaver/briefs/practices/behavior.vision/`. each is written, with its `.md.min`, and live as a mod in `uladkasach/dev-env-setup` (on its branch `beav/feat-grove-reorg`, until that merges), under `.agent/repo=.mods/role=behaver/`. take them as they are, or better them.

- both new rules are `say`: they fire as a requirement is written, not when a reader looks one up
- a self review at 1.vision: "is there one promise, and does each requirement name the words it serves?"
- a self review at 2.x and 3.3.1: "what did this stage add that the vision did not ask for?"
- the vision template gains `## promise` and `## not ours`

## .the set

six tasks, one proposal. each names the others:

| # | task | what it does | waits on |
|---|---|---|---|
| **1** | ehmpathy/rhachet-roles-bhuild#875 | **this one** | |
| 2 | ehmpathy/rhachet-roles-ehmpathy#1935 | the architect collapses the design: the same climb, over its parts | |
| 3 | ehmpathy/rhachet-roles-bhrain#957 | the driver proves each answer, and leaves a cascade. its `relevant: no` is how a late off-scope concern is refused | |
| 4 | ehmpathy/rhachet-roles-bhuild#876 | `6.preship` refuses an unsent cascade, or an unsure dispute that is not flagged | 3, and pull ehmpathy/rhachet-roles-bhuild#601 |
| 5 | ehmpathy/rhachet-roles-bhuild#874 | the pioneer mechanizes the reminder first | |
| 6 | ehmpathy/rhachet-roles-bhrain#956 | each fulcrum says whether its call can be taken back | |

ehmpathy/rhachet-roles-bhuild#710 asks for a simplification review: 1 and 2 are its rubric.

## .done when

- a vision with no promise, or no "not ours" list, is refused by the stone's review
- a criteria page with one requirement that serves no words of the promise gets a blocker that quotes it
