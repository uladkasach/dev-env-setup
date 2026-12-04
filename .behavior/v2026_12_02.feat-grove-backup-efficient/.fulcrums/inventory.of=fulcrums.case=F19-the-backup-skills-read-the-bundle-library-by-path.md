# F19 — the backup skills read the bundle's library by path

## .the fork

`grove.backup.get`, `grove.backup.restore` and `grove.backup.cost.get` source `grove.backup.operations.sh` from the backup bundle by a path derived from their own location. r5 b1 calls it a reach into another context's internals; the cure it names is to move the shared logic beside the skills, or to expose a stable entrypoint.

## .taken, why

keep the path. the library is the one home of the backup's rules, and two readers must run the same bytes: the agent a timer starts on a camp grove, and the skills a human runs. a move beside the skills splits the bundle from its own library, so the bundle's provision and verify would reach out to the skills in turn: the same dependency, reversed. the library header names the skills as its readers, and a moved or absent file fails loud (`could not load grove.backup.operations.sh under <root>`), never silent.

## .rework

dirty. a move touches every reader, every clamp that names the path, and the grove's installed copy; it repacks every unit once (library text feeds the rules digest).

## .confidence, why not higher

70%. the `git.grove` family keeps its operations beside its skills; a council may prefer that shape for the backup too.

## .where

`grove.backup.get.sh` · `grove.backup.restore.sh` · `grove.backup.cost.get.sh` (the `source` line of each) · `grove.backup.operations.sh` (its header)
