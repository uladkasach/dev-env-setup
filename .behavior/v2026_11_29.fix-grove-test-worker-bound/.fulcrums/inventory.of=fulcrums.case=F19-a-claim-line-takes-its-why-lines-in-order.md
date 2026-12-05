# F19 — a play's claim line takes its claim, then its why lines, in order

- fork: convert `claim_fail` to named args (`what=` and repeated `why=`), or keep it as a
  line printer whose first arg is the claim and whose rest are the lines beneath it
- taken: keep it
- why:
  - its args are not distinct parameters a caller could reorder: they are lines of output, and
    their order IS their sense — the claim prints first, each why line beneath it, in the order
    given. `echo` and `printf` take their words the same way, and no rule asks them for names
  - a named form adds a `why=` before every line and buys no safety: a misordered call prints a
    misordered tree either way, and the reader sees it in the output at once
  - the rule's own hazard — a call that breaks when a parameter is added — cannot happen here:
    the printer takes any count of lines
- what changed: every procedure with distinct parameters now takes them by name —
  `grove_provision_1_6_8_testbound_blocks n=`, `cpu_quota n=`, and the play runners
- rework: clean — one function per play and a mechanical edit of each call
- confidence: 70%. low because the reviewer reads the rule with no exception for a variadic
  line printer
- where: `claim_fail` / `claim_pass` in each `prove.test*bound*` play
- verdict: ruled: kept (director review, clean rework), seed S19; taste goes to the commander at the pr
