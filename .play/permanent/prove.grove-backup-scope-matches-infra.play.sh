#!/usr/bin/env bash
######################################################################
# .what = the backup agent's dirs and excludes equal infra's GROVE_BACKUP_SCOPE
#
# .why
#   - the scope has ONE source: `GROVE_BACKUP_SCOPE` in ahbode/infrastructure
#     (`provision/aws.infra/account=camp/grove/groveBackupScope.ts`). the agent's
#     two lists are a copy, and a copy drifts with no signal
#   - a dir infra adds and the agent lacks is work that never leaves the box;
#     an exclude infra adds and the agent lacks is a plaintext key in a bucket
#     every grove reads
#
# .the read
#   - `rhx git.repo.get`, which reaches the private repo where this box can
#   - infra main alone, the merged source; a branch is never read, so a run never
#     reads green against an unmerged source
#   - unreachable → ✋, exit 2. a clamp that cannot read its source proves naught,
#     and it never passes in silence
#
# guarantee:
#   - READ-ONLY
######################################################################

set -u

HERE="$(cd "$(dirname "${BASH_SOURCE[0]}")/../.." && pwd)"
# shellcheck source=/dev/null
source "$HERE/src/grove.provision/5.devtools/5.27.backup/grove.backup.sh"

SOURCE_PATH='provision/aws.infra/account=camp/grove/groveBackupScope.ts'
RULES_PATH='provision/aws.infra/account=camp/resources.s3.ts'

failed=0
pass() { echo "   • $1 ✔"; }
fail() { echo "   💥 MalfunctionError: $1" >&2; failed=1; }

echo "🌲 prove.grove-backup-scope-matches-infra"

# .what = a file's lines at a ref, or naught; rc 0 only when found, with <word> in it
read_source() { # <ref> <path> <word>
  local ref="$1" path="$2" out
  # each read reaches the network, so each is bounded and fed no stdin
  out="$(timeout -k 5 90 rhx git.repo.get lines --in ahbode/infrastructure --ref "$ref" --paths "$path" </dev/null 2>/dev/null)" \
    || out="$(timeout -k 5 90 rhx git.repo.get lines --in ahbode/infrastructure --ref "$ref" --refresh off --paths "$path" </dev/null 2>/dev/null)" \
    || return 1
  [[ "$out" == *"$3"* ]] || return 1
  printf '%s\n' "$out"
}

# .what = the quoted strings of one `<field>: [...]` line, one per line
field_of() {
  grep -E "^[[:space:]│]*[0-9]+:[[:space:]]+$2:" <<<"$1" | head -n 1 | grep -oE "'[^']*'" | tr -d "'"
}

if ! text="$(read_source origin/main "$SOURCE_PATH" GROVE_BACKUP_SCOPE)"; then
  echo "   ✋ ConstraintError: GROVE_BACKUP_SCOPE could not be read from ahbode/infrastructure" >&2
  echo "      ⇒ origin/main did not answer for $SOURCE_PATH" >&2
  echo "      ⇒ run this where \`rhx git.repo.get\` reaches the infra repo (a grove, or the laptop)" >&2
  exit 2
fi

mapfile -t infra_dirs < <(field_of "$text" dirs)
mapfile -t infra_exclude < <(field_of "$text" exclude)

[[ "${#infra_dirs[@]}" -gt 0 ]] || fail "the source's dirs line read as empty — the parse no longer fits the file"
[[ "${#infra_exclude[@]}" -gt 0 ]] || fail "the source's exclude line read as empty — the parse no longer fits the file"

ours_dirs="$(printf '%s\n' "${GROVE_BACKUP_SCOPE_DIRS[@]}" | sort)"
ours_exclude="$(printf '%s\n' "${GROVE_BACKUP_SCOPE_EXCLUDE[@]}" | sort)"
theirs_dirs="$(printf '%s\n' "${infra_dirs[@]}" | sort)"
theirs_exclude="$(printf '%s\n' "${infra_exclude[@]}" | sort)"

[[ "$ours_dirs" == "$theirs_dirs" ]] && pass "dirs equal infra's: $(tr '\n' ' ' <<<"$theirs_dirs")"
[[ "$ours_dirs" != "$theirs_dirs" ]] && fail "dirs drift — agent: $(tr '\n' ' ' <<<"$ours_dirs")· infra: $(tr '\n' ' ' <<<"$theirs_dirs")"
[[ "$ours_exclude" == "$theirs_exclude" ]] && pass "excludes equal infra's: $(tr '\n' ' ' <<<"$theirs_exclude")"
[[ "$ours_exclude" != "$theirs_exclude" ]] && fail "excludes drift — agent: $(tr '\n' ' ' <<<"$ours_exclude")· infra: $(tr '\n' ' ' <<<"$theirs_exclude")"

# [freeze.a003]: a frozen crew's files are the only copy, so no rule of infra's may expire them
if ! rules="$(read_source origin/main "$RULES_PATH" lifecycle)"; then
  echo "   ✋ ConstraintError: the bucket's rules could not be read from ahbode/infrastructure, at $RULES_PATH" >&2
  exit 2
fi
grep -A 1 -E 'objects: \{' <<<"$rules" | grep -qE 'expire: null' && pass "[freeze.a003] infra expires no current object by its age alone" \
  || fail "[freeze.a003] infra may expire a current object by its age alone, a frozen crew's records too: read $RULES_PATH"
grep -iE 'frozen' <<<"$rules" | grep -iE 'expire' | grep -qvE 'expire: null' && fail "[freeze.a003] infra declares an expiry for ttl=frozen: read $RULES_PATH" \
  || pass "[freeze.a003] infra declares no expiry for a frozen crew's files"

[[ "$failed" -ne 0 ]] && exit 1
echo "🌲 all claims held ✔"
exit 0
