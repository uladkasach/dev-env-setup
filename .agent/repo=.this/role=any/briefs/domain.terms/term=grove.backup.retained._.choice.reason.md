# domain.term.choice.reason: retained

## .etymology
to retain is to keep on purpose, for a stated span. the word fits a window: a snapshot is retained until
its window ends, and the class names the span.

rejected:
- `protected` — implies a guard against a delete; a retained snapshot is guarded by no lock, only by a rule that has not yet acted
- `preserved` — implies it stays as it is forever; a retained snapshot expires

## .evidence

### the dimensional walk
- class: day · week · month · keep → 7 days · 31 days · forever · forever
- age: inside the window · past it → retained · expired, and recoverable for 30 days

### the narrative
a snapshot put on monday and superseded on wednesday is a day snapshot. it is retained until the next
monday, then the bucket's rule lets it go; the recover returns it to its own key within 30 days.

## .disputes
none.
