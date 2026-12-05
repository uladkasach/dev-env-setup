# F32 — the live play skips its spread claims under crew load; private slots ask them

- fork: the live play (`prove.test-runs-keep-their-bound`) runs on the box's own slots, where
  crews start runs at any second. (a) move it onto private slots, as the queues play does, so
  every claim is unconditional; or (b) keep it on the live slots, and where a crew run took a slot
  in the window, skip the two claims a crew run decides (the overflow spread, disjoint blocks),
  each skip said with its cause and the play that asks it
- taken: (b)
- why:
  - the live play exists to prove the bound a crew meets: the box's own slot table, the box's own
    manager, the doors a crew types. on private slots it would prove the queues play over again
  - which slot a run takes beside a crew run is the least-run choice, and the crew's run tilts
    it. a claim on it there is right or wrong by luck; a red there is noise, not a defect
  - the queues play asks both on private slots on every run, unconditional:
    `two runs took both slots`, `each ran in an overflow scope inside test.slice`,
    `each was pinned to a slot's cores, and they spread`
  - the skip is said (`⏭️ skipped, not proven`, its cause, the play that asks it) and counted on
    the last line; on a quiet box the live play asks both claims outright
- rework: clean — the live play could take a private slot table for its spread section alone
- confidence: 75%. a skip that exits 0 can read as a pass to a reader who skims the last line
- where: `.play/permanent/prove.test-runs-keep-their-bound.play.sh`
- verdict: ruled: kept (director review, clean rework), seed S19; taste goes to the commander at the pr
