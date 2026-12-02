# F6 — the wait is bounded at 5m, then refuses

- fork: wait forever for a slot, or refuse after a bound that names the holders
- taken: 5m, then exit 2 with the stop command. an unbounded wait behind a hung run reads as a hang with no cause
- why 5m: `git.repo.test` sets no timeout of its own (`git.repo.test.sh:550`), but a crew calls it through the claude Bash tool, which caps one call at 600s for wait plus run. a bound past that would never fire — the tool would kill the call first, with the bind's lines buffered in a log the crew never reads. 5m leaves the run half the cap
- rework: clean — one constant
- confidence: 70%. low because a crew that backgrounds its test call has no 600s cap, and could afford a longer wait
- where: case 3, case 7; `1.vision.yield.md` `.the wait has a bound`, q4
- verdict: superseded by F10 — there is no wait; a run past every slot starts at once on shared cores (seed S10)
