#!/usr/bin/env bash
######################################################################
# .what = proxy to the brains.auth.vacation.set alias from THIS worktree
#
# .why  = a subscription stopped on purpose should read as stopped, not
#         broken: brains.auth.usage then skips it, with no network call
#         and no token rotation, and renders 🌴 in place of its usage
#         until it is signed back in
#
# usage:
#   rhx brains.auth.vacation.set --reach <email>
#
# .note = brains.auth.set for the same reach ends the vacation;
#         so does rhx brains.auth.vacation.del --reach <email>
######################################################################

set -uo pipefail

# locate + source brains.auth.sh, and strip the rhx `--skill` token into ${ARGS[@]}
# shellcheck disable=SC1091
source "$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)/brains.auth.bootstrap.sh"

_brains_auth_vacation_set "${ARGS[@]}"
