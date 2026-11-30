# F6 — what the camper seat's verify may claim

## .the fork
`sshd -T` loads host keys, which only root can read, so camper cannot print the effective config.
- (a) camper reads the DECLARED value in our 0644 drop-in (✔ / ✋), and declines the EFFECTIVE rung 🌙 with the ground-seat command
- (b) camper's verify declines whole
- (c) camper parses every drop-in to infer the effective value

## .taken = (a)
- (b) loses a real check: an absent or drifted drop-in is readable by any user
- (c) re-implements sshd's precedence rules in bash; a second parser that drifts from the real one is the cry-wolf shape

the same rule binds the ground seat: `sshd -T` names no source, so neither seat claims which file won. both list every file that declares the key (a grep, not a precedence walk).

## .rework = clean

## .confidence = 85%
`sshd -T` as non-root is assumed to fail on host keys; read it on the box at execution.

## .where
`2.3.ssh` verify, camper branch.
