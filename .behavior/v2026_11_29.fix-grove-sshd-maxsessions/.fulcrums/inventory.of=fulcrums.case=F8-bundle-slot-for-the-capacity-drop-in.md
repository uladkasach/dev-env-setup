# F8 — where the capacity drop-in lives in the bundle tree

## .the fork
the vision says "`2.3.ssh` … converges one new drop-in". `2.3.ssh` already uses all four phases (provision = the packages, configure = the box's keypair).
- (a) widen `2.3.ssh/configure.*` to write both the keypair and the drop-in
- (b) nest a child under `2.3.ssh` — but no bundle in the tree has both phase files and child dirs
- (c) a peer bundle in `2.shell`, dispatched right after `2.3.ssh`

## .taken = (c), as `2.10.sshd`
- a keypair and a daemon config are repaired by different acts, so they owe separate verdicts — the same reason `2.3.ssh` already splits its package from its key
- (b) would be the first bundle of a mixed shape; `prove.every-bundle-is-dispatched` and the one-kind-of-bundle rule both read the tree as uniform
- the `2.4` slot is retired on purpose (`2.shell/_.sh`), so the next free number is `2.10`; the dispatch order, not the number, puts it after `2.3`

## .also taken: two overrides, `GROVE_SSHD_DIR` and `GROVE_SSHD_BIN`
both phases read `${GROVE_SSHD_DIR:-/etc/ssh}` and `${GROVE_SSHD_BIN:-/usr/sbin/sshd}`, so `prove.sshd-capacity-refuses-a-bad-candidate` can drive the real upsert against a fixture, and prove the absent-sshd ✋. the same shape as `GROVE_ENV_SEAT`: each override serves a play, never a box. `_.sh` names both in its header.

## .rework = clean
a rename of the dir and its function prefix; one dispatch line; the caps skill's `--what` slug.

## .confidence = 80%
low point: the vision text named `2.3.ssh`, so a reader may look for the drop-in there first.

## .where
`src/grove.provision/2.shell/2.10.sshd/`, `src/grove.provision/2.shell/_.sh`
