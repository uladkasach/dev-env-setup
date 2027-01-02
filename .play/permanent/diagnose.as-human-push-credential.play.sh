#!/usr/bin/env bash
######################################################################
# .what = report which link of the as-human push credential chain answers
# .why  = `git.commit.push --auth as-human` falls to a username prompt on a laptop;
#         this names the dead link. it prints field NAMES and lengths, never a value
#
# guarantee:
#   - every probe carries a total bound of 20s, and a stalled one reads `timed-out`
#     (rule.require.bounded-probes-in-verifies); a probe that can prompt gets stdin closed
######################################################################
set -uo pipefail

ask='protocol=https\nhost=github.com\npath=owner/repo.git\n\n'
bound=20
shape() { awk -F= '{ printf "%s(%d) ", $1, length($2) } END { if (NR == 0) printf "naught" }'; }

# .what = `gh auth status` under a bound, with the env args given; stdin closed
gh_status() {
  local rc
  timeout -k 2 "$bound" env "$@" gh auth status --hostname github.com </dev/null >/dev/null 2>&1
  rc=$?
  case "$rc" in
    0) echo logged-in ;;
    124|137) echo timed-out ;;
    *) echo not-logged-in ;;
  esac
}

# .what = `gh auth git-credential get` under a bound, with the env args given; the ask is its stdin
gh_credential() {
  local out rc
  out="$(printf "$ask" | timeout -k 2 "$bound" env "$@" gh auth git-credential get 2>/dev/null)"
  rc=$?
  [[ "$rc" -eq 124 || "$rc" -eq 137 ]] && { echo timed-out; return 0; }
  [[ -n "$out" ]] && shape <<<"$out" || echo naught
}

# .what = `git credential fill` through gh's helper, as the patch runs it, under a bound; the ask is its stdin
git_fill() {
  local out rc
  out="$(printf "$ask" | timeout -k 2 "$bound" env -u GH_TOKEN -u GITHUB_TOKEN GIT_TERMINAL_PROMPT=0 git -c credential.helper= -c 'credential.helper=!gh auth git-credential' credential fill 2>/dev/null)"
  rc=$?
  [[ "$rc" -eq 124 || "$rc" -eq 137 ]] && { echo timed-out; return 0; }
  [[ -n "$out" ]] && shape <<<"$out" || echo naught
}

echo "🔎 diagnose.as-human-push-credential"
echo "   ├─ GH_TOKEN in env:      $([[ -n "${GH_TOKEN:-}" ]] && echo set || echo unset)"
echo "   ├─ GITHUB_TOKEN in env:  $([[ -n "${GITHUB_TOKEN:-}" ]] && echo set || echo unset)"
echo "   ├─ gh, as is:            $(gh_status)"
echo "   ├─ gh, env tokens unset: $(gh_status -u GH_TOKEN -u GITHUB_TOKEN)"
echo "   ├─ gh git-credential, env unset: $(gh_credential -u GH_TOKEN -u GITHUB_TOKEN)"
echo "   ├─ gh git-credential, as is:     $(gh_credential)"
echo "   └─ git fill, as the patch runs it: $(git_fill)"
