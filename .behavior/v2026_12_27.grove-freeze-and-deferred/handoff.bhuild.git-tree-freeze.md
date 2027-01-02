# handoff: one freeze for the fleet, in the supervisor role

for `ehmpathy/rhachet-roles-bhuild`, `src/domain.roles/supervisor/`. the code is in `uladkasach/dev-env-setup`, branch `beav/feat-grove-reorg`, and runs on the hetzner grove today: 129 crews were ejected by it, and the ones called back came back whole.

⚠️ **until this lands, a supervisor's poll, heal, and fell do not know a frozen crew.** on a grove with frozen crews, read `rhx git.tree.freeze get --all` first, and leave each crew it names alone.

beside tasks already in that repo: this is the freeze that #794 asks for (idle, and longest idle first until there is room). of #696, `git.crew.pause` and `unpause` are not to be promoted: this replaces them.

## .the outcome

a supervisor can put a crew down and call it back whole, with one family of verbs. every director gets it by the role it already enrolls. **no `git.crew.*` verb freezes or pauses a crew, in this role or in any director's branch, from then on.**

```
        freeze --into warm      --into cool        --into cold         --into deep
 LIVE ───────────▶ WARM ───────────▶ COOL ───────────▶ COLD ───────────▶ DEEP
  ▲              no process       no node_modules    one file on      off the grove, in
  │                                                  the grove        the camp backup
  └──────────────── rethaw: from any tier, into live (or --into warm) ──┘
```

## .what the role gains

| verb | what it does |
|---|---|
| `git.tree.freeze get [--name <tree>]` | each crew's tier, idle time, ram, and disk, and what a freeze would give back |
| `git.tree.freeze set` | **the one to run each day.** each crew idle 3 days goes to cold, each idle 14 days to deep |
| `git.tree.freeze set --name <tree> --into <tier>` | one crew down to a tier |
| `git.tree.freeze set --idle <time> --into <tier> [--skip <tree>]…` | each idle crew down, less the ones named |
| `git.tree.freeze set --idle <time> --into deep --until-free <size>` | longest idle first, and it stops once that much disk is free. with the room there it does naught, in a second, so a tick may run the same line for good: this one keeps room on a grove with no one's hand on it |
| `git.tree.rethaw --name <tree> [--into warm]` | the crew back, each clone in the conversation it left |
| `git.tree.backup --name <tree>` | one crew put into the camp backup, untouched |

each `set`, rethaw, and backup plans by default and acts on `--mode apply`. exit 0 done · 1 malfunction · 2 refused, with the fix named.

the rules it arrives with, each with its test:

- no copy goes before the next one is proven
- a clone mid-turn, or a process the crew did not start, refuses the freeze
- a rerun goes on from the tier it reached
- after deep, the grove has naught of that crew but its tombstone, or the freeze fails by name

### the tombstone: a frozen crew is not a lost one

a crew at cold or deep leaves one read-only **file** where its dir was, `~/git/<org>/_worktrees/<tree>`. its first line begins `🧊 frozen, not lost:`. below that: since when, where it is, and the one line that calls it back.

- whoever looks for the crew reads the file, and types that line. no more is owed
- git makes no tree over it, so the name cannot be taken by mistake
- a rethaw takes it out, and puts it back if it stops short. a sweep puts back one that was deleted

⇒ a verb of this role that asks "is the dir there?" now meets a third answer. where the path is a file with that first line, it prints the file and stops. it is no husk, no phantom, and no tree.

## .what changes in the role

these are the parts a plain copy would get wrong.

### 1. heal must never revive a frozen crew

a warm crew has no claude process. to `git.crew.heal` that is a **husk**, and `git.crew.poll --healable` would name it, so the next babysit tick would wake every crew a freeze put down. a cool or cold crew reads as down, and a deep one as a stale entry whose tree is gone.

⇒ one reader in `skills/work/`, asked **before** any other verdict. poll, heal, boot, reboot, fell, ledger, and saturation all call it, so no two can disagree.

⚠️ it must ask whether the crew was **put down on purpose**, and never its tier alone. a crew whose clone crashed has a dir and no clone, so it reads `warm` too, and a heal that refused on the tier would refuse every crew it exists for. the engine answers the two apart: the tier, and `put_down`, since when and by which command. it is void once the crew woke by any other hand, so a later crash is healed as ever. below, "frozen" means `put_down` says so, but for the fell, which asks the tier.

