# howto.rotate-the-camp-github-token

## .what

`@all.camp.GITHUB_TOKEN` is a classic pat with a fixed life. it expires on github's clock,
so every few months a grove's git and `gh` stop at once. **this is a scheduled rotation, not
an outage.** a human mints the next pat; one command puts it on the rack.

## .the symptom

```
remote: Invalid username or token. Password authentication is not supported for Git operations.
fatal: Authentication failed for 'https://github.com/…'
```

and, from the credential helper, on the same push:

```
✋ git-credential-keyrack: github REJECTED @all.camp.GITHUB_TOKEN
   └─ fix: ask your sponsor to mint a fresh classic pat (scope repo) and rotate it:
```

⚠️ **`keyrack status` still reads `unlocked`.** the rack answers fine; the PAT inside it is
dead. a session that trusts the status hunts for a helper defect that does not exist.

## .how the helper learns of it

git's credential protocol, no extra call. git asks the helper `get`, sends the pat, and on a
`401` it calls the same helper with `erase` and the rejected credential on stdin. the helper
speaks only when that credential is its own (`github.com`, `https`, `x-access-token`), and
exits 0 so git reports no second fault. a good push never reaches `erase`, so it costs naught.

## .confirm it

run on the grove. the value goes into `gh`'s env, never argv, never stdout:

```sh
rhx git.grove.send <grove> --what 'GH_TOKEN="$(rhx keyrack get --owner ehmpath --key GITHUB_TOKEN --org @all --env camp --unlock --allow-dangerous --value)" gh api -i user | grep -iE "^HTTP|github-authentication-token-expiration|\"login\""'
rhx git.grove.read <grove> --lines 10
```

| reply | means |
|---|---|
| `200` + `Github-Authentication-Token-Expiration: <date>` | alive; the header names the next rotation day |
| `401 Bad credentials` | expired or revoked — rotate |

🛑 **`--allow-dangerous` is required here.** without it keyrack's firewall blocks a classic
`ghp_` pat, the get returns empty, and github answers `401` to an empty token — a false
"expired".

## .rotate it

1. the sponsor mints a classic pat at github.com/settings/tokens — scope `repo` (plus
   `workflow`, `read:org`, `read:user`, `user:email` to match the prior one), 90-day life
2. from the laptop, type it on the box over an ssh tty:

```sh
rhx git.grove.auth.github.set <grove> --refresh --mode plan
rhx git.grove.auth.github.set <grove> --refresh --mode apply
```

3. confirm it, as above: a `200` and the new expiry date

- **`--refresh`**: the slug already has a value, the dead one
- **no switch to the camp account on the laptop.** the grove carries the camp identity; the
  skill writes there (`rule.require.aws-params-on-camp-groves-only`)
- **one write serves every camp grove.** `aws.params` is central, so no per-box push

## .measured — 2026-12-04

a push from a hetzner camp grove failed with *Invalid username or token* while
the rack read `unlocked` with ~500m left. the probe answered `401`. a fresh pat set via
`git.grove.auth.github.set --refresh` answered `200`, expiry `2027-03-04`.

## .see also

- `rule.require.github-token-at-all-camp` — why the token lives at `@all.camp` in `aws.params`
- `git-credential-keyrack.sh` — the `erase` verb that names a rejected pat
- `prove.credential-helper-names-a-rejected-pat` — the clamp, against real github
