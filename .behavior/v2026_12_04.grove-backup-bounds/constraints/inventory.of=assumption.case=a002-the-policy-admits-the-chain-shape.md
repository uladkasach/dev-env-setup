# a002 — the policy admits the chain shape

## .claim

the bucket's allowed shapes include a conversation chain segment in the inside bound: `grove=<slug>/bound=inside/user=<seat>/<chain subject>/chain=<ts>/seg=<nnnn>.tar.gz`.

## .about

ahbode/infrastructure — the bucket policy

## .why not converted

the pattern is infra's. the handoff names the dated subject shape alone; the chain shape comes from this repo's efficiency route, which infra has not seen.

## .evidence

| evidence | strength | source |
|---|---|---|
| the hetzner grove's timed passes put `bound=inside/…/chain=<ts>/seg=<nnnn>.tar.gz` keys, and the bucket lists them | a test against the real dependency | 2026-12-24, `read.backup-bucket-usage` on that grove |

## .blast radius

every chain put refused: each conversation dir (`~/.claude`, `.agent/.actors`) goes unbacked from the day the deny lands.

## .on break

| break | required response |
|---|---|
| a chain put is refused | surfaced at once: the pass halts, names the refused key, and names both the grant and the key pattern as the cause |

## .feeds

- `i008-a-grove-writes-only-its-own-bound`
- `g001-every-key-takes-an-allowed-shape`

## .review by

2027-03-01
