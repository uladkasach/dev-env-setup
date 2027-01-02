# domain.term.choice.reason: iron

## .etymology
operators say "bare metal" and "big iron" for the machine itself, apart from what runs on it. a grove's iron is
that machine: what a crew uses up, and what a freeze returns. one short word replaces "disk, ram, and cpu", which
each sentence about a freeze had to spell out, and which drifted: some lines named two of the three.

rejected:
- `resources` — a term of aws and of terraform, so "the grove's resources" may be its bucket or its role
- `capacity` — reads as the room left over, or as the whole; it cannot say "this crew's part of it"
- `hardware` — names the parts, never the use of them
- `footprint` — names one crew's share alone; a grove has iron before any crew does

## .evidence

### the dimensional walk
- part: cpu · ram · disk → each is iron, and each is named `grove.iron.<part>`
- user: one crew alone · shared by several · the os → a freeze gives back the first; the second goes with its last user; the third stays
- tier: warm gives back cpu and ram · cool, cold, and deep add disk → so "iron given back" needs its parts beside it

not iron: the network, the bucket, a credential. a crew uses each, and no freeze gives them back to the grove.

### the narrative
a grove reads 90 percent disk and 81 percent ram. its director ejects twelve crews that wait on a review. the grove
gets back the iron those crews alone used, and the crews at work have it. the package cache stays until its last
crew goes, since that iron was shared.

## .invariants
- iron has three parts, and a claim about "all of it" is a claim about each of the three
- after a deep freeze, no iron on the grove is used by that crew alone

## .disputes
none.
