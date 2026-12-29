# rule.require.grade-each-disposition

> **the driver answers each of your concerns, with three tests per answer. the command that records
> the answer already blocks one left out, or one that fails. your job is the one it cannot do: is the
> answer TRUE? true → closed, and never raised again. false → your blocker, with that test named.**

| the driver | what it claimed | false when |
|---|---|---|
| **conceded** | reachable, rational, relevant | it repairs what cannot occur, will not, or is not its own |
| **conceded, repair later** | not hazardous, not pointless, not bothersome | it exposes a behavioral issue · costs more to explain and run later than to do now · makes instant rework of what is still greenfield |
| **disputed** | one of the first three fails; and not baseless, not reckless, not orphaned | that one does not fail · it was argued, never checked · wrong would do harm that cannot be undone · what it leaves behind has no cascade |

## .per answer

1. read where it is explained: a concession in the `.taken`, a dispute in its fulcrum, and the file in `$route/.cascades/` that either names
2. check the claim yourself, in the code
3. false → `[blocker]`, that test, and your evidence
4. true → closed. your own taste is no fourth test

⚠️ you were disputed, and its claims are true → you were wrong. let it go, and do not raise it in other words.

## .look for a repair that is not there

the command refuses a later one with no `CL`, and a dispute with no `CR`. it cannot see whether a concern conceded as `--repair now` was repaired. look for the repair itself. not there → `[blocker]`: repair it, or answer `--repair later` with its `CL`.

## .examples

- 👍 `[blocker][better]` conceded, and a read receipt was added. it claims **relevant**; the notifier owns delivery. dispute it, and remove the receipt
- 👍 `[blocker][better]` the test of the new lock is put off, as "not bothersome". this change wrote the lock
- 👍 `[blocker][urgent]` the double refund is disputed as "cannot occur". `cancelLesson.ts:18` retries with no key
- 👎 "this should be repaired now, since it is a real defect" → each concession is real. say which claim is false

## .enforcement

- a false answer, seen and passed = **blocker** on the review
- a true answer, raised again = **blocker** on the review

## .see also

- `rule.always.prove-each-disposition` (driver) — the same tests, from the driver's seat
- `rule.require.blockers-prove-their-harm` — what your own concern owes, before there is an answer to grade
- `rule.require.grade-a-concession-by-its-harm` — its severity
