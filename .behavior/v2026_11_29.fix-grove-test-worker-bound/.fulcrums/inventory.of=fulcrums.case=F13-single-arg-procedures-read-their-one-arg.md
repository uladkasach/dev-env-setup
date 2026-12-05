# F13 — a single-arg procedure reads its one arg bare

## .the fork

r4 nitpick.1 asks that single-arg shell procedures (`cpu_list_count "$1"`, `claim_pass "$1"`) take a named arg too.

- (a) name every arg, one or many
- (b) name every arg past the first; a procedure with one input reads it bare

## .taken: (b)

`rule.forbid.positional-args` names the hazard: order. a call with one arg has no order to break and no
second value to confuse. every multi-arg procedure in this branch now takes named args (`run_jest bind= tag=`,
`field tag= key=`, `judge_bound tag= label=`, `say_scope scope= pad=`, `file_set target= mode=`). `claim_pass "$1"`
is the play shape every `.play/permanent/*` file shares.

## .rework

clean: a rename of the call sites in one file.

## .confidence: 75%

the rule's text says "positional args"; one arg is positional by a literal read. the reason above is the
rule's own why.

## .where

`.play/permanent/prove.test*bound*.play.sh`, `.agent/repo=.this/role=any/skills/testbound.*.sh`

## .verdict

ruled: kept (director review, clean rework), seed S19; taste goes to the commander at the pr
