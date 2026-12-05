# F17 — the post-apply play takes the live slots for ~20s

## .the fork

r1 blocker.8: `prove.test-runs-keep-their-bound` starts fixture jest runs through the box's own doors, so they
take the real `test-slot0` / `test-slot1` for ~20s; it cited `rule.forbid.repair-plays` exception 2, which
does not cover it.

- (a) move the live run behind a bundle flag
- (b) keep the play: it asks what the bound does to a run a crew starts, which only a run through the real
  doors and the real slots can answer; cite the true warrant

## .taken: (b)

- the director's go on each live apply named this play as the post-apply proof (seeds S7, S11, S12)
- it writes no box config, stops no crew process, and changes no unit: its scopes free when its runs exit,
  and a trap kills every run it started. a crew run that starts in that window is not refused: it shares a
  slot's cores at once (F10)
- the header now names that warrant, not exception 2
- the two box-free plays (`queues`, `strays`) take only `test-proof-*` names, never a crew's slot

## .rework

clean: a flag on the play, or a fixture slot table for every door.

## .confidence: 75%

## .where

`.play/permanent/prove.test-runs-keep-their-bound.play.sh` header `.the write`

## .verdict

ruled: kept (director review, clean rework), seed S19; taste goes to the commander at the pr
