#!/usr/bin/env bash
######################################################################
# .what = run a TRACKED play from `.play/permanent/`, on THIS box
#
# .why  every other way to reach a play is grove-shaped. `git.grove.send
#       --play` sends one down a duct, and `git.grove.play.await` waits on it —
#       so a play whose subject is the LAPTOP had no runner at all, and the
#       only way to drive one was a bare `bash .play/permanent/<x>.play.sh`.
#
#       ⇒ that is an ad-hoc command, and an ad-hoc command is exactly what this
#         repo forbids as a proof: it is unrecorded, unbounded, unaudited, and
#         it names its subject by a path a reader must retype correctly
#         (`rule.require.install-via-procedures`).
#
# 🛑 .why it refuses a play that WRITES
#       `rule.forbid.repair-plays` allows exactly two write shapes, and one of
#       them (`rollback.*`) lives in the GITIGNORED `.play/temporary/` — a
#       separate dir, so it is not reachable from `.play/permanent/` by
#       construction. the other is a discrimination probe, which is a `prove.*`.
#
#       ⇒ so this runner accepts the READ verbs plus `prove.*`, and refuses
#         `repair.*` by name. the verb is not decoration here; it is the
#         contract that says what the play may do to the box.
#
# ⚠️ .why the play is named by SLUG and not by path
#       a path is a second declaration of where plays live, retyped at every
#       call site. the dir is the inventory; this reads a slug against it, so a
#       moved dir breaks one line rather than every caller
#       (`rule.require.bundle-as-sole-declaration`).
#
# guarantee:
#   - the play must be a PATH THIS REPO PUBLISHES: under `.play/permanent/`, and
#     in git's INDEX. a path that escapes the dir is refused, so this cannot be
#     turned into a general shell; an untracked file in the dir is refused too,
#     so a pulled tree cannot plant one
#
#     🛑 and the word is PATH, never BYTES. this asks whether git tracks the
#        path; it does not ask whether the disk matches the index, so a MODIFIED
#        tracked play still runs — the block at the `--error-unmatch` check
#        carries the measurement, and the residue that word leaves open
#   - every run is BOUNDED. a play that hangs fails; it never waits forever
#   - it runs the play in a subshell, so a `set -e`/`exit` inside it cannot
#     take this runner's own report with it
#
# usage:
#   rhx play.run --list
#   rhx play.run --play prove.nvim-fetches-no-unpinned-plugin
#   rhx play.run --play prove.git-alias-seam --within 600
#   rhx play.run --all
#   rhx play.run --all --family prove.grove-backup
#
# options:
#   --play SLUG    the play to run. the `.play.sh` suffix is optional
#   --list         name every play this box can run, then exit
#   --all          run every play --list names, one verdict line each; each
#                  play's full output lands in a log dir the summary names
#   --family PRE   with --all: only the plays whose slug starts with PRE. a
#                  prefix that matches no play halts, never a vacuous pass
#   --within SECS  bound per play, in seconds (default 900)
#   --resnap       rewrite the play's `.snap` baselines (exports GROVE_RESNAP=1);
#                  a play with no baseline ignores it. review the diff before a commit
#   --skill NAME   absorbed + ignored — rhachet injects this when invoked as
#                  `rhx play.run …`. same for --repo / --role
#   -h, --help     show this header
#
# exit:
#   0 = the play passed (--all: every play passed)
#   1 = the play failed, or malfunctioned (--all: at least one did)
#   2 = a constraint: bad args, no such play, a forbidden verb, or a timeout
#       (--all: none failed, and at least one declined or timed out)
######################################################################

set -uo pipefail

######################################################################
# 🛑 the checkout is derived from THIS FILE, never from the cwd
#    `rhx` guarantees no cwd, and `dox.verify` measured what that costs: three
#    runs of one command reported three different subjects, each with a ✔
######################################################################
SELF_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
ROOT="$(git -C "$SELF_DIR" rev-parse --show-toplevel 2>/dev/null || true)"
PLAYDIR="$ROOT/.play/permanent"

# .what = refuse a call the caller must fix: the error at the root, its next step as its one branch
refuse() { echo "✋ ConstraintError: $1" >&2; echo "   └─ $2" >&2; exit 2; }

PLAY=""
WITHIN=900
LIST=0
ALL=0
FAMILY=""

