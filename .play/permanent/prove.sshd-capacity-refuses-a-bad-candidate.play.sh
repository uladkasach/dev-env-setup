#!/usr/bin/env bash
######################################################################
# .what = drive 2.10.sshd's real upsert and verify against a fixture sshd dir,
#         with the real `sshd -t` and `sshd -T`, and snap every answer a caller meets
#
# .why  = the upsert's safety is its order: a refused candidate never reaches the
#         live dir, and a failed reload restores the prior file. both are the paths
#         a live grove meets least and pays most for, so they are proven here,
#         where a wrong answer costs naught
#
# .the claims, by group
#   upsert, happy:   refused candidate · good candidate · second apply · inactive unit
#   upsert, refused: local tier · camper seat · absent asset · absent sshd · place fails ·
#                    reload fails · rollback fails · failed unit
#   verify:          after apply · absent drop-in · drift · dead declarer · Match override ·
#                    declarer ahead · refused config · unread seat · no old connection ·
#                    ps fails · local tier · absent asset
#   the bite:        the candidate gate cut from the upsert → the bad file reaches the live
#                    dir, so the refused-candidate claim passes only because of that gate
#
# guarantee:
#   - HERMETIC. it writes only inside its own mktemp dir, removed on exit
#   - `sudo`, `systemctl`, and `ps` are stubs; `sshd -t` and `sshd -T` are the real binary
#   - ✋ ConstraintError (exit 2) on a box with no /usr/sbin/sshd: the gate under proof is absent
######################################################################

set -u

HERE="$(cd "$(dirname "${BASH_SOURCE[0]}")/../.." && pwd)"
BUNDLE="$HERE/src/grove.provision/2.shell/2.10.sshd"

[[ -x /usr/sbin/sshd ]] || {
  echo "✋ ConstraintError: /usr/sbin/sshd is absent, so the gate under proof cannot run" >&2
  echo "   fix: run this play on a cloud grove, or: sudo apt-get install openssh-server" >&2
  exit 2
}
[[ -r "$BUNDLE/configure.upsert.sh" ]] || { echo "✋ ConstraintError: the 2.10.sshd bundle is absent from $HERE" >&2; exit 2; }

fixture="$(mktemp -d)" || { echo "💥 MalfunctionError: could not make a temp dir" >&2; exit 1; }
trap 'rm -rf "$fixture"' EXIT

# a fixture sshd dir: one main config, one infra-shaped drop-in, a throwaway host key
mkdir -p "$fixture/ssh/sshd_config.d" "$fixture/bin" "$fixture/tmp" "$fixture/src/grove.provision/2.shell/2.10.sshd"
ssh-keygen -q -t ed25519 -N '' -f "$fixture/ssh/host_key" || { echo "💥 MalfunctionError: ssh-keygen failed" >&2; exit 1; }
printf '%s\n' \
  "Include $fixture/ssh/sshd_config.d/*.conf" \
  "HostKey $fixture/ssh/host_key" \
  "PidFile none" > "$fixture/clean.sshd_config"
printf '%s\n' 'PasswordAuthentication no' 'AllowUsers ground camper' 'Match User camper' '  X11Forwarding no' \
  > "$fixture/clean.infra.conf"

# stubs
#   sudo:      runs its command as this user, drops install's -o/-g (they need root);
#              STUB_SUDO_RC fails every call · STUB_MV_RC fails `mv` · STUB_RESTORE_RC
#              fails the `install` of a rollback copy (prior.conf)
#   systemctl: is-active answers STUB_ACTIVE (default active); reload exits STUB_RELOAD_RC
#   ps:        one old connection, one fresh, and the listener; STUB_PS=none lists the
#              listener alone; STUB_PS_RC fails it
printf '%s\n' '#!/usr/bin/env bash' \
  '[[ "${STUB_SUDO_RC:-0}" -eq 0 ]] || exit "$STUB_SUDO_RC"' \
  '[[ "${1:-}" == "-n" ]] && shift' \
  '[[ "${1:-}" == mv && "${STUB_MV_RC:-0}" -ne 0 ]] && { echo "mv: cannot move: No space left on device" >&2; exit "$STUB_MV_RC"; }' \
  'if [[ "${1:-}" == install ]]; then' \
  '  shift; args=(); while [[ $# -gt 0 ]]; do case "$1" in -o|-g) shift 2 ;; *) args+=("$1"); shift ;; esac; done' \
  '  [[ "${args[*]}" == *prior.conf* && "${STUB_RESTORE_RC:-0}" -ne 0 ]] && { echo "install: cannot create regular file: Read-only file system" >&2; exit "$STUB_RESTORE_RC"; }' \
  '  exec install "${args[@]}"' \
  'fi' \
  'exec "$@"' > "$fixture/bin/sudo"
