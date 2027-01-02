# a002 — tmux gives each pane a scope

## .claim

each tmux pane runs in a systemd scope of its own, and what the pane starts begins in that scope.

## .about

tmux, built with systemd support — a third party.

## .why not converted

a process can be asked for its scope, but not made to have started in one.

## .evidence

| evidence | strength | source |
|---|---|---|
| on one grove, 534 of the 635 browser processes that worked in a tree sat in the scope of a pane of that same tree, and none in the scope of another tree's | a real-world check | read 2026-12-27 |
| the other 101 had left for a scope of their own, or their pane was gone | a real-world check | the same read |
| 🛑 not at once: of 60 windows, 25 were still in the scope of the tmux server right as they were up, and none 2 s later (tmux 3.4) | a real-world check | measured 2026-12-31 |

## .blast radius

a process that left its pane's scope, or whose pane is gone, reads as no one's by its scope alone.

## .on break

| break | required response |
|---|---|
| a pane that has just opened is in the scope of the tmux server | absorbed: a scope the server itself is in is taken for no pane's |
| a pane has no scope, or a process left it | absorbed for most: the pane's name in the environment, and the line of parents, still tie a process to its crew |
| a process of the crew is tied by none of the three | its parent gone, and no one else has it: a leftover of the crew, and it is ended. any other: surfaced as a stray, and the crew is refused with its number and command |

## .feeds

- `[freeze.i007]`

## .review by

2027-06-30