while [[ $# -gt 0 ]]; do
  case "$1" in
    --skill|--repo|--role)
      # absorb rhachet's injected pair; guard the value shift so a bare
      # `--skill` at the end cannot eat the next real flag
      shift; [[ $# -gt 0 ]] && shift ;;
    --play)
      shift
      [[ $# -gt 0 ]] || { refuse "--play needs a value" "read what exists: rhx play.run --list"; }
      PLAY="$1"; shift ;;
    --within)
      shift
      [[ $# -gt 0 ]] || { refuse "--within needs a value" "e.g.: --within 900 (seconds per play; the default)"; }
      WITHIN="$1"; shift ;;
    --family)
      shift
      [[ $# -gt 0 && -n "$1" && "$1" != --* ]] || { refuse "--family needs a slug prefix" "e.g.: --family prove.grove-backup"; }
      FAMILY="$1"; shift ;;
    --list) LIST=1; shift ;;
    --all)  ALL=1; shift ;;
    --resnap) export GROVE_RESNAP=1; shift ;;
    -h|--help)
      sed -n '/^# usage:/,/^#####/p' "${BASH_SOURCE[0]}" | sed 's/^# \{0,1\}//;$d'
      exit 0 ;;
    # ⚠️ an unknown flag HALTS. a swallowed narrowing flag returns a verdict
    #    about a subject the caller never named
    *)
      refuse "unknown flag: $1" "valid: --play <slug>  --list  --all [--family <prefix>]  --within <secs>  --resnap  --help" ;;
  esac
done

# --family with no suite to narrow names a subject the caller never ran
[[ -z "$FAMILY" || "$ALL" -eq 1 ]] || refuse "--family narrows --all" "add --all, or name one play with --play"

if [[ -z "$ROOT" || ! -d "$PLAYDIR" ]]; then
  refuse "no tracked play dir at ${PLAYDIR:-<no checkout>}" "an empty set would report as a pass, so this halts instead"
fi

######################################################################
# --list. the DIR is the inventory, so this reads it rather than a list
######################################################################
if [[ "$LIST" -eq 1 ]]; then
  echo "🎭 play.run --list"
  echo "   ├─ $PLAYDIR"
  echo "   └─ store: git ls-files (the INDEX, not the disk)"
  n=0
  # ⚠️ the INDEX, to match what --play will accept. a disk glob here would
  #    ADVERTISE a play the runner then refuses — and worse, would print a
  #    grove-authored file beside the repo's own, which is how a human is
  #    invited to run it
  while IFS= read -r f; do
    [[ -n "$f" ]] || continue
    printf '      %s\n' "$(basename "$f" .play.sh)"
    n=$(( n + 1 ))
  done < <(git -C "$ROOT" ls-files -- '.play/permanent/*.play.sh' 2>/dev/null)
  [[ "$n" -gt 0 ]] || echo "      (none)"
  echo ""
  echo "   $n play(s)"

  # ⚠️ an UNTRACKED play in that dir is absent from the list above, and silence
  #    about it is the failhide: it is either work in progress, or a file
  #    something else put there. say how many, and never which — a name printed
  #    here is the invitation this check exists to withhold
  u=0
  for f in "$PLAYDIR"/*.play.sh; do
    [[ -e "$f" ]] || continue
    git -C "$ROOT" ls-files --error-unmatch -- "$f" >/dev/null 2>&1 || u=$(( u + 1 ))
  done
  if [[ "$u" -gt 0 ]]; then
    echo "   ⚠️ and $u untracked .play.sh file(s) sit in that dir, unlisted" >&2
    echo "      ⇒ this runner refuses each of them. if one is yours, git add it;" >&2
    echo "        if it is not, read it — a pulled tree can write here" >&2
    echo "      read them:  git -C $ROOT status --short .play/permanent" >&2
    exit 2
  fi
  exit 0
fi

######################################################################
# --all. the suite, one verdict per play
#
# ⚠️ .why each play goes back through THIS runner, by slug
#      the index check and the verb check are this file's contract. a loop that
#      ran `bash <file>` would skip both, so it calls `--play` and inherits them
#
# ⚠️ .why a declined play is never folded into "passed"
#      a decline proved no claim. three counts, never two
######################################################################
if [[ "$ALL" -eq 1 ]]; then
  [[ -z "$PLAY" ]] || refuse "--all and --play name two subjects" "pick one: rhx play.run --all, or rhx play.run --play <name>"
  # a family that matches no play ran no claim; zero of zero must never read as every play passed,
  #   so the refusal comes BEFORE any header or log dir: a run that runs none leaves no trace
  matched=0
  while IFS= read -r f; do
    [[ -n "$f" ]] || continue
    slug="$(basename "$f" .play.sh)"
    [[ -z "$FAMILY" || "$slug" == "$FAMILY"* ]] && matched=$(( matched + 1 ))
  done < <(git -C "$ROOT" ls-files -- '.play/permanent/*.play.sh' 2>/dev/null)
  if [[ "$matched" -eq 0 ]]; then
    [[ -z "$FAMILY" ]] || refuse "no tracked play starts with '$FAMILY'" "read what exists: rhx play.run --list"
    refuse "no play is tracked in this index" "read what exists: rhx play.run --list"
  fi
  # the suite's logs land in the checkout's gitignored `.log/`, where a ship report reads the
  #   full-suite verdict — never a random /tmp dir no reader knows to look in
  logdir="$ROOT/.log/role=mechanic/skill=play.run/what=all/$(date -u +%Y-%m-%dT%H-%M-%SZ).pid$$"
  mkdir -p "$logdir" || { echo "   💥 MalfunctionError: could not create the log dir $logdir" >&2; exit 1; }
  summary="$logdir/summary.log"
  # every verdict line goes to stdout and to the summary, so the log holds what the human saw
  say() { echo "$1"; echo "$1" >> "$summary"; }
  say "🎭 play.run --all${FAMILY:+ --family $FAMILY} --within $WITHIN"
  say "   ├─ logs: ${logdir#"$ROOT"/}"
  say "   └─ verdicts"
  passed=0; declined=0; failed=0
  while IFS= read -r f; do
    [[ -n "$f" ]] || continue
    slug="$(basename "$f" .play.sh)"
    [[ -z "$FAMILY" || "$slug" == "$FAMILY"* ]] || continue
    prc=0
    # 🛑 `</dev/null` is load-bear: the loop reads its list on THIS stdin, so a play that
    #    inherits it and reads stdin (a stub ssh, a `cat`, a `read`) swallows every slug
    #    still queued. the suite then ends early on a short count, every verdict green,
    #    and the swallowed names land in that play's output as if they were its own.
    #    📜 measured 2026-11-21: two `--all` runs each stopped after 21 of 73 plays
    bash "${BASH_SOURCE[0]}" --play "$slug" --within "$WITHIN" > "$logdir/$slug.log" 2>&1 </dev/null || prc=$?
    case "$prc" in
      0) passed=$(( passed + 1 ));     say "      ├─ ✔ $slug" ;;
      2) declined=$(( declined + 1 )); say "      ├─ 🌙 $slug — declined or timed out" ;;
      *) failed=$(( failed + 1 ));     say "      ├─ 💥 $slug — failed (exit $prc)" ;;
    esac
  done < <(git -C "$ROOT" ls-files -- '.play/permanent/*.play.sh' 2>/dev/null)
  say "      └─ $passed passed · $declined declined · $failed failed"
  echo ""
  [[ "$failed" -gt 0 ]] && { echo "   💥 MalfunctionError: $failed play(s) failed — read each log under ${logdir#"$ROOT"/}" >&2; exit 1; }
  [[ "$declined" -gt 0 ]] && { echo "   🌙 $declined play(s) declined or timed out, so proved no claim — read each log under ${logdir#"$ROOT"/}" >&2; exit 2; }
  echo "🌲 every play passed"
  exit 0
fi

[[ -n "$PLAY" ]] || refuse "name a play" "rhx play.run --play <slug>   (or --list, or --all)"

######################################################################
# 🛑 the slug may not escape the tracked play dir
#
# ⚠️ a `/` in the slug is refused OUTRIGHT rather than stripped. to sanitize is
#    to guess what the caller meant; to refuse is to make them say it. and a
#    stripped `../` is the classic way a guard reads as present and is absent
######################################################################
case "$PLAY" in
  */*|..*|-*)
    echo "✋ ConstraintError: a play is named by SLUG, never by path: '$PLAY'" >&2
    echo "   ├─ every play lives in $PLAYDIR, so a path adds no reach and" >&2
    echo "   │  would let this runner become a general shell" >&2
    echo "   └─ read what exists: rhx play.run --list" >&2
    exit 2 ;;
