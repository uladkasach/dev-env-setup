# F9 — a local grove declines the bundle, rather than land an inert drop-in

## .the fork
peer review (repo-rules, blocker.1) read `rule.require.identical-bundle-composition`'s first test as owed: does the file land? the drop-in is a 0644 file, and a laptop can keep it on disk.
- (a) decline the whole bundle on every tier but `cloud@*` (as shipped)
- (b) land the drop-in on every tier; decline only the daemon rungs (`sshd -t`, reload, `sshd -T`) where no daemon runs

## .taken = (a)
- the subject of the bundle is the ssh SERVER's config, and a local grove has no ssh server by invariant: `define.invariant.local-grove-is-outbound-only` drops inbound, and 2.3.ssh installs `openssh-server` on `cloud@*` alone and masks the unit elsewhere. the machine cannot have the subject, so it has no use for the subject's config
- under (b), the upsert's first gate (`sshd -t` on the candidate) cannot run on a laptop: there is no `sshd` binary. so (b) either writes an untested file into `/etc/ssh`, or declines at the same tier anyway, one rung later
- (b) costs a root prompt on every laptop apply (`sudo -v &&`) for a file no process reads
- the decline's reason now names the invariant, not the mask: "a local@unix grove has no ssh server (2.3.ssh)", with the full reason in `_.sh`

## .rework = clean
move the tier gate from the top of each phase to the daemon rungs; one asset write gains a local branch.

## .confidence = 75%
low point: the rule's own test reads "does the file land?", and a reader who weighs the file over its subject would take (b). the invariant is the counter, and the rule names the subject only by implication.

## .where
`src/grove.provision/2.shell/2.10.sshd/_.sh` (`.why only cloud@*`), both phases' step 0.
