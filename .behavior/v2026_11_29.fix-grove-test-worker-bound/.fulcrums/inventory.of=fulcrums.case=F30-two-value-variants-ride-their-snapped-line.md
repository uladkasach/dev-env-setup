# F30 — `slots.get`'s `processes: none` rides its snapped line, unsnapped

- fork: snap `slots.get`'s `processes: none`, or let the snapped `processes` branch prove its shape
- taken: leave it unsnapped; it is a value in a branch whose shape the transcript snaps
- why:
  - `processes: none` prints for a scope whose `cgroup.procs` is empty. systemd stops a transient
    scope the moment its last process exits, so the branch is a race between the unit list and the
    procs read; a fixture cannot keep a scope alive with no process in it
  - `watch`'s `their cores: none seen` began here too, and it is now snapped: an in-band run that
    exits once the watch has said its args reads 0 workers and one pin read on every run. the
    reviewer's point that in-band is deterministic was right, so only the race branch is left
- rework: clean — add a case to the skills play, then resnap
- confidence: 75%. the reviewer graded it nitpick; a human may still want each byte snapped
- where: `.agent/repo=.this/role=any/skills/testbound.slots.get.sh`
- verdict: ruled: kept (director review, clean rework), seed S19; taste goes to the commander at the pr
