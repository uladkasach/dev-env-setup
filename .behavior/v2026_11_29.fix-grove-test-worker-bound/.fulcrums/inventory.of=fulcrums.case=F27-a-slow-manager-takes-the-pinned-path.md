# F27 — a slow manager takes the pinned path, never a stop

## .the fork

a manager that answers the first poll and then stalls past 5s on the scope call could:
- (a) stop the run with 💥, as a refusal does, so no run goes unbound
- (b) start the run pinned to a slot's cores, outside test.slice, as a mute manager does, and say why

## .taken

(b). a slow manager is the incident's own shape: a box under page-in pressure. to stop
the run there turns the box's load into a red test that reads as a jest fault. F12
already ruled that a mute manager starts the run pinned with memory uncapped; a slow
manager is a mute one that answered once. an explicit refusal, and an implicit slice
with no cap, still stop the run with 💥: those are faults a human must fix, not load.

the same rule covers each bounded call, through one tagged outcome (`ok | slow | failed`):
- a slow scope call, or a scope the pid never enters → the pinned path
- a slow read of the slice's cap → the run keeps its scope; the cap reads as unread
- a slow or failed `taskset` → the run keeps its scope, so the slice still caps it; its bind line reads ` (unpinned)`. the manager took the scope, so a pin that did not land is never a refusal
- a scope the manager took but never entered → the pinned path, on that scope's own cores, so a late move lands the run where it is pinned
- a failed read of the slice's cap → the same as a slow one: the cap reads as unread, never "no cap"

a degrade never lifts the worker count: jest's parallelism read is sized to a slot on
every path, whatever `taskset` did. the policy sits in one place, the main flow; each
leaf returns its kind as data.

## .rework

clean: the `kind` checks in the main flow, and `asCallOutcome`.

## .confidence

80%. it widens F12, which awaits the director's verdict; if F12 falls, this falls with it.

## .where

`testbound.preload.cjs` · `asCallOutcome`, `setRunPinnedOutsideSlice`; review i007 r011 blocker.1, i008 r011 blocker.1, i009 r011 blocker.1-3, i010 r011 blocker.3 and nitpick.1, i011 r011 blocker.1 (each slow branch pins to the slot it asked for)

## .verdict

best-guessed; rides F12