esac

PLAY="${PLAY%.play.sh}"
PLAY="${PLAY%.sh}"
TARGET="$PLAYDIR/$PLAY.play.sh"

if [[ ! -r "$TARGET" ]]; then
  echo "✋ ConstraintError: no play named '$PLAY'" >&2
  echo "   ├─ looked for: $TARGET" >&2
  echo "   └─ read what exists: rhx play.run --list" >&2
  exit 2
fi

######################################################################
# 🛑 the INDEX decides, never the disk
#
# 📜 measured 2026-09-03, redteam round 23. this file's `guarantee:` block said
#   the play must be TRACKED, and no line here asked git a question — the word
#   appeared three times and was measured zero times. the runner executed DISK
#   bytes while its contract named INDEX bytes
#   (`gotcha.a-check-that-cries-wolf-gets-silenced`, q13: which STORE did this
#   consult, and does the subject have more than one?).
#
# ⚠️ .why the gap is reachable, and not theoretical
#   `.play/temporary` is in `GROVE_BOUNDARY_EXCLUDES`. `.play/permanent` is NOT.
#   so on this repo's own documented round trip — push a tree to a grove, work
#   there, `git.grove.pull` it back — a grove-authored `.play/permanent/*.play.sh`
#   lands in the checkout, prints in `--list` beside the real plays, and runs as
#   the human's uid on the box that holds the keyrack.
#
# 🛑 .the residue, stated rather than hidden — this closes HALF
#   `--error-unmatch` answers *is this PATH in the index*. it never answers
#   *does the index hold what is on DISK*. so a MODIFIED tracked play still
#   runs. the honest claim after this check is "the runner executes only paths
#   this repo publishes", never "only bytes this repo published". the tractable
#   home for the second half is a commit-time gate, not a sweep
#   (`inventory.security-checks.md` reaches the same conclusion).
#
# ⚠️ .and it reddens on a play not yet added, which is the safe direction — so
#   the refusal must NAME the `git add`, or it becomes a false ✋ that gets
#   silenced (`gotcha.a-check-that-cries-wolf-gets-silenced`, m.13)
######################################################################
if ! git -C "$ROOT" ls-files --error-unmatch -- "$TARGET" >/dev/null 2>&1; then
  echo "✋ ConstraintError: '$PLAY' is on disk and NOT in this repo's index" >&2
  echo "   ├─ this runner executes only what the repo PUBLISHES, because a pulled tree can place a file here" >&2
  echo "   │  (.play/permanent is not in GROVE_BOUNDARY_EXCLUDES, and .play/temporary is)" >&2
  echo "   ├─ if you just wrote it, that is this check at work: git add .play/permanent/$PLAY.play.sh" >&2
  echo "   └─ if you did NOT write it, read it before you do aught else" >&2
  exit 2