| verb | on a frozen crew |
|---|---|
| `git.crew.poll` | shows it as frozen, with its tier and since when. never healable, and never fellable for its silence |
| `git.crew.heal`, `git.crew.boot`, `git.crew.reboot`, `git.crew.send` | ✋, and names the `git.tree.rethaw` line. `put_down` is written before the first clone ends, so a crew in the midst of a freeze reads the same |
| a crew that crashed | healed, as ever. one still idle past a sweep's wait is frozen, and comes back in the conversation it was in |
| `git.crew.fell`, `git.tree.del` | **at warm and cool: goes on.** its dir is there, so the verb's own checks decide, as for any crew. **at cold and deep: ✋**, and names `git.tree.rethaw --into warm` first; that done, the same fell goes on. a fell there would leave its packed copy kept for good, with no one to claim it. ⚠️ ask the tier here, never `put_down`: a rethaw into warm sets `put_down`, so a refusal by it would print a fix that ends in the same refusal. |
| `git.crew.ledger` | keeps the entry, and its tier. a deep crew is not stale |
| `git.tree.set`, `git.tree.behavior` | ✋ on a name a frozen crew still owns, and print its tombstone. (a repo's own clone never leaves its grove, so a new tree finds it there) |
| `git.pull.watch` | no change. a watch ends with its clone, as at any stop. the clone is told as it wakes, and sets it again |

### 2. the word `frozen` changes hands

today `crew.status = frozen` 🧊 means "still, and nobody waits on it": a crew that stalled by accident. a freeze is on purpose. one word may not carry both.

| today | after |
|---|---|
| `frozen` 🧊: still, the supervisor's move | **`stalled`**. the flag that decides it is already `--stall-mins`. it needs a glyph of its own |
| — | **`frozen`** 🧊: put down on purpose; nobody's move until a rethaw |

rename it first, in its own commit, before the family lands: the enum in the `crewwork.*` and `pollwork.*` libraries, their tests, and the briefs that show it.

### 3. a freeze runs where the tree is

the family runs on the grove itself. here a supervisor runs it from another machine. so each verb takes `--grove`, reads its default from the ledger, and never falls back to this machine. `git.tree.del` has the pattern: it sends its own bytes over ssh, so there is no second copy to drift.

### 4. the backup engine stays where it is

the pack, the lay, and the timer are installed on each grove by `uladkasach/dev-env-setup`, at `/usr/local/lib/grove-backup/`. the verbs call that copy. a second engine in this role would be a second backup format.

the crew's record, the rule that tells its tier, its dirs on the box, and its lock live there too, since the timer reads all of them. ⇒ `skills/work/`'s one reader of a tier (part 1) asks the engine, and keeps no rule of its own.

the two are released apart, so an engine can be older or newer than the verb that calls it. bash drops an argument it does not know, so an old one would answer a new ask with the wrong pack and no error. the engine has one number, and each verb asks it as it loads. no engine, or an older one: ✋, with the provision line. a newer one: ✋, with the line that upgrades this role. the number moves only when a call between the two changes. ⚠️ from then until both are out on a grove, no crew there can be frozen or called back, so release the two together.

### 5. one read of who is open, and one boot by id

a freeze has to know each clone that is open, its duct, and its conversation, and a rethaw has to put each back. `git.crew.heal` and `git.crew.boot --resume` need the same two answers, and have weaker ones today:

| | today | after |
|---|---|---|
| who is open, and where | no answer. the duct's registry has a `sessionId` field, with a reader and a writer that no one calls | `crew_seats_of`: one seat per duct, from the record claude itself keeps of each clone (`sessions/<pid>.json`: its session, its duct, its entrypoint). read at the moment it is asked, so naught has to be kept up to date. a crash leaves that record behind, so a crashed clone is found too |
| how it is booted again | by the role's name, `--resume mechanic`, which can open a picker, and can pick another conversation of that name | `crew_seat_boot`: by session id, in the duct it left, then proven by that same id |

both join `crewwork.*`. heal, boot, freeze, and rethaw all call them, and the unused `sessionId` field goes. a crash that heal revives then wakes in its own conversation, by the same code a rethaw uses.

## .what the role's own practice asks for

| part | what is owed |
|---|---|
| `skills/` | the three skills (`git.tree.freeze`, `git.tree.rethaw`, `git.tree.backup`), and the pure rules as `skills/work/freezework.rules.sh`. who a crew is, and how it is stopped and booted, joins `crewwork.*`; the shared arguments and refusals use the role's own |
| tests | each beside its skill, on real captures in `skills/work/.test/.assets/`: a warm pane, a husk, and a stalled pane told apart, each red without the cure |
| `briefs/tools/rule.always.entool-the-layer-you-drop-below.md` and `.md.min` | the new verbs in its verb table |
| `briefs/glossary.of=supervisor.md` and `.md.min` | one line each: freeze, rethaw, the five tiers, stalled |
| `briefs/tick/rule.require.babysit-cron-per-dispatch-fleet.md` and `.md.min` | a full grove has a third lever. today: halt sprouts, then fell. after: freeze each crew parked at a human's gate too |
| `briefs/grove/` | one new brief on when to use which tier. it does not boot, so it gets a line in `catalog.of=supervisor.briefs.md`, or the boot-budget clamp turns red |
| `briefs/sponsor/define.invariant.crew.inflight-implies-sponsored.md` | an inflight crew with no sponsor may be frozen, not only felled |
| domain terms, `role=supervisor/` | clusters for `tree.freeze`, `tree.rethaw`, `tree.tier`, and `crew.status` as amended |
| `boot.yml` | still within 10,000 tokens |
| `readme.md` | the new verbs, and the count |

## .lessons to clamp, not to relearn

the directors' own freeze verbs were paid for with these. each owes a test here.

| what went wrong for them | what this family does |
|---|---|
| a frozen crew woke in a fresh conversation, not its own | the record names each clone's role and session, and the rethaw resumes that session or fails |
| a freeze had no sure way back | the way back is proven on a live crew before the family is dispatched |
| a crew at rest was misread as busy, so it could not be frozen | idle is read from the record claude itself keeps of each session, never from the look of a pane. claude ends that file with no newline: a reader that joins many of them by line sees one, and takes each clone for one with no record. read them apart (`grove_facts_get`) |
| crews sat frozen, and no one knew who did it | the record says when, and by which command |

and two found as this family was designed:

| what would go wrong | what this family does |
|---|---|
| the seat's keyrack daemon was started by one crew, so to end that crew's processes would sign out the rest | a daemon that serves the whole seat is told by name, and no freeze ends it. the crew whose packages it runs from goes to warm and no lower, with the way out printed |
| tmux writes `_` for each `.`, so two trees can share a session name | a session is a crew's when its name fits and its pane works in the tree |

and five found on a live grove:

| what went wrong | what this family does |
|---|---|
| a clone told only "you were called back" took it for an order, and began work again | the wake-up text asks naught of it: say ok, and rest until asked |
| an install failed on a repo whose own `dist/` one of its packages is made from | a failed install builds the repo, then installs whole again |
| a package shipped folders its owner may not write, so its `node_modules` would not delete, and the crew stopped partway | the delete opens such folders and goes on. it touches no file's mode: those files are one with pnpm's shared copy |
| a window that has just opened is still in the systemd scope of the tmux server, for up to 2 s: 25 of 60 were. a process of another crew then reads as this one's | a scope the server itself is in is taken for no window's |
| two crews of one repo came back at the same moment, and one failed: git gives up at once on a config another git has locked | each write to a shared clone's config waits, and tries again |

## .what it costs, measured

on one grove of 36 cores, with crews at work on it all the while, 2026-12-30:

| act | took |
|---|---|
| `git.tree.freeze get`, the whole grove: tier, idle count, what an eject would free. 396 crews on it and 131 at deep, at a load of 42 | 56s |
| one crew, live → deep, in a sweep | 51s for the middle one, 85s or less for nine in ten, 175s at most |
| one crew, deep → live, its install included | 73s |
| a sweep that ejected 129 crews, one at a time | 2h 23m, and 45 GB of disk back |

so a tick calls `get` once for the whole grove, never once per crew, and a sweep runs in a window of its own.

**how `get` finds the idle ones fast.** three reads for the whole grove, never one per crew: tmux's panes, the process table, and the record claude keeps of each clone (`sessions/<pid>.json`: its status, and since when). a clone is idle since that time. no pane is read, no tree is walked. its disk is weighed from names alone: each tree's own bytes with `node_modules` left out, and one copy of each package.

## .not in this handoff

- which crews a director protects: stars, owed releases, a window the human has open. that is the director's policy, and it passes them with `--skip`
- a move of a crew to another grove

## .done

- one crew goes live → deep → live from a supervisor's own machine, and each clone answers in the conversation it left
- a babysit tick over a frozen fleet heals none of it and fells none of it
- a sprout onto the name of a frozen crew is refused, and prints the line that calls it back
- a crew whose pr merged is felled from each tier, by the printed lines alone; none reads as frozen after
- two clones open, one of them crashed: a rethaw has both back, each in its own duct and conversation. `git.crew.heal` on such a crash, with no freeze, does the same by the same two functions
- a sweep refuses by name a crew whose pane a human typed in a minute ago, with naught sent, and the rest go
- each line a verb prints runs from any repo that has the role; the `cd` in front of it goes, since the role is linked there. the engine prints lines of its own, with the same `cd`: that one goes too, and from then the engine gives back what stopped it, and the verbs alone word it
- a crew that a freeze is at work on is not healed, and one that crashed is
- a search of this role for `git.crew.freeze`, `git.crew.pause`, `git.crew.unpause`, and `git.crew.mem` finds none

## .after it lands: the directors' branches

theirs to do, once they enroll the version that has the family.

| goes | in its place |
|---|---|
| `git.crew.freeze --mode deep` and `--mode soft` | `git.tree.freeze set --into warm` |
| `git.crew.pause`, and its session and work libraries | the same line |
| `git.crew.unpause` | `git.tree.rethaw` |
| `git.crew.mem` | `git.tree.freeze get` |
| the gate freeze | `git.tree.freeze set --idle <time> --into <tier> --skip <tree>…` |

in order: the ticks that freeze, heal, or boot, paused since the first sweep, stay paused until each caller is moved over · a crew the old verbs froze needs no wake first, since the new ones find its conversation on disk · move each caller over · remove the verbs, their libraries, their tests, and the briefs that teach them. done when a search of each branch for the four names finds none.

---

dispatched by human + beaver 🦫
