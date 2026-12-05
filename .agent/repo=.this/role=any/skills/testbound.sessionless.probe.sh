#!/usr/bin/env bash
######################################################################
# .what = run one jest over a real ssh, from a shell with no
#         XDG_RUNTIME_DIR, and say where the run landed
#
# .why  = the sessionless fire: a suite a director ran over ssh, from a
#         shell with no login session, was turned away before jest. the
#         fixture clamps prove the preload's fix; this is the live read on
#         the box itself — the same door the fire came through
#
# usage:
#   rhx testbound.sessionless.probe                 # ssh to this box
#   rhx testbound.sessionless.probe --host <host>   # ssh to another box
#   rhx testbound.sessionless.probe --here          # this shell IS the ssh shell
#
#   --here is for a seat whose key reaches the box when this one's does not:
#     ssh <box> 'cd <checkout> && rhx testbound.sessionless.probe --here'
#   it refuses a shell with no sshd among its ancestors. SSH_CONNECTION is no proof:
#   tmux and a long-lived seat carry it on long after their ssh is gone. the report
#   prints the process line up to the sshd and its hop count. the address in
#   SSH_CONNECTION is never printed, only whether it is set
#
# .how
#   - one `ssh -o BatchMode=yes <host>` (or, with --here, the ssh that ran this);
#     its shell is the seat's login shell
#   - inside it, the shell says whether the ssh brought an XDG_RUNTIME_DIR and
#     a login session id, then drops XDG_RUNTIME_DIR and DBUS_SESSION_BUS_ADDRESS,
#     so the run meets the fire's exact env whether or not pam gave it one
#   - a fresh zsh starts a fixture jest (`node_modules/jest/bin/jest.js`), which
#     reports its own cgroup, cpus, and availableParallelism, then exits
#   - the fixture dir lives under a mktemp dir and is removed on exit
#
# guarantee:
#   - signals no process, stops no unit; the run's own scope frees on its exit
#   - every ssh is bounded: ConnectTimeout 10s, the whole run 120s
#   - exit 0 = jest started in test.slice; 1 = jest started outside it, or did
#     not report, or ssh failed; 2 = bad args, no ssh key reaches the host, or
#     --here in a shell no ssh started
######################################################################
set -uo pipefail

HOST="localhost"
HERE=""
while [[ $# -gt 0 ]]; do
  case "$1" in
    # a valued flag with no value stops here, named, never a bare unbound-variable exit
    --host) [[ $# -ge 2 ]] || { echo "✋ ConstraintError: --host needs a value" >&2
              echo "   fix: rhx testbound.sessionless.probe --host <ssh-target>" >&2; exit 2; }
            HOST="$2"; shift 2 ;;
    --here) HERE="yes"; shift ;;
    --skill|--repo|--role) shift "$(( $# >= 2 ? 2 : 1 ))" ;;   # rhx passes these into every skill it runs
    # the header block alone: from the first rule line to the second
    --) shift ;;
    -h|--help) awk '/^#{10,}/ { n++; next } n == 1 { sub(/^# ?/, ""); print } n >= 2 { exit }' "${BASH_SOURCE[0]}"; exit 0 ;;
    *) echo "✋ ConstraintError: unknown argument '$1'" >&2
       echo "   see: rhx testbound.sessionless.probe --help" >&2; exit 2 ;;
  esac
done

# .what = is an sshd an ancestor of this process? SSH_CONNECTION is no proof: tmux
#         and a long-lived seat carry it on long after their ssh is gone
is_under_sshd() {
  local pid=$$ comm
  while [[ "$pid" -gt 1 ]]; do
    comm="$(cat "/proc/$pid/comm" 2>/dev/null)"
    [[ "$comm" == sshd || "$comm" == sshd-* ]] && return 0
    pid="$(awk '/^PPid:/ { print $2 }' "/proc/$pid/status" 2>/dev/null)"; pid="${pid:-1}"
  done
  return 1
}

# --here: this shell must descend from an sshd, or the read proves naught about ssh
if [[ -n "$HERE" ]] && ! is_under_sshd; then
  echo "✋ ConstraintError: --here runs in a shell no sshd started" >&2
  echo "   ⇒ the probe reads the ssh door; a seat with a stale SSH_CONNECTION is not that door" >&2
  echo "   fix: ssh <box> 'cd <checkout> && rhx testbound.sessionless.probe --here'" >&2
  exit 2
