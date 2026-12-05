# F20 — a play's claim keeps its regex beside the assertion that reads it

- fork: lift each compound regex in a play's claim into a named predicate, or keep it inline at
  the one `if` that asserts it
- taken: keep it inline
- why:
  - the regex IS the claim's shape: a reader of the `claim_pass` line must see what was matched
    to know what passed. a named predicate moves that shape away from the line that reports it
  - each regex is read at exactly one site; a name earns its place by reuse or when it covers a
    mechanism, and here it would cover the claim itself
  - the decode-friction rule targets orchestrators of prod code; a play's claim block is an
    assertion, and an assertion says its expectation in place, as `expect(x).toMatch(/…/)` does
- rework: clean — one function per regex and a call at its one site
- confidence: 70%. low because the reviewer reads the rule with no exception for a test claim
- where: the compound `[[ … =~ … ]]` claims in `prove.testbound-spares-every-start` and
  `prove.test-runs-keep-their-bound`
- verdict: ruled: kept (director review, clean rework), seed S19; taste goes to the commander at the pr
