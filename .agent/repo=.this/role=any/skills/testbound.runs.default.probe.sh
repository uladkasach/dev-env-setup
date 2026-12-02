#!/usr/bin/env bash
######################################################################
# .what = start one crew suite on jest's default worker count, then read it
#         with testbound.runs.watch: its worker count and its cpu share
#
# .why  = the bound's promise is about a suite that names no worker count: jest
#         sizes its pool from the cores it sees. crews mostly name maxWorkers, so
#         the read waits on luck unless a run is started on purpose
#
# usage:
#   rhx testbound.runs.default.probe --dir ~/git/<org>/<repo>
#   rhx testbound.runs.default.probe --dir <repo> --config jest.unit.config.ts
#
# .how
#   - the config: --config, else jest.unit.config.{ts,js}, else jest.config.{ts,js}
#   - refuses a config, or a dir, that names maxWorkers: that is not jest's default
#   - starts the repo's own jest from a fresh zsh (so ~/.zshenv names the preload),
#     with `--ci` (no snapshot is written into the checkout) and `--forceExit`
#   - watches only a run whose cwd is that dir (`testbound.runs.watch --cwd`)
#
# guarantee:
#   - writes no file in the checkout; the suite's log lives in a temp dir, removed on exit
#   - the suite is bounded at 20m; the watch at 60s for the run to start
#   - exit 0 = the run was watched to its end; 1 = the run never entered test.slice,
#     or the watch faulted; 2 = bad args, no jest in the repo, or a named maxWorkers
######################################################################
set -uo pipefail

DIR=""
CONFIG=""
while [[ $# -gt 0 ]]; do
  case "$1" in
    --dir) DIR="$2"; shift 2 ;;
    --config) CONFIG="$2"; shift 2 ;;
    --skill|--repo|--role) shift 2 ;;   # rhx passes these into every skill it runs
    # the header block alone: from the first rule line to the second
    -h|--help) awk '/^#{10,}/ { n++; next } n == 1 { sub(/^# ?/, ""); print } n >= 2 { exit }' "$0"; exit 0 ;;
    *) echo "✋ ConstraintError: unknown arg: $1" >&2
       echo "   fix: rhx testbound.runs.default.probe --help" >&2; exit 2 ;;
  esac
done

# .what = the first config this repo declares, by jest's own order of names; named args: dir=
get_one_default_config_file() {
  local dir="${1#dir=}" name
  for name in jest.unit.config.ts jest.unit.config.js jest.config.ts jest.config.js; do
    [[ -f "$dir/$name" ]] && { echo "$name"; return 0; }
  done
}

if [[ -z "$DIR" || ! -d "$DIR" ]]; then
  echo "✋ ConstraintError: --dir must name a repo checkout (got '${DIR:-none}')" >&2
  echo "   fix: rhx testbound.runs.default.probe --dir ~/git/<org>/<repo>" >&2
  exit 2
fi
DIR="$(realpath -- "$DIR")"
JEST="$DIR/node_modules/.bin/jest"
if [[ ! -x "$JEST" ]]; then
  echo "✋ ConstraintError: $DIR has no jest installed (no node_modules/.bin/jest)" >&2
  echo "   ⇒ the probe runs the repo's own jest; it installs naught into a crew's checkout" >&2
  echo "   fix: pick a repo whose dependencies are installed" >&2
  exit 2
fi
[[ -z "$CONFIG" ]] && CONFIG="$(get_one_default_config_file dir="$DIR")"
if [[ -z "$CONFIG" || ! -f "$DIR/$CONFIG" ]]; then
  echo "✋ ConstraintError: no jest config found in $DIR (looked for jest.unit.config.*, jest.config.*)" >&2
  echo "   fix: name it — rhx testbound.runs.default.probe --dir $DIR --config <file>" >&2
  exit 2
fi
if grep -q 'maxWorkers' "$DIR/$CONFIG"; then
  echo "✋ ConstraintError: $CONFIG names maxWorkers, so its run is not on jest's default count" >&2
  echo "   fix: pick a config, or a repo, that names no maxWorkers" >&2
  exit 2
fi

SKILLS="$(dirname "${BASH_SOURCE[0]}")"
LOG_DIR="$(mktemp -d)"
trap 'rm -rf "$LOG_DIR"' EXIT

echo "🔭 testbound.runs.default.probe"
echo "   ├─ repo: ${DIR/#$HOME/~}"
echo "   ├─ config: $CONFIG (names no maxWorkers)"

# start the suite from a fresh zsh: ~/.zshenv names the preload. a marker or an
#   older NODE_OPTIONS from this shell would make the run read as bound already
env -u NODE_OPTIONS -u GROVE_TESTBOUND_SLOT \
  timeout -k 5 1200 zsh -c 'cd "$1" && exec node_modules/.bin/jest -c "$2" --ci --forceExit' _ "$DIR" "$CONFIG" \
  < /dev/null > "$LOG_DIR/suite.log" 2>&1 &
SUITE_PID=$!

# read it, by its cwd, from its start to its end
WATCH="$(bash "$SKILLS/testbound.runs.watch.sh" --within 60 --cwd "$DIR" 2>&1)"; WATCH_RC=$?
wait "$SUITE_PID"; SUITE_RC=$?

echo "   ├─ the watch"
sed -n '/^   ├─ run:/,$p' <<< "$WATCH" | sed 's/^   /   │  /; s/│  └─/│  └─/'
echo "   │"
echo "   └─ the suite: rc $SUITE_RC · $(grep -aE '^Tests:' "$LOG_DIR/suite.log" | tail -n 1 | sed 's/\x1b\[[0-9;]*m//g' || echo 'no Tests line')"

if [[ "$WATCH_RC" -ne 0 ]]; then
  echo "💥 MalfunctionError: the watch did not read the run (rc $WATCH_RC)" >&2
  echo "   ⇒ the run never entered test.slice, or ended before the watch saw it" >&2
  echo "   it said: $(tail -n 3 <<< "$WATCH")" >&2
  exit 1
fi
exit 0
