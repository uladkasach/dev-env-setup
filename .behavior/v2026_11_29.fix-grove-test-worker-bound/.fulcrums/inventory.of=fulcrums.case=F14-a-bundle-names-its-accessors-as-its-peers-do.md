# F14 — a bundle's `_.sh` keeps its shared operations, named as its peer bundles name theirs

## .the fork

r5 nitpick.1 asks each procedure into its own file; r5 nitpick.2 asks a `get`/`as` prefix on accessors
like `grove_provision_1_6_8_testbound_unit_dir` and `_slice_text`.

- (a) one file per procedure, verb-first names
- (b) the bundle shape every peer uses: `_.sh` keeps the operations its phases share; accessors are
  `<bundle>_<noun>`

## .taken: (b)

`repo.overview` declares `_.sh` the home of the operations a bundle's phases share. every peer in
`1.6.procs` names its accessors as nouns: `1.6.4.keyrackd_unit_dir`, `_service_text`, `1.6.7.grepsafe_bin`,
`1.6.6.abandoned_timer_name`. a lone verb-first bundle splits one convention in two
(`rule.forbid.domain-term-inconsistency`). predicates do carry a verb: `is_applicable`, `is_converged`,
`is_slice_loaded`.

## .rework

clean within the bundle; a repo-wide change of convention is a separate act for the human.

## .confidence: 70%

## .where

`src/grove.provision/1.system/1.6.procs/1.6.8.testbound/_.sh`

## .verdict

ruled: kept (director review, clean rework), seed S19; taste goes to the commander at the pr
