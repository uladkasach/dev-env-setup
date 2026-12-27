#!/usr/bin/env bash
######################################################################
# .what = drive the 2.2.git and 5.4.gh configure phases off a camp grove, and fail unless
#         the keyrack credential helper is shed (and named when it is still on), gh is
#         wired as git's https credential, and each refusal names its fix
#
# .why  = a camp grove reads its github token from aws.params; a laptop cannot, so the
#         keyrack helper there fails every push before gh's own credential is tried.
#         the upsert converges it AWAY and gh answers for git. the checks read git's
#         multi-line helper list, where a match on a line that is not the last once read
#         as a failure (`grep -q` at the tail of a pipeline, under pipefail)
#
# guarantee:
#   - HERMETIC: a temp HOME and a temp global git config; `gh` is a stub executable on a
#     fixture PATH. no github, no rack, no real credential is touched
######################################################################

set -u

HERE="$(cd "$(dirname "${BASH_SOURCE[0]}")/../.." && pwd)"
GIT_BUNDLE="$HERE/src/grove.provision/2.shell/2.2.git"
GH_BUNDLE="$HERE/src/grove.provision/5.devtools/5.4.gh"

home="$(mktemp -d)"
trap 'rm -rf "$home"' EXIT
mkdir -p "$home/bin" "$home/.local/bin"
HELPER="$home/.local/bin/git-credential-keyrack"

# a stub gh: `auth status` answers STUB_GH_AUTH; `auth setup-git` answers STUB_GH_SETUP and,
#   on success, writes the helper line the real one writes
cat >"$home/bin/gh" <<'EOF'
#!/usr/bin/env bash
case "$1 $2" in
  "auth status") exit "${STUB_GH_AUTH:-0}" ;;
  "auth login") cat >/dev/null; exit 0 ;;
  "auth setup-git")
    [[ "${STUB_GH_SETUP:-0}" -eq 0 ]] || exit 1
    git config --global --add credential."https://github.com".helper '!gh auth git-credential'
    exit 0 ;;
esac
exit 2
EOF
chmod +x "$home/bin/gh"
# a stub rhx: the rack's `keyrack get` answers a token when STUB_RACK=1, else it fails
cat >"$home/bin/rhx" <<'EOF'
#!/usr/bin/env bash
[[ "${STUB_RACK:-0}" -eq 1 ]] && { printf 'stub-token'; exit 0; }
exit 1
EOF
chmod +x "$home/bin/rhx"

failed=0
transcript=""
fail() { echo "   💥 MalfunctionError: $1" >&2; failed=1; }
claim() { local label="$1"; shift; if "$@"; then echo "   • $label ✔"; else fail "$label"; fi; }

OUT="" RC=0
TIER="" STUB_GH_AUTH=0 STUB_GH_SETUP=0
# $1 = a header · $2 = the function · the tier and the gh stub answers come from the caller's vars
drive() {
  local header="$1" fn="$2"
  OUT="$(timeout -k 2 30 env HOME="$home" GIT_CONFIG_GLOBAL="$home/.gitconfig" GIT_CONFIG_SYSTEM=/dev/null \
    PATH="$home/bin:$PATH" GROVE_SRC="$HERE/src" GROVE_ENV_SERVER="${TIER:-local@unix}" \
    STUB_GH_AUTH="$STUB_GH_AUTH" STUB_GH_SETUP="$STUB_GH_SETUP" STUB_RACK="${STUB_RACK:-0}" bash -c '
      grove_env_seat_is_admin() { return 1; }
      source "$1/configure.upsert.sh"; source "$1/configure.verify.sh"
      source "$2/_.sh"; source "$2/configure.upsert.sh"; source "$2/configure.verify.sh"
      grove_provision_5_12_rack_gitroot() { printf "%s" "$HOME"; }
      shift 2; "$@"' _ "$GIT_BUNDLE" "$GH_BUNDLE" "$fn" </dev/null 2>&1)" && RC=0 || RC=$?
  # the temp HOME is masked
  OUT="${OUT//$home/<home>}"
  transcript+="## $header (exit $RC)"$'\n'"$OUT"$'\n\n'
}
gitcfg() { env HOME="$home" GIT_CONFIG_GLOBAL="$home/.gitconfig" GIT_CONFIG_SYSTEM=/dev/null git config --global "$@"; }
helper_list() { gitcfg --get-all credential."https://github.com".helper; }
# a box a camp apply once shaped: the keyrack helper named, its file on disk
lay_keyrack() {
  printf '#!/bin/sh\n' >"$HELPER"; chmod +x "$HELPER"
  gitcfg --add credential."https://github.com".helper "$HELPER"
  gitcfg credential."https://github.com".useHttpPath true
}

echo "🌲 prove.git-gh-credential-off-camp"

# 2.2.git upsert off camp: the keyrack helper is shed, config and file both
lay_keyrack
drive "2.2.git upsert · off camp · a box that got the keyrack helper from a camp apply" grove_provision_2_2_git_configure_upsert
claim "upsert · rc 0" test "$RC" -eq 0
claim "upsert · the config no longer names the keyrack helper" test -z "$(helper_list | grep -F "$HELPER")"
claim "upsert · the file is gone" test ! -e "$HELPER"
claim "upsert · it names both removals" bash -c '[[ "$1" == *"removed from git config (not a camp grove)"* && "$1" == *"git-credential-keyrack (not a camp grove)"* ]]' _ "$OUT"
drive "2.2.git upsert · off camp · a rerun" grove_provision_2_2_git_configure_upsert
claim "upsert rerun · rc 0, it removes naught, and it says it declined" bash -c '[[ "$1" -eq 0 && "$2" != *"removed from"* && "$2" == *"credential helper declined"* ]]' _ "$RC" "$OUT"

