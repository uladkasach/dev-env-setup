# domain.term.choice.reason: preference

## .etymology
the human's own word: asked how to keep their key choices through an update, they called
them preferences. the word says whose the choice is (the person at the keyboard, not the
box) and that alternatives exist.

rejected:
- `config` — names any value, the repo's own included; it cannot tell the human's choice
  apart from the declaration it overrides
- `override` — names the act against a default, not what is kept; and a box whose choice
  equals the default overrides naught yet still has a preference
- `option` — names one of the VALUES (`workspace-overview`), so it would name both halves
- `toggle` — implies two values; `desktop.super-tap` has three

## .evidence

### dimensional decomposition — two axes sort every per-box difference in this repo
| | the repo decides the value | the human decides the value |
|---|---|---|
| **the box class decides whether it runs** | a decline (`6.apps` off `local@unix`) | — empty: a human cannot make a box run what it cannot |
| **every box runs it** | a repo default | a **preference** (N values) · an opt-in (2 values, off tears down) |

the bottom-right cell had one mechanism (opt-in) and needed a second for N-valued choices.

### scenario timeline
1. the repo default for a bare super press was `Disable`
2. the human reorders workspaces from the overview, and asked for it back
3. a peer's update could restore `Disable` and wipe it again
4. the marker `desktop.super-tap=workspace-overview` on the human's box survives that update;
   another human's box, with no marker, keeps the default

## .invariants
- a box's value is its marker's value, else the repo default — never a third source
- a marker whose value the repo no longer offers stops the owner bundle; it never falls back
- one marker per name per box
- a bundle reads markers and never writes them
