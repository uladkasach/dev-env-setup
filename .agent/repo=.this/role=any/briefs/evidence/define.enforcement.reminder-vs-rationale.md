# define.enforcement.reminder-vs-rationale

## .what

two separate ways to enforce a judgment call:

| | **reminder** | **rationale** |
|---|---|---|
| it asks | did you consider it? | is your answer right? |
| it checks | an answer is present, per question | the reason behind the answer |
| it needs | a fixed list of questions, each a yes or no | a parser for the evidence, or a brain to read it |
| it catches | the question nobody asked | the wrong answer, or the dishonest one |
| it misses | a yes by reflex | little, but it refuses good answers on their form |
| it costs | one `if` | a format, its checks, and upkeep of both |

## .start with the reminder

most misses are of attention, never of judgment. a brain that is asked "is this hazardous?" mostly
answers well. what goes wrong is that nobody asked. so the reminder gets most of the gain for the
least cost.

1. put the reminder at the moment of the choice, on the command that makes it
2. an unanswered question refuses the act, and prints the question. it never says what to answer
3. look for the answer where it is explained already. a flag beside a doc makes the author say it twice, and the flag gets no why. so a peer or a human can also read it later
4. go to the rationale only with evidence: the records show wrong answers, and the harm is worth the cost

often step 4 needs no new check. a reviewer who already reads the work can weigh the recorded answers.

## .how hard it stops is another question

a reminder may still block: it refuses until each question has an answer. that is a firm stop on
*did you ask*, and no opinion on *what you found*. so "it is only a reminder" never means "it can be
skipped".

## .the bound

a fact a machine can settle needs neither. make it impossible to get wrong: a type, a closed list,
one lock. these two are for calls that take judgment.

## .examples

a surf school's `cancelLesson` command, for a day with storm swell:

- 👎 the command reads a swell report, computes a risk, and refuses a cancel whose reason it does not believe
- 👍 the command asks `refund? yes | no` and `boards back? yes | no`. one unanswered → it prints the question, and stops

the driver's review answers, as `ehmpathy/rhachet-roles-bhrain` is asked to build them:

- 👎 each concession carries a proof file; the engine checks its cites, its quotes, and its rate against a floor
- 👍 the driver explains each concession in a doc it writes anyway. the engine looks there for `reachable: yes`, `rational: yes`, `relevant: yes`, each with its why; one absent → the question is printed

the first was drafted at full length before anyone asked whether a reminder would do.

## .the test

> do they answer it wrong, or do they never ask it?

never ask → a reminder. asked, and still wrong, with cases to show → the rationale.

## .enforcement

- a check of the rationale built with no case of a wrong answer to show = **blocker**
- a reminder that can go unanswered with no refusal = **blocker**
- a reminder that hints at the answer it wants = **nitpick**

## .see also

- `rule.forbid.complexity-expansion` (architect) — a check nobody needs yet is a part to refuse
- `rule.always.prove-each-disposition` (driver) — the questions the example asks