fi

# can a key reach the host at all? a prompt would hang a duct, so BatchMode refuses it
if [[ -z "$HERE" ]] && ! timeout -k 2 20 ssh -n -o BatchMode=yes -o ConnectTimeout=10 "$HOST" true < /dev/null 2>/dev/null; then
  echo "✋ ConstraintError: no ssh key of this seat reaches $HOST without a prompt" >&2
  echo "   ⇒ the probe must ride a real ssh, so it does not run here" >&2
  echo "   read why: ssh -o BatchMode=yes $HOST true" >&2
  echo "   fix: load a key that $HOST accepts (rhx ssh.agent.set), then probe again" >&2
  exit 2
fi

# the remote half: read the ssh shell's env, drop the session vars, run the fixture jest
# shellcheck disable=SC2016
REMOTE='
set -u
# the process line from this shell up to the first sshd: an env var can be inherited
#   through a long-lived seat, so the hops are what say how near the ssh is
pid=$$; hops=0; line=""
while [ "$pid" -gt 1 ]; do
  comm="$(cat "/proc/$pid/comm" 2>/dev/null)"
  line="$line ← $comm"
  [ "$comm" = "sshd" ] || [ "${comm#sshd-}" != "$comm" ] && break
  pid="$(awk "/^PPid:/ { print \$2 }" "/proc/$pid/status" 2>/dev/null)"; pid="${pid:-1}"
  hops=$((hops + 1))
done
[ "$pid" -gt 1 ] && echo "SSHD_HOPS	$hops" || echo "SSHD_HOPS	"
echo "SSHD_LINE	${line# ← }"
echo "SSH_CONN	${SSH_CONNECTION:+set}"
echo "SSH_XDG	${XDG_RUNTIME_DIR:-}"
echo "SSH_SESSION	${XDG_SESSION_ID:-}"
FIX="$(mktemp -d)"
trap "rm -rf \"$FIX\"" EXIT
mkdir -p "$FIX/node_modules/jest/bin" "$FIX/src"
printf "{ \"name\": \"testbound-sessionless-probe\", \"private\": true }\n" > "$FIX/package.json"
printf "test(\"probe\", () => {});\n" > "$FIX/src/probe.test.js"
cat > "$FIX/node_modules/jest/bin/jest.js" <<"JS"
#!/usr/bin/env node
const fs = require("fs");
const os = require("os");
const status = fs.readFileSync("/proc/self/status", "utf8");
process.stdout.write("REPORT\t" + JSON.stringify({
  cgroup: fs.readFileSync("/proc/self/cgroup", "utf8").trim(),
  cpus: /Cpus_allowed_list:\s*(\S+)/.exec(status)[1],
  parallelism: os.availableParallelism ? os.availableParallelism() : os.cpus().length,
  slot: process.env.GROVE_TESTBOUND_SLOT || "",
  preload: (process.env.NODE_OPTIONS || "").includes("testbound.preload") ? "yes" : "no",
}) + "\n");
JS
chmod 755 "$FIX/node_modules/jest/bin/jest.js"
cd "$FIX" && env -u XDG_RUNTIME_DIR -u DBUS_SESSION_BUS_ADDRESS zsh -c "node node_modules/jest/bin/jest.js" 2>&1
echo "RC	$?"
'

# .what = run the remote half: in this shell with --here, else over one ssh; a bound on the whole run
run_remote_half() {
  [[ -n "$HERE" ]] && { timeout -k 2 120 bash -s <<< "$REMOTE" 2>&1; return; }
  timeout -k 2 120 ssh -o BatchMode=yes -o ConnectTimeout=10 "$HOST" bash -s <<< "$REMOTE" 2>&1
}
VIA="ssh to $HOST"; [[ -n "$HERE" ]] && VIA="this shell, which an ssh started"

if ! OUT="$(run_remote_half)"; then
  echo "💥 MalfunctionError: the run via $VIA failed or ran past 120s" >&2
  echo "   ⇒ no jest report came back, so no verdict is read" >&2
  echo "   ⇒ the run said" >&2
  tail -n 5 <<< "$OUT" | awk '{ print "      " $0 }' >&2
  echo "   read why: ssh -o BatchMode=yes -o ServerAliveInterval=5 $HOST 'sleep 120 && echo the session stayed up'" >&2
  echo "   fix: probe again once the ssh stays up for a whole run" >&2
  exit 1
