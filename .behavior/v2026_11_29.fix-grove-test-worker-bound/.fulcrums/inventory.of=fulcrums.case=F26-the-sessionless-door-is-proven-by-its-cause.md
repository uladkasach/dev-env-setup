# F26 — the sessionless door is proven by its cause, not by its transport

## .the fork

a jest run over a sessionless ssh command carries no `XDG_RUNTIME_DIR`. its proof could:
- (a) clamp the cause: a play that runs jest with no `XDG_RUNTIME_DIR` and no bus address, as the queues play's claim 5 does
- (b) clamp the transport: a play that ssh's into the box and runs jest there

## .taken

(a), plus a skill a human runs for (b): `rhx testbound.sessionless.probe`. a play over ssh needs a key to the box, and a crew seat has none. the live runs 6 and 7 stand, as ruled in S17.

## .rework

clean: one more play, once a crew seat may keep a key to its own box.

## .confidence

80%. it assumes the ssh door differs from the claim-5 env only in `XDG_RUNTIME_DIR` and the bus address.

## .where

`prove.testbound-queues-turn-no-test-red` claim 5; review i006 r010 nitpick.9

## .verdict

ruled: kept (director review, clean rework), seed S19; taste goes to the commander at the pr
