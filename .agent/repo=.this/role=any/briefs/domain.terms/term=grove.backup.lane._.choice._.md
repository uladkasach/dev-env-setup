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
one of the two ways a subject's bytes ride to the bucket. each lane lives under the subject's own key, so a subject owns both:

| lane | carries | key, under the subject | a pass puts |
|---|---|---|---|
| **full** | the subject's work (for a tree: edits, staged copies, unpushed commits) | `…/repo=<r>/tree=<t>/date=<day>.tar.gz` | one whole tarball, only when the work changed |
| **chain** | the subject's conversation dir (`.agent/.actors`; for a home, `~/.claude`) | `…/repo=<r>/tree=<t>/actors/chain=<ts>/seg=NNNN.tar.gz` | one segment: only what changed since the last; `seg=0000` is the base |

the rules that follow:
- a chain is per subject, never shared across subjects
- a pass counts a subject once, whichever lanes it put
- a restore lays the full lane, then the chain lane: the base, then each segment in order
- `~/.claude` rides the chain lane alone; `~/.rhachet` rides the full lane alone
- a chain starts over with a fresh base when its segments outweigh its base, reach the cap, or the pack rules move

## .refs
- src/grove.provision/5.devtools/5.27.backup/grove.backup.operations.sh   # grove_backup_key (full), grove_backup_chain_key (chain)
- `term=grove.backup.subject` — what owns the lanes

## .reason
- `term=grove.backup.lane._.choice.reason.md`
