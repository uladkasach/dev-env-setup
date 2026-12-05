# i002 — the jest runs share one ram cap

## .statement

all bound jest runs on a grove, together, are reclaimed past 12G and killed past 16G.
the cap is one cap for every run at once; it never grows with the run count.

## .cases

| case | what is true |
|---|---|
| baseline | one run uses what it needs, under 12G |
| boundary | runs together past 12G: each is reclaimed, and slows |
| boundary | runs together past 16G: the kernel kills a process inside the cap, and that run's own line names the kill for ram |
| boundary | a third run shares a slot's cores: it shares the same cap too, so more runs leave less ram per run |
| boundary | the user manager does not answer: that one run is pinned and uncapped, and says so at its start |

## .why

the seats share the box's ram with every test run. past the cap, the seats page out
and lose their read bound — the measured failure the bound exists to stop.

## .governs

- a jest run
- the box's ram

## .relies on

- `a001-every-crew-on-a-grove-runs-as-one-uid` — a second uid carries its own cap, so
  the box-wide total doubles
