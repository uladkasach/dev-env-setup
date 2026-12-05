# a003 — a grove runs systemd 243 or later

## .claim

a grove's user manager is systemd 243 or later, so it accepts `OOMPolicy` and
`CollectMode` on a transient scope.

## .about

the grove's os image; this bundle never installs systemd

## .why not converted

the scope asks for `OOMPolicy=continue` so that a worker the kernel kills for ram does
not stop the run. an older manager has no such knob: a scope without it would let one
ram kill stop jest before it can say why. so the knob stays, and its floor is assumed.

## .evidence

| evidence | strength | source |
|---|---|---|
| the grove's verify read systemd 255, 2026-12-02 | a runtime monitor | `rhx grove.provision --what 1.6.8.testbound --mode plan` |
| `OOMPolicy` landed in systemd 243 (2019); `CollectMode` in 236 | upstream release notes | systemd's NEWS |

## .blast radius

the manager refuses every scope, so every jest run on the box stops with 💥 at start.

## .on break

| break | required response |
|---|---|
| systemd older than 243 | surfaced at the next plan or apply: the verify fails and cites `[a003]` |
| a run starts on such a box | surfaced at once: 💥 with the manager's own words, exit 1, jest never ran |

## .feeds

- `i002-the-jest-runs-share-one-ram-cap`

## .review by

2027-06-01
