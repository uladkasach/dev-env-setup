#!/usr/bin/env bash
######################################################################
# .what = a freeze cut ahead of each of its acts, and midway through each delete: the crew is whole at every
#   one, and the same line again takes it down with naught left
#
# .why the acts are counted and never listed here: an act added to the freeze is cut too, with no hand on
#   this play. the list of them is a snapshot, so a new one shows
#
# guarantee:
#   - no network, no credential: the bucket is a dir, and the tmux server is the play's own
######################################################################
set -u

HERE="$(cd "$(dirname "${BASH_SOURCE[0]}")/../.." && pwd)"
BUNDLE="$HERE/src/grove.provision/5.devtools/5.27.backup"
export GROVE_ENV_SERVER=cloud@aws.ec2
fixture="$(mktemp -d)"
ME="$(id -un)"
trap 'cd "$HERE"; crews_down; chmod -R u+rwX "$fixture" 2>/dev/null; rm -rf "$fixture"' EXIT

failed=0
claim() { # <name> <got> <want>
  if [[ "$2" == "$3" ]]; then echo "   • $1 ✔"; else echo "   💥 MalfunctionError: $1 · got '$2', want '$3'" >&2; failed=1; fi
}

echo "🌲 prove.git-tree-freeze-dies-midway"

# shellcheck source=/dev/null
source "$HERE/.play/permanent/play.grove.operations.sh"
# shellcheck source=/dev/null
source "$HERE/.play/permanent/play.crew.operations.sh"
# shellcheck source=/dev/null
source "$HERE/.agent/repo=.this/role=any/skills/git.tree.freeze.sh"
# shellcheck source=/dev/null
source "$BUNDLE/grove.backup.frozen.acts.sh"
# shellcheck source=/dev/null
source "$HERE/.play/permanent/play.snap.operations.sh"
# shellcheck source=/dev/null
source "$HERE/.play/permanent/play.cut.operations.sh"
crew_seams_set
set +o pipefail
CREW_END_WAIT_SECS=5

session_a=0b7ef5f1-1c1b-4c5e-9f51-0123456789ab session_b=1c8ef5f1-1c1b-4c5e-9f51-0123456789ab
frozen_of() { printf '%s/.local/share/grove-freeze/acme/gadget/%s' "$seat" "$1"; }
bucket_of() { printf '%s/grove=grove-1/bound=inside/user=%s/org=acme/repo=gadget/tree=%s' "$BUCKET" "$ME" "$1"; }

freeze_cut() { verb_cut freeze_main set --name "$1" --into "$2" --mode apply; } # <tree> <tier>
freeze() { ( freeze_main "$@" ) >"$fixture/out" 2>&1; }

# .what = where a whole crew sits right now, by a read of its own, never the verb's: its dir, that dir as it is
#   deleted from, its packed copy, or the bucket. naught = it is lost
whole_where() { # <tree> <what it was>
  local dir
  for dir in "$(tree_of "$1")" "$(frozen_of "$1")/gone"; do
    [[ -d "$dir" && "$(crew_digest_at "$dir" 2>/dev/null)" == "$2" ]] && printf '%s ' "$([[ "$dir" == */gone ]] && echo gone || echo dir)"
  done
  [[ "$(packed_is_whole "$(frozen_of "$1")/packed")" == yes ]] && printf 'packed '
  for dir in "$(bucket_of "$1")"/freeze=*/; do [[ "$(packed_is_whole "${dir%/}")" == yes ]] && printf 'bucket '; done
}

# .what = the copy in the bucket, laid aside from origin's part and that alone: its files, its commit, its edits
laid_back() { # <tree> <dir>
  local freeze
  freeze="$(find "$(bucket_of "$1")" -mindepth 1 -maxdepth 1 -name 'freeze=*' -printf '%f\n' | sort | paste -sd' ')"
  # on a seat of its own, with no clone of the repo there to lend it a commit
  mkdir -p "$fixture/fresh"
  ( HOME="$fixture/fresh"; grove_backup_seat_home() { printf '%s' "$HOME"; }; restore_main --from grove-1 --of acme/gadget --tree "$1" --day "${freeze#freeze=}" --into "$2" ) >"$fixture/laid.out" 2>&1 \
    || cat "$fixture/laid.out" >&2
}

# .what = a crew with two clones and a window at rest, as a human leaves one
crew_up() { # <tree>
  crew_make "$1" && clone_up "$1" mechanic "$session_a" && clone_up "$1" reviewer "$session_b" waiting && window_up "$1" foreman
}
crew_gone() { # <tree>   all this play kept of it, so the next one is read beside none
  command rm -rf "$(bucket_of "$1")" "$(tree_of "$1")" "$fixture/aside"
}

