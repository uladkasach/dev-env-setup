# i001 — a jest run keeps off the seat cores

## .statement

on a grove, every process of a bound jest run — its coordinator and each worker — runs
only on the slot cores: the top 8 of the box. the seats keep every core below them.

## .cases

| case | what is true |
|---|---|
| baseline | a 36-cpu grove: a run's processes run on cores 28-35; the seats keep 0-27 |
| boundary | a box with fewer than 8 cpus: the slots split what there is; no core is kept for the seats |
| boundary | the user manager does not answer: the run still starts on the slot cores, outside any cap (see `i002`) |
| boundary | a run started before the bound landed: unbound until it ends, and the apply names it |
| boundary | a seat that opted out: its runs carry no bound, by its own election |
| boundary | a laptop: no bound; its human keeps jest's own workers |
| boundary | a jest inside a bound run: it rides its parent's slot, on the same cores |
| boundary | a jest started from a stray a run left behind, which still carries the run's mark: it runs on the slot cores all the same, in a slot of its own |

## .why

jest sizes its pool from the cores it may run on. unbound on a 36-cpu grove, two runs
put 70 workers beside the seats; the seats paged out and lost their read bound.

## .governs

- a jest run
- a seat

## .relies on

none: a second uid's runs are pinned to the same slot cores, so the seats keep their
cores even when `a001` breaks