fi

######################################################################
# 🛑 the VERB is the contract. a play may READ, or it may PROVE
######################################################################
case "$PLAY" in
  prove.*|verify.*|diagnose.*|await.*|hibernate.*) : ;;
  repair.*)
    echo "✋ ConstraintError: '$PLAY' is a repair play, and this repo has no such verb" >&2
    echo "   ├─ a play that moves a box FORWARD toward the declared condition is a BUNDLE (rule.forbid.repair-plays)" >&2
    echo "   └─ fix: rhx grove.provision --what <slug> --mode apply" >&2
    exit 2 ;;
  *)
    echo "✋ ConstraintError: '$PLAY' does not name a verb this runner drives" >&2
    echo "   ├─ allowed: prove.* verify.* diagnose.* await.* hibernate.*" >&2
    echo "   └─ the verb says what the play may do to the box, so an unnamed one carries no such promise" >&2
    exit 2 ;;
esac

######################################################################
# drive it
#
# ⚠️ .why `timeout -k` and not `timeout` alone
#      `timeout` sends TERM, and a play blocked on a wedged child may not act
#      on one. the kill-after is what makes the bound real.
#
# ⚠️ .why `bash` and not `source`
#      a play is a program with its own `set -e` and its own `exit`. sourced,
#      its `exit` would end THIS runner before it could report a verdict
######################################################################
echo "🎭 play.run --play $PLAY --within $WITHIN"
echo "   └─ $TARGET"
echo ""

rc=0
timeout -k 15 "$WITHIN" bash "$TARGET" || rc=$?

echo ""
if [[ "$rc" -eq 0 ]]; then
  echo "🌲 $PLAY ✔"
elif [[ "$rc" -eq 124 || "$rc" -eq 137 ]]; then
  echo "✋ ConstraintError: $PLAY did not finish within ${WITHIN}s, so it proved no claim" >&2
  echo "   ├─ a bound that elapses is not a verdict about the subject" >&2
  echo "   └─ read it wider: rhx play.run --play $PLAY --within 3600" >&2
  exit 2
elif [[ "$rc" -eq 2 ]]; then
  refuse "$PLAY declined — its subject is absent, so it proved no claim" "a play declines when what it reads is absent; read its output above"
else
  echo "   💥 MalfunctionError: $PLAY failed (exit $rc)" >&2
  exit 1
fi