printf '%s\n' '#!/usr/bin/env bash' \
  '[[ "${1:-}" == is-active ]] && { echo "${STUB_ACTIVE:-active}"; [[ "${STUB_ACTIVE:-active}" == active ]] || exit 3; exit 0; }' \
  '[[ "${1:-}" == reload ]] && { [[ "${STUB_RELOAD_RC:-0}" -eq 0 ]] || echo "Job for ssh.service failed." >&2; exit "${STUB_RELOAD_RC:-0}"; }' \
  'exit 0' > "$fixture/bin/systemctl"
printf '%s\n' '#!/usr/bin/env bash' \
  '[[ "${STUB_PS_RC:-0}" -eq 0 ]] || { echo "ps: cannot read /proc" >&2; exit "$STUB_PS_RC"; }' \
  '[[ "${STUB_PS:-}" == none ]] || echo "999999 sshd: ground [priv]"' \
  '[[ "${STUB_PS:-}" == none ]] || echo "     0 sshd: camper [priv]"' \
  'echo "999999 sshd: /usr/sbin/sshd -D [listener] 0 of 64-128 startups"' > "$fixture/bin/ps"
chmod +x "$fixture/bin/sudo" "$fixture/bin/systemctl" "$fixture/bin/ps"

failed=0
transcript=""
live="$fixture/ssh/sshd_config.d/00-grove-capacity.conf"
infra="$fixture/ssh/sshd_config.d/00-grove.conf"
asset="$fixture/src/grove.provision/2.shell/2.10.sshd/00-grove-capacity.conf"

# .what = put the fixture back to a fresh grove: clean configs, the real asset, no drop-in of ours
reset_fixture() {
  cp "$fixture/clean.sshd_config" "$fixture/ssh/sshd_config"
  cp "$fixture/clean.infra.conf" "$infra"
  rm -f "$live" "$fixture/ssh/sshd_config.d/zz-broken.conf"
  cp "$BUNDLE/00-grove-capacity.conf" "$asset"
  chmod 0600 "$fixture/ssh/host_key"
}

# .what = run one phase in a fresh bash, with the bundle and the runtime it calls
# .why  = STUB_CAN_SUDO and STUB_SEAT stand for the seat; GROVE_ENV_SERVER for the tier
# .how  = `which=upsert|verify` first, then any env assignment, all by name
phase() {
  [[ "${1:-}" == which=* ]] || { echo "   💥 MalfunctionError: phase needs which= first" >&2; return 1; }
  local which="${1#which=}"; shift
  env GROVE_ENV_SERVER="cloud@hetzner.hetzbot" STUB_CAN_SUDO=1 STUB_SEAT=ground "$@" \
    PATH="$fixture/bin:$PATH" TMPDIR="$fixture/tmp" GROVE_SRC="$fixture/src" GROVE_SSHD_DIR="$fixture/ssh" \
    bash -c '
      source "$1/src/bundle.upgrade.sh"
      pkg_can_sudo() { [[ "$STUB_CAN_SUDO" == 1 ]]; }
      grove_env_seat() { printf "%s" "$STUB_SEAT"; }
      source "$2/_.sh"
      source "${UPSERT:-$2/configure.upsert.sh}"
      source "$2/configure.verify.sh"
      "grove_provision_2_10_sshd_configure_$3"
    ' _ "$HERE" "$BUNDLE" "$which" 2>&1
}

