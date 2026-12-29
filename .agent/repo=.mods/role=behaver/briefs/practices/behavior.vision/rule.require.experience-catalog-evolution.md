# rule.require.experience-catalog-evolution

> **the experience artifacts are a durable coverage contract, not a one-time vision-stage
> deliverable. when a later stage finds a new experience, first ask whether it is inside the
> promise. inside → evolve the contract before that stage passes. outside → name its owner, and
> build no part of it.**

the contract = `1.vision.experience.dimensions.md` (axes) · `1.vision.experience.case=_.md`
(inventory) · `1.vision.experience.case=N.$slug.md` (demos). later stages = criteria, blueprint,
execution, verification, playtest.

## .on discovery

**0. is it ours?** does the vision's one-sentence promise break without it
(`rule.require.requirement-collapse`)?

- no → one line in the vision's "not ours" list, with the owner. stop here
- yes → can the experience be made unreachable? prefer that over a new cell. else go on:

1. **add the axis or cell** to `dimensions` — name the dimension it varies on, or the absent value
2. **itemize it** in `case=_` — verdict (demoed / itemized / forbidden / impossible), and feel × care if real
3. **demo it** in a `case=N` (narrative + bdd `[tn]`) **only if critipath** — an alterpath may stay itemized; its absent demo is a nitpick

never bolt an experience on outside the contract, and never grow the contract past the promise.

| discovered at | first ask | then, if ours |
|---|---|---|
| criteria — a bdd case implies an unnamed experience | is it ours? | add cell, itemize, demo if critipath |
| review — a concern describes a case the catalog lacks | is it ours? | same |
| execution — a code path reveals an unlisted boundary | can the path go? | add dimension/value, itemize, demo if critipath |
| verification — a test exercises an uncataloged experience | does the test belong? | itemize; demo if critipath |
| playtest — a byhand walk hits a surprise | is it ours? | evolve all three |

⚠️ **a catalog that grows at every stage is a cue, not a virtue.** the same theme added twice → stop,
and ask whether the theme belongs at all.

## .the verification terminus

vision owes a critipath a **sketch** (narrative + `[tn]`); verification owes it **proof**. by the
time verification passes, every catalog critipath owes a real test that exercises it. grade both
directions:

- **forward** — every critipath in `case=_` has a real test
- **backward** — every experience a test reveals has an inventory entry, or is cut as not ours

## .enforcement

- a new critipath **inside the promise**, found downstream, absent from the inventory or undemoed, while the stage passes = **blocker**
- an experience **outside the promise** added to the catalog, the criteria, or the design = **blocker**
- an experience demoed or tested outside the catalog = **blocker**
- a catalog critipath with no real test once verification passes = **blocker**
- a discovered alterpath inside the promise left un-itemized = **nitpick**

## .see also

- `rule.require.requirement-collapse` — the edge this contract grows inside
- `rule.require.experience-catalog-evolution.reason.md` — why the contract must stay current
- `rule.require.experience-coverage` — the vision-stage rule this keeps alive downstream
- `rule.require.dimensional-decomposition` — the walked space this keeps current
- `howto.experience.decompose` (find it) · `howto.experience.demonstrate` (demo it) · `define.experience` (feel × care)
