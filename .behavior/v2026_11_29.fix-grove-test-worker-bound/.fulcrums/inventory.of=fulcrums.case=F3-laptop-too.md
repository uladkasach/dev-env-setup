# F3 — the bound applies on a laptop too

- fork: apply on every grove (laptop included), or decline on `local@unix` where one human runs jest at a time
- taken: every grove — the wish says "on every grove this repo provisions", and `repo.overview` counts the laptop as a grove
- rework: clean — one decline line in the bundle's `_.sh`
- confidence: 70%. low because a laptop human loses workers (7 → 3 on 8 cores) for a box that rarely runs two suites at once
- where: open question q6; inventory entry 18
- verdict: flipped by the director — groves only. a laptop hosts no crews, and the human there keeps jest's default workers. the bundle declines on any box outside the `cloud` tier — a laptop is a `local` grove in this repo's terms, so the gate names the tier, not "grove" (seed S3)

## .against `rule.forbid.divergence-without-a-physical-reason` — raised by peer review i002

- the rule: a decline must name a PHYSICAL subject (a screen, a mic, a bus, a hand). "a laptop
  hosts no crews" is a fact about use, which the rule lists as a non-reason. the reviewer is right
  on the rule's letter: a laptop can carry the slice, the slots, and the preload
- why the decline stays this round: the director's verdict is the gate here; a flip to every box
  would put the bound on the human's own laptop with no verdict behind it
- the clean rework, either way the director rules:
  - (a) every box carries it, and a laptop's human opts out with `rhx testbound.del` — the opt-out
    is per seat and already converges to a stub (F11). one line leaves `_.sh`
  - (b) the decline stays as a director-approved divergence of `nurture` kind: an entry in
    `inventory.approved-divergences` beside the `5.23.tailscale` precedent, which records a chosen
    boundary rather than a physical one
- verdict: (b), by the director (seed S16). groves only, recorded as a director-approved nurture
  divergence in `inventory.approved-divergences` beside `5.23.tailscale`: a laptop seat is not the
  premises where crews share a box, and the human there keeps jest's default workers