# .what = output with every per-run or per-box value replaced by one token
as_snappable() {
  local out="${1//$fixture/<fixture>}"
  out="${out//$(hostname)/<host>}"
  sed -E 's#<fixture>/tmp/tmp\.[A-Za-z0-9]+#<fixture>/tmp/<probe>#g' <<< "$out"
}

# .what = one claim, by name: label · want (exit) · contains (text) · check (a file test) · out · rc
claim() {
  local label="" want="" contains="" check="true" out="" rc="" pair
  for pair in "$@"; do
    case "$pair" in
      label=*) label="${pair#label=}" ;;
      want=*) want="${pair#want=}" ;;
      contains=*) contains="${pair#contains=}" ;;
      check=*) check="${pair#check=}" ;;
      out=*) out="${pair#out=}" ;;
      rc=*) rc="${pair#rc=}" ;;
      *) echo "   💥 MalfunctionError: claim takes no input '${pair%%=*}'" >&2; failed=1; return 1 ;;
    esac
  done
  out="$(as_snappable "$out")"
  transcript+=$'\n'"## $label"$'\n'"rc=$rc"$'\n'"$out"$'\n'
  if [[ "$rc" -eq "$want" && "$out" == *"$contains"* ]] && eval "$check"; then
    echo "   • $label → rc=$rc ✔"
    return 0
  fi
  echo "   💥 MalfunctionError: $label → rc=$rc (want $want); contains '$contains': $([[ "$out" == *"$contains"* ]] && echo yes || echo no); file check: $(eval "$check" && echo yes || echo no)" >&2
  printf '%s\n' "$out" | sed 's/^/      │ /' >&2
  failed=1
}

echo "🌲 prove.sshd-capacity-refuses-a-bad-candidate"

####################################################################
# upsert, happy
####################################################################
reset_fixture
printf '%s\n' 'MaxSessions banana' > "$asset"
out="$(phase which=upsert)" && rc=0 || rc=$?
claim label="refused candidate → no file placed" want=2 contains="sshd refused the candidate" check='[[ ! -e "$live" ]]' out="$out" rc="$rc"

reset_fixture
out="$(phase which=upsert)" && rc=0 || rc=$?
claim label="good candidate → placed + reloaded" want=0 contains="ssh.service reloaded — new connections take MaxSessions 64" check='cmp -s "$asset" "$live"' out="$out" rc="$rc"

out="$(phase which=upsert)" && rc=0 || rc=$?
claim label="second apply → no write" want=0 contains="current — no write, no reload" check='cmp -s "$asset" "$live"' out="$out" rc="$rc"

reset_fixture
out="$(phase which=upsert STUB_ACTIVE=inactive)" && rc=0 || rc=$?
claim label="unit inactive → placed, no reload owed" want=0 contains="ssh.service inactive — its next start loads the new caps" check='cmp -s "$asset" "$live"' out="$out" rc="$rc"

####################################################################
# upsert, refused or declined
####################################################################
reset_fixture
out="$(phase which=upsert GROVE_ENV_SERVER=local@unix)" && rc=0 || rc=$?
claim label="local tier → upsert declines" want=0 contains="🌙 declined — a local@unix grove has no ssh server" check='[[ ! -e "$live" ]]' out="$out" rc="$rc"

out="$(phase which=upsert STUB_CAN_SUDO=0 STUB_SEAT=camper)" && rc=0 || rc=$?
claim label="camper seat → the write declines" want=0 contains="the sshd capacity drop-in" check='[[ ! -e "$live" ]]' out="$out" rc="$rc"

rm -f "$asset"
out="$(phase which=upsert)" && rc=0 || rc=$?
claim label="absent asset → 💥, no file placed" want=1 contains="the capacity asset is absent from this checkout" check='[[ ! -e "$live" ]]' out="$out" rc="$rc"

reset_fixture
out="$(phase which=upsert GROVE_SSHD_BIN="$fixture/bin/no-sshd")" && rc=0 || rc=$?
claim label="absent sshd → ✋, no file placed" want=2 contains="is absent, so no candidate can be tested" check='[[ ! -e "$live" ]]' out="$out" rc="$rc"

