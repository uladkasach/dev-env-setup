# S18 — `git.tree.freeze.get`; the key tree at the top; promoted into the bhuild supervisor

## .said

should this be freeze tiers? rhx git.tree.tiers.get

also, put the treestruct we propose to keep the backups in at the top and how this changes it (if it changes it) and what the tag system does ; how it impacts it

and yeah, freeze get

and make it clear that after we pave this all, we expect it to be promoted into the superviser role in rhachet-roles-bhuild

## .settled

- the read verb is `git.tree.freeze.get`: a bare `tiers` collides with the s3 storage classes and the archive restore's retrieval tiers
- the vision opens with the bucket's key tree, what retention and the freeze change in it, and what each tag means and does
- once paved here, the `git.tree.*` family is promoted into the supervisor role of `rhachet-roles-bhuild`

## .landed

| artifact | where |
|---|---|
| 1.vision.yield.md | `.the key tree`; `.the freeze operations` |
| 1.vision.experience.case=7 | the narrative |
| handoff.to=freeze-plan-author.md | the verbs; the promotion |
