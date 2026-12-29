# rule.forbid.requirement-expansion

## .what

never widen what a behavior must do after its vision is approved, unless the sponsor says so.

the forbid peer of `rule.require.requirement-collapse`: that one shrinks the ask before design; this one stops it from growth after.

## .why

expansion never arrives as one big ask. it arrives as a sane little one, at each stage, from someone careful: a reviewer's "what if", a criterion for a case nobody meets, a nicety beside the real work. each passes on its own. no one is asked to justify the sum.

## .the smells

- a concern is real, so it is taken as ours. **real is not the same as ours**
- a criterion, a message, or a field that serves a reader the promise never named
- "while we are here" · "it would also help to" · "the director may want to know"
- the behavior starts to watch, track, remind, or decide for someone else
- the same theme gains a new case in two rounds back to back

## .the test

> did the promise change, or only our list?

only the list → the new item serves words already in the promise, or it goes.

## .the cure

| the new ask | then |
|---|---|
| breaks the promise if left out | it was always ours: cover it |
| real, yet the promise stands | one line in "not ours", with its owner. build no part of it |
| the promise itself seems too small | ask the sponsor. never widen it on your own |

## .examples

`cancelLesson` promises: the lesson is off, and its board is free. a reviewer asks: what if the surfer had asked for a wetsuit repair the same day?

- 👎 read the open repairs, name them in the cancel notice, and add four criteria
- 👍 "not ours: open repairs, the shop's". the cancel is as small as before

## .enforcement

- a requirement added after the vision that serves no words of the promise = **blocker**
- a promise widened with no word from the sponsor = **blocker**
- a review concern outside the promise answered with a requirement rather than an owner = **blocker**

## .see also

- `rule.require.requirement-collapse` — the require peer
- `rule.forbid.complexity-expansion` (architect) — the same, over the parts of the design
- `rule.always.prove-each-disposition` (driver) — where a review concern is proven ours or not
