---
from: enroll-blueprint-arch-defects/i011/blocker.1
repo: ehmpathy/rhachet
task: null
---
# the keyrack daemon runs from the packages of whichever crew started it

- where: `startKeyrackDaemon.ts:119-125` loads the daemon from the caller's `node_modules`, and works in the caller's dir. `getOneGrantRenewal.ts:21` loads the renewal code only once a key first comes due
- the harm: one daemon serves the whole seat. delete that one tree, or its `node_modules`, and each key that renews is lost to every crew on the grove, hours later, with naught to tie the two. a plain `git tree del` does it today, with no freeze at all
- why it is not done here: the daemon is rhachet's. this family keeps that one crew at warm, and prints how to start the daemon from elsewhere
- the shape of the repair: run the daemon from a copy of its own, in a dir of its own, as `git.pull.watch.daemon` does. then no crew is special, and this family's refusal can go
