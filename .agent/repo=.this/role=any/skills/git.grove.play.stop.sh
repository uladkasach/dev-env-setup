#!/usr/bin/env bash
######################################################################
# .what = stop a play that runs on a grove: the play, and every process
#         under it, then remove the scratch dirs the play names
#
# .why  a duct IS tmux, so a play holds its pane, and a send down that pane
#       lands in the play's stdin rather than stop it. a bound from outside —
#       a disk gate, a crew that must stay live — needs the play gone NOW,
#       and the stop must reach the children too: a play's work runs in its
#       children (a restore's gzip), and a TERM to the play alone orphans them
#
# usage:
#   rhx git.grove.play.stop <grove> --play <name>      # or --grove <grove>, as git.grove.play.await takes it
#   rhx git.grove.play.stop <grove> --play <name> --scratch '.local/state/<prefix>.*'
#
# guarantee:
#   - asks over its own ssh, around the pane (as git.grove.play.await does)
#   - scoped to the ssh user's own processes; the pattern names the play FILE
#   - TERM to the play and each descendant, KILL to any left after 5s
#   - --scratch globs are relative to $HOME and must sit under .local/state/
#   - reports the processes stopped, the scratch removed, and the disk after
#   - a pgrep that cannot answer is no "none ran": it exits 1, as await reads it
#   - exit 0 = stopped (or none ran) · 1 = the box or its pgrep did not answer · 2 = bad args
######################################################################
set -uo pipefail

GROVE=""
PLAY=""
SCRATCH=""
while [[ $# -gt 0 ]]; do
  # a value flag with no value refuses: `shift 2` past the last arg shifts naught,
  # so the loop would read the same flag forever
  # a value that starts with `--` is the next flag, never this flag's value
  [[ "$1" =~ ^--(grove|play|scratch|repo|role|skill)$ && ( $# -lt 2 || "${2:-}" == --* ) ]] && {
    echo "✋ ConstraintError: $1 needs a value" >&2
    echo "   └─ fix: rhx git.grove.play.stop <grove> --play <name>" >&2; exit 2; }
  case "$1" in
    --grove)   [[ -z "$GROVE" ]] || { echo "✋ ConstraintError: two groves named: '$GROVE' and '$2'" >&2
                 echo "   └─ fix: name one: rhx git.grove.play.stop <grove> --play <name>" >&2; exit 2; }
               GROVE="$2"; shift 2 ;;
    --play)    PLAY="${2:-}"; shift 2 ;;
    --scratch) SCRATCH="${2:-}"; shift 2 ;;
    --help|-h) sed -n '/^# usage:/,/^######/p' "${BASH_SOURCE[0]}" | sed 's/^# \{0,1\}//;$d'; exit 0 ;;
    --repo|--role|--skill) shift 2 ;;
    -*) echo "✋ ConstraintError: unknown arg '$1'" >&2; echo "   └─ fix: rhx git.grove.play.stop <grove> --play <name>" >&2; exit 2 ;;
    *)  [[ -z "$GROVE" ]] || { echo "✋ ConstraintError: two groves named: '$GROVE' and '$1'" >&2
          echo "   └─ fix: name one: rhx git.grove.play.stop <grove> --play <name>" >&2; exit 2; }
        GROVE="$1"; shift ;;
  esac
done
[[ -n "$GROVE" && -n "$PLAY" ]] || { echo "✋ ConstraintError: a grove and --play are required" >&2
  echo "   └─ fix: rhx git.grove.play.stop <grove> --play <name>" >&2; exit 2; }
[[ "$PLAY" =~ ^[A-Za-z0-9._-]+$ ]] || { echo "✋ ConstraintError: --play takes a play name, got '$PLAY'" >&2
  echo "   └─ fix: name the play alone, letters, digits, . _ - only: --play prove.some-play" >&2; exit 2; }
