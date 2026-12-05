# F15 — a play's sleeps order its starts; its time bounds sit far from the reads

## .the fork

r7 nitpick.4 calls the concurrency plays flaky: fixed sleeps between background starts, and wall-clock bounds.

- (a) replace each sleep with a poll on the prior run's scope
- (b) keep the sleeps: each only orders one start after another; the bounds are a wide margin

## .taken: (b)

- each sleep (1-3s) lets a background run reach its slot before the next run starts. a too-short sleep
  shows as a run on an unexpected slot, never a pass that should fail
- the bounds: a fourth run "at once" < 5s and < 10s, against reads of 0-1s on every run so far; two runs
  "neither waited" < 15s against 9s
- every concurrency play read green in each run of this round (queues ×5, strays ×2)

## .rework

clean: a poll on `/proc/<pid>/cgroup` per start.

## .confidence: 70%

a box under heavy load could stretch a start past a sleep; no such red has been seen.

## .where

`.play/permanent/prove.test-runs-keep-their-bound.play.sh`, `prove.testbound-queues-turn-no-test-red.play.sh`,
`prove.testbound-strays-free-their-slot.play.sh`

## .verdict

ruled: kept (director review, clean rework), seed S19; taste goes to the commander at the pr
