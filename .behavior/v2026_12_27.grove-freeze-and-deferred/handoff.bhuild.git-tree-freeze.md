# handoff: one freeze for the fleet, in the supervisor role

for `ehmpathy/rhachet-roles-bhuild`, `src/domain.roles/supervisor/`. dispatch it in slice 5, once the family is proven on a live grove. until then the names below are settled and the code is not.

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
| `git.tree.freeze set --name <tree> --into <tier>` | one crew down to a tier |
| `git.tree.freeze set --idle <time> --into <tier> [--skip <tree>]…` | each idle crew down, less the ones named |
| `git.tree.rethaw --name <tree> [--into warm]` | the crew back, each clone in the conversation it left |
| `git.tree.backup --name <tree>` | one crew put into the camp backup, untouched |

each `set`, rethaw, and backup plans by default and acts on `--mode apply`. exit 0 done · 1 malfunction · 2 refused, with the fix named.

the rules it arrives with, each with its test:

- no copy goes before the next one is proven
- a clone mid-turn, or a process the crew did not start, refuses the freeze
- a rerun goes on from the tier it reached
- after deep, the grove reads naught of that crew, or the freeze fails by name

## .what changes in the role

these are the parts a plain copy would get wrong.

### 1. heal must never revive a frozen crew

a warm crew has no claude process. to `git.crew.heal` that is a **husk**, and `git.crew.poll --healable` would name it, so the next babysit tick would wake every crew a freeze put down. a cool or cold crew reads as down, and a deep one as a stale entry whose tree is gone.

⇒ one reader of a crew's tier in `skills/work/`, asked **before** any other verdict. poll, heal, boot, reboot, fell, ledger, and saturation all call it, so no two can disagree.

| verb | on a frozen crew |
|---|---|
| `git.crew.poll` | shows it as frozen, with its tier and since when. never healable, and never fellable for its silence |
| `git.crew.heal`, `git.crew.boot`, `git.crew.reboot`, `git.crew.send` | ✋, and names the `git.tree.rethaw` line |
| `git.crew.fell`, `git.tree.del` | ✋, and names `git.tree.rethaw --into warm` first. a fell of a deep crew would leave its backup kept for good, with no one to claim it |
| `git.crew.ledger` | keeps the entry, and its tier. a deep crew is not stale |
| `git.tree.set`, `git.tree.behavior` | ✋ on a name a frozen crew still owns |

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

the pack, the lay, and the timer are installed on each grove by `uladkasach/dev-env-setup`, at `/usr/local/lib/grove-backup/`. the verbs call that copy. absent on a grove: ✋, with the provision line that installs it. a second engine in this role would be a second backup format.

## .what the role's own practice asks for

| part | what is owed |
|---|---|
| `skills/` | the three skills (`git.tree.freeze`, `git.tree.rethaw`, `git.tree.backup`), and one `skills/work/freezework.sh` |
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
| a crew at rest was misread as busy, so it could not be frozen | idle is read by the panes, with the pane kept as a fixture |
| crews sat frozen, and no one knew who did it | the record says who froze it, when, and why |

## .not in this handoff

- which crews a director protects: stars, owed releases, a window the human has open. that is the director's policy, and it passes them with `--skip`
- a move of a crew to another grove

## .done

- one crew goes live → deep → live from a supervisor's own machine, and each clone answers in the conversation it left
- a babysit tick over a frozen fleet heals none of it and fells none of it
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

in order: wake each crew the old verbs froze, since the new ones cannot read their record · move each caller over · remove the verbs, their libraries, their tests, and the briefs that teach them. done when a search of each branch for the four names finds none.

---

dispatched by human + beaver 🦫