if [[ -n "$SCRATCH" ]]; then
  # the glob must open with a literal letter, digit, or underscore after the base: a bare base, base/*, and
  #   base/.* would each name every app's dirs, the rack's gitroot too
  [[ "$SCRATCH" == .local/state/* && "$SCRATCH" != *..* && "$SCRATCH" =~ ^\.local/state/[A-Za-z0-9_][A-Za-z0-9._/*-]*$ ]] \
    || { echo "✋ ConstraintError: --scratch must name a glob under .local/state/ that opens with a literal name, got '$SCRATCH'" >&2
         echo "   └─ fix: a glob under it, letters, digits, . _ - / * only, never a bare or opening *: --scratch '.local/state/<prefix>.*'" >&2; exit 2; }
fi
# the box's lines are open branches: the fix line after them is the one that closes
__open_branches() { local line; while IFS= read -r line; do echo "   ├─ $line"; done; }

# the lib brings the checkout's ductwork along: the duct grammar and the escape sink
# shellcheck disable=SC1091
source "$(dirname "${BASH_SOURCE[0]}")/git.grove.operations.sh"
__duct_parse_uri "duct://$GROVE/main/mechanic" || { echo "💥 MalfunctionError: could not parse the duct for $GROVE" >&2; exit 1; }

# the far procedure: base64'd, since ssh hands its argv to a login shell as code
pattern="$(_play_pattern "$PLAY")"
remote="$(cat <<EOF
pat='$pattern'
kids() { local p; for p in "\$@"; do echo "\$p"; kids \$(pgrep -P "\$p"); done; }
roots=\$(pgrep -u "\$(id -u)" -f -- "\$pat"); prc=\$?
# three answers, never two: pgrep 0 = a match, 1 = none; any other code is no answer
case "\$prc" in 0|1) ;; *) echo "pgrep could not answer (rc \$prc)"; exit 3 ;; esac
# paste joins with no blank after the last pid, so the row ends on it
all=\$(kids \$roots | sort -u | paste -sd ' ')
echo "stopped: \${all:-none}"
[ -n "\$all" ] && kill -TERM \$all 2>/dev/null
left=""
for i in 1 2 3 4 5; do left=""; for p in \$all; do kill -0 "\$p" 2>/dev/null && left="\$left \$p"; done; [ -z "\$left" ] && break; sleep 1; done
[ -n "\$left" ] && kill -KILL \$left 2>/dev/null && echo "killed after 5s:\$left"
# a child forked after the snapshot, or a worker that respawned in the grace, is no pid above:
# a fresh scan finds it, and the stop is called done only when a scan finds none
more=""
for i in 1 2 3; do
  more=\$(pgrep -u "\$(id -u)" -f -- "\$pat"); more=\$(kids \$more | sort -u | paste -sd ' ')
  [ -z "\$more" ] && break
  kill -KILL \$more 2>/dev/null; echo "killed on rescan: \$more"; sleep 1
done
more=\$(pgrep -u "\$(id -u)" -f -- "\$pat"); more=\$(kids \$more | sort -u | paste -sd ' ')
[ -n "\$more" ] && { echo "survived: \$more"; exit 4; }
scratch='$SCRATCH'
if [ -n "\$scratch" ]; then for d in "\$HOME"/\$scratch; do [ -e "\$d" ] && rm -rf -- "\$d" && echo "removed: \${d#\$HOME/}"; done; fi
df -h --output=pcent,avail "\$HOME" | tail -n 1 | sed 's/^/disk after: /'
EOF
)"
b64="$(printf '%s' "$remote" | base64 | tr -d '\n')"

echo "🛑 git.grove.play.stop $GROVE --play $PLAY${SCRATCH:+ --scratch '$SCRATCH'}"
out="$(timeout -k 5 60 ssh -o BatchMode=yes -o ConnectTimeout=10 "$DUCT_HOST" "bash -c \"\$(printf %s '$b64' | base64 -d)\"" </dev/null 2>&1)"; rc=$?
if [[ "$rc" -eq 3 ]]; then
  echo "💥 MalfunctionError: the grove answered, but its pgrep did not, so no play was seen or stopped" >&2
  printf '%s\n' "$out" | __duct_strip_escapes | __open_branches >&2
  echo "   └─ fix: rhx git.grove.play.await $GROVE --play $PLAY, to read what the box shows of it" >&2; exit 1
fi
if [[ "$rc" -eq 4 ]]; then
  echo "💥 MalfunctionError: a process of the play survived the stop, so the play is not stopped" >&2
  printf '%s\n' "$out" | __duct_strip_escapes | __open_branches >&2
  echo "   └─ fix: rhx git.grove.play.await $GROVE --play $PLAY, to see what keeps it, then stop again" >&2; exit 1
fi
[[ "$rc" -eq 0 ]] || { echo "💥 MalfunctionError: the grove was not asked (ssh rc $rc)" >&2
  echo "   └─ fix: rhx git.grove.wake $GROVE --repo .this --role any --mode apply, then rerun" >&2; exit 1; }
# the box's own answer is the tree: every line a middle branch, and the last line closes it
answer_clean="$(printf '%s' "$out" | __duct_strip_escapes)"
# a blank answer must be tested before the split: `printf '%s\n' ""` is one empty line, never zero
if [[ -z "${answer_clean//[[:space:]]/}" ]]; then
  echo "   └─ the grove answered with no line, so the stop is unconfirmed"
  exit 1
fi
mapfile -t answer_lines <<<"$answer_clean"
for i in "${!answer_lines[@]}"; do
  glyph="├─"; [[ "$i" -eq $(( ${#answer_lines[@]} - 1 )) ]] && glyph="└─"
  echo "   $glyph ${answer_lines[$i]}"
done
