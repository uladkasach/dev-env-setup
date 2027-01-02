# rule.always.itemize-the-cascades

> **a cascade = work this route found, and does not do. each gets one file in the route, at the moment
> you decide, and is sent at the shipgate, never before. a cascade with no file was dropped.**

| | kind | it is | it comes from |
|---|---|---|---|
| **CL** | cascade, later | ours, put off | a concession with a later repair, or your own eye |
| **CR** | cascade, reseed | not this route's: a defect another owns, or a rule that misled a reviewer | a dispute, or your own eye |

three peers in the route: `.seeds/` is what came in, `.fulcrums/` is what you decided, `.cascades/` is
what goes out.

`$route/.cascades/CL$00N-$slug.md` · `$route/.cascades/CR$00N-$slug.md`

```md
---
from: self            # or <reviewer>/<round>/<concern>
repo: <org>/<repo>    # who owes the repair
task: null            # its task, once sent: <org>/<repo>#NNN
hazardous: no         # these three in a CL alone
pointless: no
bothersome: no
---
# what is owed

where: the file and line · why it is not done here · the shape of the repair
```

- any of the three is `yes` → no file. repair it now (`rule.always.prove-each-disposition`)
- one file each, and no summary beside them: the list is the directory
- it waits in the route until the shipgate: the last stone before the route ships. what you decide may change as you build
- there, read each again: still true → send it · repaired, or no longer so → `task: dropped. <why>`. none is left at `task: null`, but the next
- the `CR` of a dispute under 90% is **not sent until the sponsor rules on it**, on the pull: you may be wrong, and then their rule was right. upheld → send it · overturned → repair the concern, and `task: dropped. overturned`
- a file is never deleted: a cascade that is gone from sight is a cascade forgotten
- the one that may go early: harm is live at its owner now, and will not wait for this route
- a cascade is no fulcrum: a fulcrum is a choice the sponsor may turn, a cascade is work with an owner
- no route bound → a dream, in `.dream/`

| when… | then… |
|---|---|
| you write "later", "a followup", "out of scope", or "their repo" in any file | 🔴 that is a cascade. the file is owed now |
| you repair it after all | `task: dropped. repaired in <where>` |
| you defer a concern | write its `CL` first, then name it in the `.taken`: `- later: .cascades/CL001-….md` |
| you dispute a concern | write its `CR` first, then name it in the fulcrum: `- orphaned: no. .cascades/CR001-….md`; or `none`, and why |
| you would send one while the route still builds | wait. it may change, and a sent task cannot be unsaid |

blocker: a cascade with no file · a file deleted · a `CL` with a question unanswered, or `yes` · files swept together at the end.
