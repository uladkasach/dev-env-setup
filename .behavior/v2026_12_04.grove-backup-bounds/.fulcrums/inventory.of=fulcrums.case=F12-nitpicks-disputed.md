# F12 — a set of nitpicks left as they are, each with its reason

## .the fork

the peer lanes raised nitpicks that ask for a new name, a new exit code, a marker, or a tty gate
for a rare path. two readings:

- **a** — leave each as is where the reviewer's own rule test answers no and the cost lands on a
  rare fault; the reason sits in the lane's `.taken`
- **b** — build each, one more name or branch per nitpick

## .taken: a

- r2 n1 `get` exits 0 on a failed status: the help says so on purpose; a read verb that exits
  non-zero would break the statusline that calls it
- r3 n1–n3: one-use parses with a comment at the site; no second site to share with
- r4 n1: the glyph picker is one line in three standalone skills that share no library; a shared
  source would couple them for one line
- r6 n2: the mktemp message names its own cause; the heal is the same on the next pass
- r7 n1: a failed stash drop names its fix and keeps the entry; a re-apply fails loud
- r9 n1: the aliases notice must reach agents through a pipe; a tty gate would hide it

round i003:

- r1 n1 (the raw `grove-backup --adopt` path): the agent sits outside camper's PATH, and the adopt
  act is infra's to run on the box; an `rhx` wrapper would be a third surface for one act that a
  replacement grove meets once. the howto names the path where a reader meets it
- r3 n1–n4: each names a pipeline read once, at its single site, in a leaf skill; a named
  transformer per site is a sweep across the suite, and it is a stone of its own
- r4 n1 and r6 n2 (the two nested functions of `restore_chain`): they share the caller's
  locals on purpose; the function is not recursive, and a lift needs six explicit arguments for
  two one-line functions
- r6 n1 (gzip stderr in the disk-fit read): a torn object fails the later unpack, named there;
  the fit read only sizes, and a short size errs toward a fit the unpack then refuses
- r9 n1 (the sync guard branches unsnapped): the wrapper dispatches to the alias, and the alias's
  own guards are snapped by the forest-drift play; a case for the wrapper alone is a play of its
  own

## .rework: clean

each is a name, a branch, or a gate that a later pass can add with no ripple.

## .confidence: 75%

why short of 93: a reviewer may re-raise any of them with a harm named.

## .where

- the lane `.taken` files of round i001 under `.reviews/peer/`

## .verdict

open; the wisher rules.
