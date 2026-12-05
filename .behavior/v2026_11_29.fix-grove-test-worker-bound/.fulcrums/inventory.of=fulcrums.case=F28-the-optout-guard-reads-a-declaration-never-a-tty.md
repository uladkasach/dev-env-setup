# F28 — the opt-out guard reads a declaration, never a tty

- fork: keep F18's two arms (a tty, or `__I_AM_HUMAN=true`), or drop the tty arm so only the
  declaration counts
- taken: drop the tty arm. `testbound_is_human` reads `__I_AM_HUMAN=true` alone
- why:
  - a duct is a tmux pane, so a crew's shell on a grove has a tty. the tty arm passed every crew
    there, which is the unasked apply F18 says the guard exists to stop
  - `rhx` hands a skill a piped stdin, so a human at a real keyboard read as no tty under `rhx`.
    the tty arm let in the crew and kept out the human: the inverse of its purpose
  - `rule.forbid.tty-as-a-proxy-for-a-human` names this exact shape as a blocker
  - F18's ground stands: the guard stops an unasked apply, never a deliberate lie; the declaration
    is the same seam the repo's meters read
- what changed: `testbound.operations.sh` (`testbound_is_human`), `testbound.del.sh` (header,
  refusal, plan hint), the `[a001]` fix-text in `provision.verify.sh`, and the skills play's
  transcript ("no human declared" in place of "no tty")
- rework: clean — restore the `[[ -t 0 ]]` arm in one function; the transcript resnaps
- confidence: 85%. not higher because F18's verdict named both arms, so this narrows a ruled call;
  the change follows a booted rule rather than taste
- where: `.agent/repo=.this/role=any/skills/testbound.operations.sh`, `testbound.del.sh`
- verdict: ruled: kept (director review, clean rework), seed S19; refines F18; taste goes to the commander at the pr
