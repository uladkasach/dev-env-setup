# draft dispatch: ehmpathy/rhachet-roles-ehmpathy

status: a draft, for review. not sent.

title: `feat(architect): complexity-collapse and its forbid peer: disown, eliminate, reuse, constrain, and only then add`

---

## .what

two rules for the architect:

| rule | it says |
|---|---|
| `rule.require.complexity-collapse` | solve in this order, and stop at the first that works: disown → eliminate → reuse → constrain → add. an `add` says why the earlier four could not work |
| `rule.forbid.complexity-expansion` | never answer a problem with a new part, option, or case while a smaller answer is untried. it lists the smells |

it is the concept ehmpathy/rhachet-roles-ehmpathy#747 and ehmpathy/rhachet-roles-ehmpathy#1460 (lesson 5) ask for. it takes the place of `rule.require.find-what-you-can-delete`, which ehmpathy/rhachet-roles-ehmpathy#1574 lifts: that one is the `eliminate` rung alone.

## .why

the role has the parts already: constraints shrink the space, idempotency removes branches, identities are never doubled. no rule says in which **order** to reach for them, or that an added part is the last resort. so a design under review grows. each added part brings edge cases of its own, and those ask for more parts.

one route measured it: 11 review rounds, a blueprint of 1231 lines, and never a round with no blocker. a cut by this order then took out seven mechanisms and broke no promise.

## .where

`src/domain.roles/architect/briefs/practices/`. both are written, each with its `.md.min`, and live as mods in `uladkasach/dev-env-setup` (on its branch `beav/feat-grove-reorg`, until that merges), under `.agent/repo=.mods/role=architect/`. both are `say`: they fire before a part is added.

## .the set

six tasks, one proposal. each names the others:

| # | task | what it does | waits on |
|---|---|---|---|
| 1 | ehmpathy/rhachet-roles-bhuild#875 | the behaver collapses the ask: *what* do we promise. this one: *how* do we keep it | |
| **2** | ehmpathy/rhachet-roles-ehmpathy#1935 | **this one** | |
| 3 | ehmpathy/rhachet-roles-bhrain#957 | the driver proves each answer, and leaves a cascade. its brief has each repair climb this order | |
| 4 | ehmpathy/rhachet-roles-bhuild#876 | `6.preship` refuses an unsent cascade, or an unsure dispute that is not flagged | 3, and pull ehmpathy/rhachet-roles-bhuild#601 |
| 5 | ehmpathy/rhachet-roles-bhuild#874 | the pioneer mechanizes the reminder first | |
| 6 | ehmpathy/rhachet-roles-bhrain#956 | each fulcrum says whether its call can be taken back | |

## .done when

- an architect's review of a design with a part that serves no promise says "remove it", never "repair it"
- a design that adds a part with no word on the four earlier rungs gets a blocker