out="$(phase which=upsert STUB_MV_RC=1)" && rc=0 || rc=$?
claim label="place fails → 💥 with a fix, no file placed" want=1 contains="fix: read the words above" check='[[ ! -e "$live" && ! -e "${live%/*}/.00-grove-capacity.conf.candidate" ]]' out="$out" rc="$rc"

reset_fixture
printf '%s\n' 'MaxSessions 16' > "$live"
cp "$live" "$fixture/drifted.conf"
out="$(phase which=upsert STUB_RELOAD_RC=1)" && rc=0 || rc=$?
claim label="reload fails → prior file restored" want=1 contains="the prior <fixture>/ssh/sshd_config.d/00-grove-capacity.conf was restored" check='cmp -s "$fixture/drifted.conf" "$live"' out="$out" rc="$rc"

out="$(phase which=upsert STUB_RELOAD_RC=1 STUB_RESTORE_RC=1)" && rc=0 || rc=$?
claim label="reload fails and the rollback fails → 💥 names the hand fix" want=1 contains="the rollback failed too" check='cmp -s "$asset" "$live"' out="$out" rc="$rc"

reset_fixture
out="$(phase which=upsert STUB_ACTIVE=failed)" && rc=0 || rc=$?
claim label="unit failed → 💥, no reload, the file stays" want=1 contains="ssh.service answers 'failed'" check='cmp -s "$asset" "$live"' out="$out" rc="$rc"

####################################################################
# verify
####################################################################
reset_fixture
out="$(phase which=verify)" && rc=0 || rc=$?
claim label="verify, no drop-in → ✋ with the apply" want=1 contains="this grove has no capacity drop-in" out="$out" rc="$rc"

cp "$asset" "$live"
out="$(phase which=verify)" && rc=0 || rc=$?
claim label="verify after apply → effective 64 for each seat" want=0 contains="sshd runs maxsessions 64, maxstartups 64:30:128 for 'camper' ✔" out="$out" rc="$rc"
claim label="verify after apply → counts the one old connection, never the listener" want=0 contains="⚠️ 1 ssh connection(s) predate" out="$out" rc="$rc"

printf '%s\n' 'MaxSessions 16' > "$live"
out="$(phase which=verify)" && rc=0 || rc=$?
claim label="verify on the drift → ✋ names 16 and 64" want=1 contains="drop-in declares MaxSessions 16; this repo declares 64" out="$out" rc="$rc"

# a dead top-level declarer in infra's drop-in (it sorts after ours) — warn, never fail
cp "$asset" "$live"
printf '%s\n' 'MaxSessions 10' | cat - "$fixture/clean.infra.conf" > "$infra"
out="$(phase which=verify)" && rc=0 || rc=$?
claim label="dead declarer behind ours → ⚠️ names its owner, exit 0" want=0 contains="genHetznerGroveBootstrapShell.ts" out="$out" rc="$rc"

# the same line inside infra's `Match User camper` block — a Match in a LATER file
#   overrides ours for its user, so first-read is no defense; only the per-seat read sees it
cp "$fixture/clean.infra.conf" "$infra"
printf '%s\n' '  MaxSessions 10' >> "$infra"
out="$(phase which=verify)" && rc=0 || rc=$?
claim label="declarer in a later Match block → ✋ for that seat alone" want=1 contains="sshd runs maxsessions 10, maxstartups 64:30:128 for 'camper'" \
  check='[[ "$out" == *"maxsessions 64, maxstartups 64:30:128 for '"'"'ground'"'"' ✔"* ]]' out="$out" rc="$rc"
cp "$fixture/clean.infra.conf" "$infra"

# a declarer read ahead of ours, above the Include — the box runs 10, so ✋
printf '%s\n' 'MaxSessions 10' | cat - "$fixture/clean.sshd_config" > "$fixture/ssh/sshd_config"
out="$(phase which=verify)" && rc=0 || rc=$?
claim label="declarer ahead of ours → ✋ runs 10, lists it" want=1 contains="<fixture>/ssh/sshd_config:1   MaxSessions 10" out="$out" rc="$rc"
cp "$fixture/clean.sshd_config" "$fixture/ssh/sshd_config"