fi

# .what = a hop count to the first sshd ancestor, as prose; named args: hops=<n|empty>
as_sshd_hops_said() {
  local hops="${1#hops=}"
  [[ -z "$hops" || "$hops" == none ]] && { echo "no sshd ancestor"; return 0; }
  [[ "$hops" == 1 ]] && { echo "sshd ancestor 1 hop up"; return 0; }
  echo "sshd ancestor $hops hops up"
}

# .what = one tagged line of the remote output; named args: tag=
get_one_tagged() { awk -F'\t' -v t="${1#tag=}" '$1 == t { print $2; exit }' <<< "$OUT"; }
# .what = one key of the fixture's json report; named args: key=
get_one_report_value() {
  local report key="${1#key=}"
  report="$(get_one_tagged tag=REPORT)"
  node -e 'const r = JSON.parse(process.argv[1]); process.stdout.write(String(r[process.argv[2]] ?? ""))' "$report" "$key" 2>/dev/null
}
# .what = the scope name in a cgroup line, as `test-slot0.scope`; named args: cgroup=
as_scope_name() { awk -F/ '{ print $NF }' <<< "${1#cgroup=}"; }

SSH_CONN="$(get_one_tagged tag=SSH_CONN)"
SSHD_HOPS="$(get_one_tagged tag=SSHD_HOPS)"
SSHD_LINE="$(get_one_tagged tag=SSHD_LINE)"
SSH_XDG="$(get_one_tagged tag=SSH_XDG)"
SSH_SESSION="$(get_one_tagged tag=SSH_SESSION)"
RC="$(get_one_tagged tag=RC)"
CGROUP="$(get_one_report_value key=cgroup)"
CPUS="$(get_one_report_value key=cpus)"
PAR="$(get_one_report_value key=parallelism)"
PRELOAD="$(get_one_report_value key=preload)"

echo "🐢 lets probe the ssh door..."
echo ""
echo "🐚 testbound.sessionless.probe — via $VIA"
echo "   ├─ the ssh shell"
echo "   │  ├─ SSH_CONNECTION: ${SSH_CONN:-(none)}"
echo "   │  ├─ $(as_sshd_hops_said hops="$SSHD_HOPS")"
echo "   │  ├─ process line: ${SSHD_LINE}"
echo "   │  ├─ XDG_RUNTIME_DIR as ssh gave it: ${SSH_XDG:-(none)}"
echo "   │  ├─ login session id: ${SSH_SESSION:-(none)}"
echo "   │  └─ the run's env: XDG_RUNTIME_DIR and DBUS_SESSION_BUS_ADDRESS dropped"
if [[ -z "$CGROUP" ]]; then
  echo "   └─ 💥 MalfunctionError: jest did not report (rc ${RC:-?})"
  # the tagged lines are already above; the rest is the run's own words, one per line
  echo "      ⇒ the run said"
  grep -v -e '^SSH_' -e '^SSHD_' -e '^RC' <<< "$OUT" | tail -n 5 | awk '{ print "         " $0 }'
  echo "      read why: ssh $HOST 'command -v node'"
  echo "      fix: if node is absent there, rhx grove.provision --what 5.1.node --mode apply on that box; then probe again"
  exit 1
fi
echo "   ├─ the jest run"
echo "   │  ├─ preload named in NODE_OPTIONS: $PRELOAD"
echo "   │  ├─ scope: $(as_scope_name cgroup="$CGROUP")"
echo "   │  ├─ cgroup: $CGROUP"
echo "   │  ├─ cores: $CPUS · jest reads ${PAR:-?}, so $(( ${PAR:-2} > 1 ? ${PAR:-2} - 1 : 1 )) workers"
echo "   │  └─ rc: ${RC:-?}"
if [[ "$CGROUP" == */test.slice/* ]]; then
  echo "   └─ ✔ jest started in test.slice"
  exit 0
fi
echo "   └─ 💥 MalfunctionError: jest started outside test.slice"
echo "      ⇒ the session-less run is unbound: its shell did not load the bind"
echo "      read why: rhx testbound.get"
echo "      fix: rhx grove.provision --what 1.6.8.testbound --mode apply, then probe again from a fresh ssh"
exit 1
