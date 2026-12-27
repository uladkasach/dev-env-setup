# fulcrums

| case | title | rework | status | confidence |
|---|---|---|---|---|
| F1 | the sweep's first line is 2 days idle, by the crew's panes, into deep | clean | open | 75% |
| F2 | each live sweep waits for the human after its plan | clean | open | 90% |
| F3 | a rethaw's default is `--into live` | clean | open | 85% |
| F4 | warm ends the claude process and resumes its session, rather than stops it at the kernel | dirty | open | 90% |
| F5 | the crew's record lives in the camp backup, none on the box | dirty | open | 90% |
| F6 | a crew's branch leaves the clone at deep | clean | open | 80% |
| F7 | the transfer to another grove is its own work, out of this route | clean | open | 90% |
| F8 | deep lets go once s3's own hash of the put matches; no download | clean | open | 95% |
| F9 | a frozen pack carries `.temp`; a work file it may not carry refuses the freeze | clean | open | 80% |
| F10 | one backfill turns every chain into a whole file and clears the chains; no reader stays | dirty | ruled | — |
| F11 | this family replaces the directors' freeze verbs, and calls none of them | clean | ruled | — |
| F12 | a sweep takes `--skip <tree>`, so a director keeps the crews its policy protects | clean | open | 80% |
| F13 | the supervisor role gets the verbs; the pack and lay stay installed by this repo | dirty | open | 85% |
| F14 | the poll's `frozen` status becomes `stalled`, so `frozen` means a freeze alone | clean | open | 85% |

## F1 — 2 days idle, by its panes, into deep

- the fork: 7 days by file times into cool, as the first draft had; or the directors' read of idle, over a shorter wait, into deep
- taken: 2 days by the panes, into deep. file times picked 243 light trees worth about 30 GB; the crews that cost the most are the ones parked at a gate
- why not higher: the directors freeze at 30 minutes, for ram alone; how long a wait earns a full eject is the wisher's call

## F2 — each live sweep waits for the human

- the fork: run the sweep once its plays are green, or show the plan and wait
- taken: show the plan and wait. a sweep ejects crews from a live box
- why not higher: the wisher asked for relief now, and may prefer it unasked

## F3 — a rethaw goes into live by default

- the fork: stop at warm and print the boot line, as the retention route does, or boot the prior crew too
- taken: live, with `--into warm` as the choice. a human who calls a crew back means to work with it
- why not higher: a boot costs ram the human may not expect

## F4 — warm ends the process and resumes its session

- the fork: a kernel stop that keeps the process in memory, or the directors' deep pause that records the session and ends the process
- taken: the deep pause. the wisher's warm is frozen cpu **and** ram; the directors' own brief says a kernel stop frees no ram
- why not higher: a resume leans on claude's own session files, which a later version of claude could change

## F5 — the record lives in the camp backup

- the fork: one ledger entry left on the box, as the 2026-12-15 plan has it, or none
- taken: none. an eject is complete only if naught is left, and a record on grove-1 is of no use to anyone once grove-1 is gone
- why not higher: `freeze get` then reads the bucket, so it needs the wire

## F6 — the branch leaves the clone at deep

- the fork: leave the branch in the clone, as the 2026-12-15 plan has it, or remove it once the pack that carries its commits is in the bucket
- taken: remove it. a crew's unpushed commits can be its largest part: 110 MB for one tree read on the grove
- why not higher: a human who looks for the branch in the clone finds it absent

## F7 — the transfer is its own work

- the fork: build `git.tree.transfer` in this route, or on its own
- taken: on its own. the freeze and the rethaw stand without it, this route's ask never names it, and it waits on an infra grant they do not need. the wisher asked why it was here (S17), and no reason stood. its contract, a copy that wakes naught, is in `dreams/v2026_12_27.feat.git-tree-transfer.md`
- rework: clean. it adds a verb beside the family and changes none of it
- why not higher: the wisher asked why, and did not say drop it

## F8 — s3's own hash is the proof

- the fork: trust the sha a head read answers, as the retention blueprint has it; send the sha with the put, so s3 hashes what it receives and refuses a mismatch; or download the object and hash it
- taken: s3's hash, on the wisher's question of cost (S20). the head's sha is a label the box wrote (`grove.backup.operations.sh:687`), so it proves naught. s3's docs say it calculates the hash independently and accepts the object only on a match, so a download would prove the same at twice the wire time, plus the bill for each byte that leaves s3
- why not higher: a sha256 of the whole file covers a put up to 5 GB. a larger one goes up in parts, and there s3 checks the whole with a crc64, so the blueprint picks by size

## F10 — how the old chains leave

- the fork: let the chains leave one by one as passes replace them, with a chain reader kept until the last; or clear them all in one backfill
- taken: one backfill, on the wisher's word (S19). each chain is written as one whole file at its own last day, so no day, week, or month is lost [i002]; none goes until all are proven (F8)
- rework: dirty, since a chain let go is gone after 3 days

## F11 — replace, not compose

- the fork: warm calls the directors' `git.crew.freeze`; or this family does the step itself, and theirs is removed
- taken: replace, on the wisher's word (S21). one freeze for the fleet, one sense of the word, and no lean on a branch a grove may lack. it reaches the directors through the supervisor role

## F12 — who a sweep leaves alone

- the fork: the verb reads the directors' policy itself (stars, owed releases, the human's open window); or the caller names who to skip
- taken: `--skip`. stars and releases live in the directors' own records, and a verb in the supervisor role should not read those
- why not higher: a director who forgets the flag ejects a starred crew. no work is lost, and one rethaw brings it back

## F13 — what moves into the supervisor role

- the fork: move the pack and the lay along with the verbs; or move the verbs, and have them call the engine this repo installs on each grove
- taken: the verbs alone. the timer pass uses the same pack, and a second copy in the role would become a second backup format
- why not higher: the role then leans on a file another repo installs, so a grove this repo never provisioned gets a ✋

## F14 — `frozen` in the poll

- the fork: qualify both senses, or give the poll's accident of a still crew another word
- taken: `stalled`. its own flag is already `--stall-mins`, and the wisher owns "freeze" for the act on purpose
- why not higher: the word is that repo's to settle, by its own practice

## F9 — what the pack skips, once no original is left

- the fork: use the backup's pack as it is, and lose what it skips; or carry `.temp`, and refuse a crew with a work file no pack may carry
- taken: carry and refuse. the pack's skips were chosen for a tree that stays on disk (`grove.backup.operations.sh:49-67`). crews keep drafts in `.temp`, and a token pasted into a note cuts the whole note
- why not higher: a frozen pack then differs from the timer's by one dir, against the retention route's S13 (one artifact) and F8 (no residue beside the unit); and a sweep may refuse more crews than the wisher likes