######################################################################
echo "   the acts of one freeze, live to deep"
######################################################################
crew_up gadget.cut-0
freeze_cut gadget.cut-0 deep; rc=$?; claim "with no cut, it goes" "$rc" 0
# with no list of the acts, there is naught to cut at
[[ "$rc" -eq 0 ]] || { cat "$fixture/out" >&2; echo "💥 MalfunctionError: a claim failed" >&2; exit 1; }
acts="$(wc -l <"$fixture/acts")"
cp "$fixture/acts" "$fixture/acts.all"
play_snap_verify dir="$HERE/.play/permanent/prove.git-tree-freeze-dies-midway.snap" name=acts \
  actual="$(acts_masked gadget.cut-0)" || failed=1
crew_gone gadget.cut-0

######################################################################
echo "   [freeze.i001] cut ahead of each, and midway through each delete"
######################################################################
# .what = one cut: the crew is whole at it, then the same line again ends the freeze, and naught is left
cut_case() { # <act number> <half: 0|1>
  local tree="gadget.cut-$1-$2" was said rc where
  said="$(tail -n "+$1" "$fixture/acts.all" | head -n 1 | sed "s#cut-0#cut-$1-$2#g" | crew_masked)"
  crew_up "$tree"
  was="$(crew_digest "$tree")"
  CUT_AT="$1" CUT_HALF="$2" freeze_cut "$tree" deep
  rc=$?
  where="$(whole_where "$tree" "$was")"
  [[ "$rc" -eq 137 && -n "$where" ]] || { claim "act $1$([[ "$2" -eq 1 ]] && echo ', midway') · $said" "exit $rc, whole at: ${where:-naught}" "exit 137, whole at one"; cat "$fixture/out" >&2; return; }

  # the run that would set it right is cut too, early on: what it found was half done already
  CUT_AT="$(( $1 * 7 % 10 + 1 ))" CUT_HALF=0 freeze_cut "$tree" deep
  where="$where· $(whole_where "$tree" "$was")"
  [[ "$where" == *'· ' ]] && claim "act $1, and the next run cut at its act $(( $1 * 7 % 10 + 1 )): it is whole" "$where" "whole at one"

  freeze set --name "$tree" --into deep --mode apply
  rc=$?
  laid_back "$tree" "$fixture/aside"
  claim "act $1$([[ "$2" -eq 1 ]] && echo ', midway'), then cut again: whole at $where· then deep, the same crew, both its clones on record, naught left" \
    "$rc · $(diff <(printf '%s\n' "$was") <(crew_digest_at "$fixture/aside") | head -n 4 | paste -sd'|') · $(jq '[.seats[] | select(.ran)] | length' "$(bucket_of "$tree")"/freeze=*/crew.json | paste -sd' ') · $(left_of "$tree")" "0 ·  · 2 · "
  [[ "$rc" -eq 0 ]] || cat "$fixture/out" >&2
  crew_gone "$tree"
}
# .what = each path under the seat or the engine's own dir that names this crew, and its branch
left_of() {
  # its tombstone is there on purpose; that it is there at all is asked too
  [[ "$(sits "$(tree_of "$1")")" == tombstone ]] || echo "no tombstone"
  { find "$seat" "$STATE" -name "*$1*" -not -path "$STATE/crew.locks/*" -not \( -type f -path "$(tree_of "$1")" \) 2>/dev/null; find "$STATE/tmp" -mindepth 1 -maxdepth 1 2>/dev/null
    gx -C "$gadget" for-each-ref --format='%(refname)' "refs/heads/${1#*.}"; crew_tmux list-sessions -F '#{session_name}' 2>/dev/null; } | paste -sd' '
}

# each case takes a whole crew down, so they are dealt out to a few runs of this play, each on a grove of its own
if [[ -n "${PLAY_SHARE:-}" ]]; then
  for ((n = PLAY_SHARE; n <= acts; n += PLAY_SHARES)); do
    cut_case "$n" 0
    act_has_half "$(tail -n "+$n" "$fixture/acts.all" | head -n 1)" && cut_case "$n" 1
  done
  exit "$failed"
fi
# bash drops a whole `if` on a bad sum within it, and goes on from here: a share that came by would start six more
[[ -z "${PLAY_SHARE:-}" ]] || { echo "   💥 MalfunctionError: share $PLAY_SHARE fell out of its cases" >&2; exit 1; }
shares=6
for ((n = 1; n <= shares; n++)); do PLAY_SHARE="$n" PLAY_SHARES="$shares" bash "${BASH_SOURCE[0]}" >"$fixture/share.$n" 2>&1 & done
for ((n = 1; n <= shares; n++)); do wait -n || failed=1; done
cat "$fixture"/share.* | grep -v -e '^🌲' -e '^   [^ •💥]' -e 'with no cut, it goes ✔' -e 'snapshot matches' | sort -s -t' ' -k6,6n
claim "each act was cut" "$(cat "$fixture"/share.* | grep -o 'act [0-9]*' | sort -u | wc -l)" "$acts"

[[ "$failed" -ne 0 ]] && { echo "💥 MalfunctionError: a claim failed" >&2; exit 1; }
echo "🌲 all claims passed ✔"
exit 0
