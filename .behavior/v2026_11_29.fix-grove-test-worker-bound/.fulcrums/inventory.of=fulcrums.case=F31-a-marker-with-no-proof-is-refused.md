# F31 — a slot marker the run cannot prove is refused, not ridden

- fork: a process that carries `GROVE_TESTBOUND_SLOT` rides that slot on the marker alone (case 6
  as first written, and the spares play's first claim), or it rides only where it can prove the
  marker: it sits in test.slice, or its own pin is that slot's cores
- taken: proof. a marker outside test.slice and off every slot's cores is dropped, and the run
  takes a slot of its own as any fresh run would. a nested jest inside its parent's scope still
  rides at once, with no slot call and no wait
- why:
  - a stray (a process that left its slot, `[i001]`) carries the marker into every shell it
    starts. on the marker alone, each of those shells handed jest an unbound run: no scope, no
    pin, every core. a reviewer showed the shape
  - the marker is a claim; the scope or the pin is the fact. the invariant `[i001]` keeps a jest
    run off the seat cores, and only the fact can keep it
  - case 6's promise stands for every nested jest it describes: its child is in the parent's
    scope, on the parent's cores, so it rides and never waits
- what changed: the preload's marker check; the spares play's nested claim split in two (a pinned
  marker rides; the unproven fixture is refused); case 6's [t2] now names where the child sits
- rework: clean — the check is one function in the preload; the two claims merge back
- confidence: 80%. not higher because the change narrows a criterion the vision wrote, and the
  invariant that grounds it landed in the same change set; a reader other than its author has
  not ruled on it
- where: `src/grove.provision/1.system/1.6.procs/1.6.8.testbound/testbound.preload.cjs`,
  `.play/permanent/prove.testbound-spares-every-start.play.sh`, `[i001]`
- verdict: ruled: kept (director review, clean rework), seed S19; taste goes to the commander at the pr
