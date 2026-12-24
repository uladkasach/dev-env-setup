#!/usr/bin/env bash
######################################################################
# .what = proxy to the brains.auth.vacation.del alias from THIS worktree
#
# .why  = end a vacation by hand, so the next brains.auth.usage reads the
#         account again (brains.auth.set ends it too)
#
# usage:
#   rhx brains.auth.vacation.del --reach <email>
######################################################################

set -uo pipefail

# locate + source brains.auth.sh, and strip the rhx `--skill` token into ${ARGS[@]}
# shellcheck disable=SC1091
source "$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)/brains.auth.bootstrap.sh"

_brains_auth_vacation_del "${ARGS[@]}"