# 2.2.git verify off camp: clean, then the helper named FIRST of two (the line a `grep -q` pipeline missed)
drive "2.2.git verify · off camp · no keyrack helper" grove_provision_2_2_git_configure_verify
claim "verify · a clean box reads ✔, rc 0" bash -c '[[ "$1" -eq 0 && "$2" == *"no keyrack credential helper off camp ✔"* ]]' _ "$RC" "$OUT"
lay_keyrack
gitcfg --add credential."https://github.com".helper '!gh auth git-credential'
drive "2.2.git verify · off camp · the keyrack helper named first of two" grove_provision_2_2_git_configure_verify
claim "verify · a helper on a laptop refuses, rc 1, and names the apply" \
  bash -c '[[ "$1" -eq 1 && "$2" == *"the keyrack credential helper is on local@unix"* && "$2" == *"--what 2.2.git --mode apply"* ]]' _ "$RC" "$OUT"
drive "2.2.git upsert · off camp · the keyrack helper first of two" grove_provision_2_2_git_configure_upsert
claim "upsert · the keyrack helper is shed from a list of two" test -z "$(helper_list | grep -F "$HELPER")"
claim "upsert · gh's own helper stays" test "$(helper_list)" == '!gh auth git-credential'

# 5.4.gh verify off camp: gh authed, then git wired to it (first of two), then not wired
gitcfg --unset-all credential."https://github.com".helper
gitcfg --add credential."https://github.com".helper '!gh auth git-credential'
gitcfg --add credential."https://github.com".helper 'cache'
drive "5.4.gh verify · off camp · git draws from gh, first of two" grove_provision_5_4_gh_configure_verify
claim "gh verify · a wired git reads ✔, rc 0" bash -c '[[ "$1" -eq 0 && "$2" == *"git over https draws from gh ✔"* ]]' _ "$RC" "$OUT"
gitcfg --unset-all credential."https://github.com".helper
drive "5.4.gh verify · off camp · gh authed, git not wired" grove_provision_5_4_gh_configure_verify
claim "gh verify · an unwired git refuses, rc 1, and names the apply" \
  bash -c '[[ "$1" -eq 1 && "$2" == *"git over https has no credential on local@unix"* && "$2" == *"--what 5.4.gh --mode apply"* ]]' _ "$RC" "$OUT"

# 5.4.gh upsert off camp: an authed gh wires git; a setup-git that fails refuses; a camp grove is left alone
drive "5.4.gh upsert · off camp · gh already authed" grove_provision_5_4_gh_configure_upsert
claim "gh upsert · it wires git to gh, rc 0" \
  bash -c '[[ "$1" -eq 0 && "$2" == *"git over https draws from gh (gh auth setup-git)"* ]]' _ "$RC" "$OUT"
claim "gh upsert · the config names gh" test "$(helper_list)" == '!gh auth git-credential'
STUB_GH_SETUP=1
gitcfg --unset-all credential."https://github.com".helper
drive "5.4.gh upsert · off camp · setup-git fails" grove_provision_5_4_gh_configure_upsert
claim "gh upsert · a setup-git that fails refuses, rc 1, and names the apply" \
  bash -c '[[ "$1" -eq 1 && "$2" == *"gh auth setup-git did not complete"* && "$2" == *"--what 5.4.gh --mode apply"* ]]' _ "$RC" "$OUT"
STUB_GH_SETUP=0
# gh unauthed, a token on the rack: the login from the rack wires git in the same apply, never a second one
STUB_GH_AUTH=1 STUB_RACK=1
gitcfg --unset-all credential."https://github.com".helper
drive "5.4.gh upsert · off camp · gh authed from the rack" grove_provision_5_4_gh_configure_upsert
claim "gh upsert · a login from the rack wires git in the one apply, rc 0" \
  bash -c '[[ "$1" -eq 0 && "$2" == *"gh authed from the rack"* && "$2" == *"git over https draws from gh (gh auth setup-git)"* ]]' _ "$RC" "$OUT"
claim "gh upsert · a login from the rack leaves gh as git's helper" test "$(helper_list)" == '!gh auth git-credential'
STUB_GH_SETUP=1
gitcfg --unset-all credential."https://github.com".helper
drive "5.4.gh upsert · off camp · gh authed from the rack, setup-git fails" grove_provision_5_4_gh_configure_upsert
claim "gh upsert · a login from the rack with a setup-git that fails refuses, rc 1" \
  bash -c '[[ "$1" -eq 1 && "$2" == *"gh auth setup-git did not complete"* ]]' _ "$RC" "$OUT"
STUB_GH_SETUP=0 STUB_GH_AUTH=0 STUB_RACK=0
TIER="cloud@unix"
drive "5.4.gh upsert · a camp grove" grove_provision_5_4_gh_configure_upsert
claim "gh upsert · a camp grove is not wired to gh" bash -c '[[ "$1" -eq 0 && "$2" != *"setup-git"* ]]' _ "$RC" "$OUT"
TIER=""

# shellcheck source=/dev/null
source "$HERE/.play/permanent/play.snap.operations.sh"
play_snap_verify dir="$HERE/.play/permanent/prove.git-gh-credential-off-camp.snap" name=transcript actual="$transcript" \
  || failed=1

[[ "$failed" -eq 0 ]] && echo "🌲 all claims pass ✔"
exit "$failed"
