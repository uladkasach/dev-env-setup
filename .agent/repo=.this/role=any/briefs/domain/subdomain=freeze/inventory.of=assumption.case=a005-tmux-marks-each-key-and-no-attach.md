# a005 — tmux marks each key, and no attach

## .claim

tmux moves the activity time of a client at each key typed in it, and does not move it later than the
client's own start when a client attaches and no one types.

## .about

tmux — a third party.

## .why not converted

no one but the terminal server sees the keys.

## .evidence

| evidence | strength | source |
|---|---|---|
| a real tmux was asked both ways: after a key, and after an attach alone | a test against the real dependency | the tests that cite `[freeze.a005]`, each run |

## .blast radius

a key not seen: a sweep closes a window with a prompt half typed, and that prompt is lost.
an attach taken for a key: a laptop that opens its tabs again bars every sweep.

## .on break

| break | required response |
|---|---|
| a new tmux answers otherwise, either way | surfaced at the next test run, before the freeze is used with it |

## .feeds

- `[freeze.i003]`

## .review by

2027-06-30
