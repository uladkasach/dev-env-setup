# F18 — the opt-out guard stops an unasked apply, never a deliberate one

- fork: keep `testbound_is_human` as a tty or `__I_AM_HUMAN=true`, or drop the env arm so no
  caller can pass it with one variable
- taken: keep both arms, and say plainly what the guard can and cannot stop
- why:
  - the marker is a plain file under the seat's own `~/.config`. any process of the seat can
    write it with `touch`, so no guard inside the skill can make the fence a lock. a drop of the
    env arm would close one door of a room with no walls
  - the guard's job is the accidental apply: a crew that copies a fix-text, or runs the verb by
    habit. a tty or an explicit `__I_AM_HUMAN=true` stops that; a deliberate lie gets past either
  - `__I_AM_HUMAN=true` is the seam every rhachet meter declares (`phone.contacts.uses`:
    "need a tty, or __I_AM_HUMAN=true"), and this repo's `machine.openhours.optin.del` uses it the
    same way. the snapshot play drives the apply leg through it, so the leg stays proven
  - a fence no crew could cross would need the marker outside the seat's write reach — a
    root-owned path. this bundle is seat-scoped by design (no sudo), so that is a design change,
    not a fix
- what changed: `testbound.operations.sh` and `testbound.del.sh` no longer claim the guard keeps
  a crew from the marker; each says it stops an unasked apply, and names the file's reach
- rework: clean — drop the env arm and drive the snapshot's apply leg some other way, or move
  the marker under a root-owned path (dirty: the bundle would need root)
- confidence: 75%. low because two reviewers read the env arm as a bypass, and a human may want a
  harder fence than the repo's meters carry
- where: `testbound.operations.sh` (`testbound_is_human`), `testbound.del.sh` header
- verdict: kept as taken, by the director (seed S16)