# a drop-in sshd refuses — sshd -T fails as root too, so the verdict is ✋, never 🌙
printf '%s\n' 'BogusKeyword yes' > "$fixture/ssh/sshd_config.d/zz-broken.conf"
out="$(phase which=verify)" && rc=0 || rc=$?
claim label="a config sshd refuses → ✋ with sshd's words, never 🌙" want=1 contains="sshd -T refused this box's config for 'ground'" \
  check='[[ "$out" == *"BogusKeyword"* && "$out" != *"unread"* ]]' out="$out" rc="$rc"
rm -f "$fixture/ssh/sshd_config.d/zz-broken.conf"

# a seat with no root, and a host key it cannot read — the one 🌙
chmod 0000 "$fixture/ssh/host_key"
out="$(phase which=verify STUB_SUDO_RC=1 STUB_SEAT=camper)" && rc=0 || rc=$?
claim label="no root, host key unread → 🌙 with sshd's words, claims 1 3 4 still run" want=0 contains="effective caps for 'ground' unread" \
  check='[[ "$out" == *"current ✔"* && "$out" == *"no other file declares"* ]]' out="$out" rc="$rc"
chmod 0600 "$fixture/ssh/host_key"

out="$(phase which=verify STUB_PS=none)" && rc=0 || rc=$?
claim label="no old connection → ✔" want=0 contains="no ssh connection predates the cap change ✔" out="$out" rc="$rc"

out="$(phase which=verify STUB_PS_RC=1)" && rc=0 || rc=$?
claim label="ps fails → ⚠️ unread, never ✔" want=0 contains="claim 4 unread" check='[[ "$out" != *"no ssh connection predates"* ]]' out="$out" rc="$rc"

out="$(phase which=verify GROVE_ENV_SERVER=local@unix)" && rc=0 || rc=$?
claim label="local tier → verify declines" want=0 contains="🌙 declined — a local@unix grove has no ssh server" out="$out" rc="$rc"

rm -f "$asset"
out="$(phase which=verify)" && rc=0 || rc=$?
claim label="absent asset → verify 💥, no blank judge" want=1 contains="with no declared values there is no claim to judge" out="$out" rc="$rc"

####################################################################
# the bite: the refused candidate, with the candidate gate cut from the upsert.
#   the bad file then reaches the live dir, and only the second gate catches it —
#   so the refused-candidate claim passes only because of the candidate gate
####################################################################
reset_fixture
gate='  if ! said="$(timeout -k 5 30 sudo -n "$sshd_bin" -t -f "$probe" </dev/null 2>&1)"; then'
if ! grep -qxF -- "$gate" "$BUNDLE/configure.upsert.sh"; then
  echo "   💥 MalfunctionError: the candidate gate line is absent from the upsert; the bite cannot be cut" >&2
  failed=1
fi
awk -v gate="$gate" '$0 == gate { print "  if false; then"; next } { print }' \
  "$BUNDLE/configure.upsert.sh" > "$fixture/upsert.cut.sh"
printf '%s\n' 'MaxSessions banana' > "$asset"
out="$(phase which=upsert UPSERT="$fixture/upsert.cut.sh")" && rc=0 || rc=$?
claim label="the bite: gate cut → the bad file reaches the live dir, caught only after" want=2 contains="the live config refused once ours was placed" \
  check='[[ "$out" != *"sshd refused the candidate"* && "$out" == *"placed (0644 root)"* ]]' out="$out" rc="$rc"

# shellcheck source=/dev/null
source "$HERE/.play/permanent/play.snap.operations.sh"
play_snap_verify dir="$HERE/.play/permanent/prove.sshd-capacity-refuses-a-bad-candidate.snap" name=transcript actual="$transcript" \
  || failed=1

[[ "$failed" -eq 0 ]] && echo "🌲 all claims passed ✔"
exit "$failed"
