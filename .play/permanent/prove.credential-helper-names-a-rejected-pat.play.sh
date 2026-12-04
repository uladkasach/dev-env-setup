#!/usr/bin/env bash
######################################################################
# .what = drive git-credential-keyrack's `erase` verb — first by hand, then
#         through real git against real github with a fake pat — and claim it
#         names the rotation once github rejects the pat it answered
#
# .why  = the camp github pat expires on github's clock. before this, the push
#         failed with github's bare 'Invalid username or token' while keyrack
#         still read 'unlocked', so the expiry looked like a broken helper.
#         git calls `erase` with the rejected credential — the one moment that
#         knows the pat is dead — so the helper speaks there
#
# guarantee:
#   - HERMETIC config: a stub `rhx` answers a fake pat; HOME, the repo the
#     helper reads, and git config point into a mktemp dir, removed on exit
#   - the one network read is a `git ls-remote` of a repo that does not exist,
#     with a fake pat. no real credential is read, sent, or printed
######################################################################

set -u

HERE="$(cd "$(dirname "${BASH_SOURCE[0]}")/../.." && pwd)"
HELPER="$HERE/src/grove.provision/2.shell/2.2.git/git-credential-keyrack.sh"
[[ -r "$HELPER" ]] || { echo "✋ ConstraintError: the subject git-credential-keyrack.sh is absent from $HERE" >&2; exit 2; }

fixture="$(mktemp -d)" || { echo "💥 MalfunctionError: could not make a temp dir" >&2; exit 1; }
trap 'rm -rf "$fixture"' EXIT
mkdir -p "$fixture/bin" "$fixture/home" "$fixture/repo"

# rhx: the rack answers a pat github has never seen
cat > "$fixture/bin/rhx" <<'STUB'
#!/usr/bin/env bash
echo "ghp_notarealtoken0000000000000000000000000"
STUB
chmod +x "$fixture/bin/rhx"

HOST_SHORT="$(hostname -s)"
failed=0
transcript=""
cry() { echo "$1" >&2; transcript+="$1"$'\n'; }
has() {
  if [[ "$LAST_OUT" == *"$2"* ]]; then echo "   • $1 ✔"; return 0; fi
  cry "   💥 MalfunctionError: $1 — the output lacks '$2'"; failed=1
}
lacks() {
  if [[ "$LAST_OUT" != *"$2"* ]]; then echo "   • $1 ✔"; return 0; fi
  cry "   💥 MalfunctionError: $1 — the output has '$2'"; failed=1
}
record() { transcript+=$'\n'"## $1"$'\n'"rc=$2"$'\n'"${LAST_OUT//$HOST_SHORT/<host>}"$'\n'; }

run_env=(env PATH="$fixture/bin:$PATH" HOME="$fixture/home" GIT_CREDENTIAL_KEYRACK_REPO="$fixture/repo")

echo "🌲 prove.credential-helper-names-a-rejected-pat"

# 1. erase of the credential this helper answers → the rotation is named, exit 0
LAST_OUT="$(printf 'protocol=https\nhost=github.com\nusername=x-access-token\npassword=ghp_x\n\n' \
  | "${run_env[@]}" bash "$HELPER" erase 2>&1)"; rc=$?
record "erase · the credential this helper answered" "$rc"
[[ "$rc" -eq 0 ]] && echo "   • erase exits 0, so git reports no extra fault ✔" \
  || { cry "   💥 MalfunctionError: erase exited $rc"; failed=1; }
has "it names the rejection" "github REJECTED @all.camp.GITHUB_TOKEN"
has "it names the sponsor" "ask your sponsor"
has "it names the rotation skill" "rhx git.grove.auth.github.set $HOST_SHORT --refresh --mode apply"
lacks "it never echoes the rejected pat" "ghp_x"

# 2. erase of a credential some other helper answered → silent
LAST_OUT="$(printf 'protocol=https\nhost=github.com\nusername=vlad\npassword=pw\n\n' \
  | "${run_env[@]}" bash "$HELPER" erase 2>&1)"; rc=$?
record "erase · a credential this helper never answered" "$rc"
[[ -z "$LAST_OUT" && "$rc" -eq 0 ]] && echo "   • a foreign credential's erase is silent ✔" \
  || { cry "   💥 MalfunctionError: a foreign erase spoke or failed (rc=$rc)"; failed=1; }

# 3. erase for another host → silent
LAST_OUT="$(printf 'protocol=https\nhost=gitlab.com\nusername=x-access-token\npassword=pw\n\n' \
  | "${run_env[@]}" bash "$HELPER" erase 2>&1)"; rc=$?
record "erase · another host" "$rc"
[[ -z "$LAST_OUT" && "$rc" -eq 0 ]] && echo "   • another host's erase is silent ✔" \
  || { cry "   💥 MalfunctionError: another host's erase spoke or failed (rc=$rc)"; failed=1; }

# 4. the real seam: git asks the helper, github rejects the fake pat, git calls erase
LAST_OUT="$("${run_env[@]}" GIT_TERMINAL_PROMPT=0 GIT_CONFIG_NOSYSTEM=1 \
  git -c credential.helper= -c credential.helper="!bash '$HELPER'" \
  ls-remote https://github.com/ehmpathy/no-such-repo-credential-helper-clamp.git 2>&1)"; rc=$?
echo "   · real git → rc=$rc"
[[ "$LAST_OUT" == *"github REJECTED"* ]] || echo "$LAST_OUT" | sed 's/^/     │ /' >&2
has "real git, a rejected pat → the helper names the rotation" "github REJECTED @all.camp.GITHUB_TOKEN"
lacks "real git never prints the fake pat" "ghp_notarealtoken"

# shellcheck source=/dev/null
source "$HERE/.play/permanent/play.snap.operations.sh"
play_snap_verify dir="$HERE/.play/permanent/prove.credential-helper-names-a-rejected-pat.snap" name=transcript actual="$transcript" \
  || failed=1

[[ "$failed" -eq 0 ]] && echo "🌲 every claim is true ✔"
exit "$failed"
