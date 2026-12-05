# i003 — each run takes a slot, and no run waits

## .statement

a jest run starts at once. it takes a free slot; with none free, it shares the cores
of the slot with the fewest runs. two runs at once never share a core.

## .cases

| case | what is true |
|---|---|
| baseline | one run: one slot, 3 workers on its 4 cores |
| boundary | two runs: disjoint core blocks; 6 workers and 2 coordinators on 8 cores |
| boundary | a third run: it starts at once on the least-run slot's cores, beside that slot's run, and says so; each run on that slot is slower than alone |
| boundary | past two runs: the worker count grows by 3 per run, and the cpu stays within the 8 slot cores. "at most 8 workers" is true only at two runs or fewer |
| boundary | a hung run: it keeps its slot; the next run's line names it, with its age and repo |
| boundary | two runs that start in the same moment: each may pick the same free slot; the cost is an uneven share, never a wait |

## .why

a queue turns a waited-out run red with a timeout no code caused. a shared slot
trades that for a slower run, which a crew reads as slow, not as broken.

## .governs

- a jest run
- a slot

## .relies on

- `a001-every-crew-on-a-grove-runs-as-one-uid` — a second uid keeps its own slots, so
  its runs share a core block with this uid's runs
