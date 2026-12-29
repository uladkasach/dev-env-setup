# draft dispatch: the shepherd's home, as the sponsor named it

status: a draft, for review. not sent. it goes last, once the five new ones have their numbers.

title: `shepherd: a route converges by itself — on the smallest design that keeps its promise, with no work lost on the way`

---

## .the behavior you own

> **a wish goes in. the route drives itself to a pull that is ready to merge: the smallest design that keeps the promise, each review concern settled on proof, each piece of work it put off sent to its owner, and each call it was unsure of in plain sight.**

the sponsor approves where they approve today, and nowhere new.

## .today

| the route | so |
|---|---|
| grows at each stage. a reviewer's "what if" becomes a requirement, then a part, then tests | the next round finds the corners of that part. one design took 11 rounds, and never had one with no blocker |
| concedes each concern, since to agree is the easy answer | one route conceded about 270, disputed none, and took 21 rounds |
| puts work off with a word | it is lost, unless the sponsor asks |
| parks what it is unsure of in a file nobody opens | the sponsor approves it unseen, and finds it later by hand |

## .once it ships

one route, start to end:

1. **the vision** says in one sentence what it promises, and lists what is not its job. after that, only the sponsor may widen it
2. **the design** removes, reuses, or constrains before it adds a part
3. **a review concern** is conceded or disputed. the driver answers three questions for its choice, and the command refuses the answer until it has. a repair that adds a part comes last here too
4. **what is not done here** gets a file in the route, on the spot: ours for later, or another repo's to fix
5. **the reviewer** checks that each answer is true, and asks for what can be removed. so the next round is smaller than the last
6. **at the shipgate** each of those files that is decided is sent to its owner, or dropped with a reason. each unsure dispute is named in the pull description, and what hangs on it is not sent. until both are so, the pull is not ready
7. **at the pull** the sponsor rules on each unsure dispute, and on each call that cannot be taken back once released, where they review the change already. upheld → its task is sent. overturned → the driver repairs it in the same pull
8. **at the close** the lessons go out by the same road, so the rule that misled this route is fixed for the next

## .the releases that complete it

each is a part. none is the behavior by itself.

| # | release | steps | waits on |
|---|---|---|---|
| 1 | ehmpathy/rhachet-roles-bhuild#875 · the behaver collapses the ask | 1 | |
| 2 | ehmpathy/rhachet-roles-ehmpathy#1935 · the architect collapses the design | 2 | |
| 3 | ehmpathy/rhachet-roles-bhrain#957 · the driver proves each answer, and files what it puts off | 3, 4, 5 | |
| 4 | ehmpathy/rhachet-roles-bhuild#876 · the shipgate refuses what is unsent, or not in plain sight | 6, 7, 8 | 3, and pull ehmpathy/rhachet-roles-bhuild#601 |
| 5 | ehmpathy/rhachet-roles-bhuild#874 · the pioneer learns to build gates like these: the reminder first | the next gate | |
| 6 | ehmpathy/rhachet-roles-bhrain#956 · each fulcrum says whether its call can be taken back once released | 3, 7 | |

1, 2, 3, 5, and 6 go side by side; 3 and 6 change the same driver briefs, so one lands first and the other follows it. then 4. then the behavior is proven whole.

## .what you oversee

- **the whole over the parts.** six green pulls are not the behavior. a part that ships and does not fit the story above is sent back
- **the joints.** what 3 writes, 4 reads: the files, their names, and the 90% that parts sure from unsure. no single repo sees both sides
- **one question, not two.** 3 asks of a dispute "is it reckless: if you are wrong, can the harm be undone?". 6 asks of a fulcrum "can the call be taken back?". a dispute is a fulcrum, so the two must agree, and the driver must not answer it twice
- **no added human, and no added weight.** a pull that brings a new halt to the drive, or a second place to write the same answer, breaks the promise
- **the old asks it settles.** ehmpathy/rhachet-roles-bhrain#744 and ehmpathy/rhachet-roles-bhrain#746 close with it. ehmpathy/rhachet-roles-bhrain#953 and ehmpathy/rhachet-roles-bhrain#954 are read again, with what the proof below shows

## .done when

a real route, on the released roles, is driven from wish to a pull that is ready to merge, and:

1. it converged in fewer rounds than the two above, with no human called in to settle a concern
2. its design at the end is no larger than the one its first review saw, or each added part says why
3. each piece of work it put off is a task at its owner, and none was sent on a dispute that was then overturned
4. the sponsor read the pull description, and found no surprise in the change
5. no call that cannot be taken back was released unruled

then the stand-ins are removed: the mods in `uladkasach/dev-env-setup` (on its branch `beav/feat-grove-reorg`, until that merges), under `.agent/repo=.mods/`, where each of these rules is written and in use today.
