# domain.term: lane

term.chosen   = grove.backup.lane
term.kind     = noun
term.boundary = grove.backup
term.synonyms.forbidden:
- track
- stream
- channel
- mode

## .what
which of a grove's two addresses in the bucket a key sits at:

| lane | address | who writes it |
|---|---|---|
| **the bound** | `grove=<g>/bound=inside/…` | each pass, and each verb |
| **the old lane** | `grove=<g>/user=…` | no one any more. read until infra has emptied it |

- a snapshot found in both is one snapshot, and the bound's is the one read
- a pass copies each snapshot of the old lane into the bound; a restore names one it had to read from the old lane
- a frozen crew sits in the bound alone

never the two files of a tree: those are its contribution and its conversation.

## .refs
- src/grove.provision/5.devtools/5.27.backup/grove.backup.operations.sh   # grove_backup_key_parse says a key's lane
- `grove.backup.contribution` · `grove.backup.conversation`

## .reason
- `term=grove.backup.lane._.choice.reason.md`
