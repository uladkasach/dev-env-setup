# F11 — the bundle's files keep the shape the repo's runtime reads

## .the fork
peer review asked for three shapes the runtime does not read the way the rule assumes:
- one procedure per file (scopeleaks n2, behavior-hazards n2)
- a verify that exits 2 behind a `ConstraintError:` header (maintenance n1)
- the play's `claim` checks as named functions, never `eval` strings (decode-friction n4)

## .taken = keep the runtime's shape
- **one procedure per file is not loadable.** `grove.provision._.sh:514-520` sources only `_.sh` and the four phase names; every other `*.sh` in a bundle dir is a payload, never sourced. an operation in its own file would never be defined. so each operation lives in the phase that calls it, or in `_.sh` where both phases share it — the shape of `2.3.ssh/provision.upsert.sh` (`grove_provision_2_3_ssh_unit_converge`)
- **a verify exits 1 on a failed claim.** `bundle.upgrade` reads a phase's exit; the repo's verifies print `✋ ConstraintError:` and `return 1` (`1.14.updates/configure.verify.sh`, nine sites). the header names who fixes a claim; the exit says a claim failed. a lone verify that exits 2 would read differently to the runtime than its peers
- **the play's `check=` strings stay `eval`.** each is a one-line file test beside its claim (`[[ ! -e "$live" ]]`); a function per check would put the test far from the claim it guards. the per-run normalizer was named (`as_snappable`), which was the decode the reviewer could not read

## .rework = clean
split operations into files once the runtime sources them · a verify exit of 2 across every bundle, at once · check functions in the play.

## .confidence = 80%
low point: the mechanic rules read as universal, and a reader who does not know the runtime's source loop sees a rule broken.

## .where
`src/grove.provision/2.shell/2.10.sshd/*.sh`, `.play/permanent/prove.sshd-capacity-refuses-a-bad-candidate.play.sh`.
