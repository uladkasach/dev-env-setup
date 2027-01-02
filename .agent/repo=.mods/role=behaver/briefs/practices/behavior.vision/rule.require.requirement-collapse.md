# rule.require.requirement-collapse

## .what

before a behavior is designed, collapse what it must do: **one promise, and the fewest requirements that keep it.**

climb in this order per requirement, and stop at the first rung that settles it:

1. **disown** — does the promise break without it? no → put it in "not ours", with its owner
2. **eliminate** — can the promise be said so that this case never arises? then drop the case
3. **merge** — do two requirements ask for one outcome? then say it once
4. **refuse** — may the behavior decline this case, with a clear word on what to do? then require the refusal, not the support
5. **require** — only here. name the words of the promise it serves

the vision carries the result:

```md
## promise
`cancelLesson` takes a lesson off the schedule and frees its board.

## not ours
| what | whose |
|---|---|
| whether the surfer reads the notice | the notifier |
| a refund | payments |
| whether to rebook | the surfer |
```

each later stage is bound by that sentence. only the sponsor widens it.

## .why

- the cheapest requirement is the one dropped before a design exists for it. each one kept costs criteria, parts, tests, and docs, for good
- without a declared edge, every concern looks in scope, and no one has ground to say "not here"
- requirements multiply: each one must also work beside each other one
- no design can collapse below what is asked of it. this comes first; the architect's `complexity-collapse` takes what is left

## .the test

> per requirement: which words of the promise does it serve?

none → rung 1.

> per case: who meets it, how often, and what do they lose if we refuse it?

no one, or little → rung 4 at most.

## .examples

`cancelLesson`, as above:

| the ask | 👎 required | 👍 collapsed |
|---|---|---|
| the surfer may want another slot | offer three open slots after a cancel | **disown**: the surfer decides, by `bookLesson` |
| a cancel by phone, by app, by desk | three flows with three sets of criteria | **eliminate**: the promise names no channel |
| "free the board" and "return the board to stock" | two criteria | **merge**: a free board is in stock |
| a cancel after the lesson began | partial credit, partial release | **refuse**: "it has begun; ask the desk" |

## .the bound

a collapse never drops what the sponsor asked for. to cut a word of the wish, ask them. all else is yours to cut.

## .enforcement

- a vision with no one-sentence promise = **blocker**
- a vision with no "not ours" list, each with its owner = **blocker**
- a requirement that names no words of the promise = **blocker**
- support required where a refusal keeps the promise, with no word on why = **nitpick**

## .see also

- `rule.forbid.requirement-expansion` — the forbid peer: what a later stage may not add
- `rule.require.experience-catalog-evolution` — how the catalog grows, inside the promise
- `rule.require.complexity-collapse` (architect) — the same climb, over the parts of the design
