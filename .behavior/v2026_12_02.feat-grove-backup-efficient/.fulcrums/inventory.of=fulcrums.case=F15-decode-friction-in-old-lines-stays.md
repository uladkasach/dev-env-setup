# F15 — decode-friction in lines this route did not write stays

## .the fork

the decode-friction reviewer (r3) names 17 blockers over `grove.backup.operations.sh`, `grove.backup.get.sh` and `grove.backup.restore.sh`. the lines it quotes (awk pipelines, jq filters, compound tests) pre-date this route's diff; the route touched a few lines near them. fix each now, or fix only the ones the route wrote.

## .taken, why

fix the ones this route wrote (r3 b3, b10, b12, b13, b14: conceded, repaired). leave the rest. each is a clean extract into a named operation, but a sweep of the old library inside an efficiency route widens its diff, repacks every unit once more (library text feeds the rules digest), and moves the baseline the before and after measure reads from.

## .rework

clean. each is an extract into a named transformer with the same output; the round trip clamps the output.

## .confidence, why not higher

70%. the reviewer grades the whole file, so a stricter reader owns the old lines as this route's too.

## .where

`grove.backup.operations.sh` · `grove.backup.get.sh` · `grove.backup.restore.sh` · r3 b1, b2, b4–b9, b11, b15–b17 and its nitpicks
