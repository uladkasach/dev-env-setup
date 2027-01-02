#!/usr/bin/env bash
######################################################################
# .what = a rethaw cut ahead of each of its acts, and within each one that can be half done: the crew is whole at
#   every one, and whatever comes next takes it on — the same line, a pass, or a freeze
#
# .why each case begins from one frozen crew, laid afresh: a crew made and frozen per case would cost ten times it
#
# guarantee:
#   - no network, no credential: the bucket is a dir, and the tmux server is the play's own
######################################################################
set -u

HERE="$(cd "$(dirname "${BASH_SOURCE[0]}")/../.." && pwd)"
BUNDLE="$HERE/src/grove.provision/5.devtools/5.27.backup"
SNAPS="$HERE/.play/permanent/prove.git-tree-rethaw-dies-midway.snap"
export GROVE_ENV_SERVER=cloud@aws.ec2
fixture="$(mktemp -d)"
ME="$(id -un)"
trap 'cd "$HERE"; crews_down; chmod -R u+rwX "$fixture" 2>/dev/null; rm -rf "$fixture"' EXIT

failed=0
claim() { # <name> <got> <want>
  if [[ "$2" == "$3" ]]; then echo "   • $1 ✔"; else echo "   💥 MalfunctionError: $1 · got '$2', want '$3'" >&2; tail -n 14 "$fixture/out" >&2; failed=1; fi
}

echo "🌲 prove.git-tree-rethaw-dies-midway"

# shellcheck source=/dev/null
source "$HERE/.play/permanent/play.grove.operations.sh"
# shellcheck source=/dev/null
source "$HERE/.play/permanent/play.crew.operations.sh"
# shellcheck source=/dev/null
source "$HERE/.agent/repo=.this/role=any/skills/git.tree.freeze.sh"
# shellcheck source=/dev/null
source "$HERE/.agent/repo=.this/role=any/skills/git.tree.rethaw.sh"
# shellcheck source=/dev/null
source "$BUNDLE/grove.backup.frozen.acts.sh"
# shellcheck source=/dev/null
source "$BUNDLE/grove.backup.frozen.back.sh"
# shellcheck source=/dev/null
source "$HERE/.play/permanent/play.snap.operations.sh"
# shellcheck source=/dev/null
source "$HERE/.play/permanent/play.cut.operations.sh"
crew_seams_set
crew_duct_seam_set
set +o pipefail
CREW_END_WAIT_SECS=5 CREW_BOOT_WAIT_SECS=20

t=gadget.cut
frozen="$seat/.local/share/grove-freeze/acme/gadget/$t"
session_a=0b7ef5f1-1c1b-4c5e-9f51-0123456789ab session_b=1c8ef5f1-1c1b-4c5e-9f51-0123456789ab
talks="$(tree_of "$t")/$ACTOR_AMBIENT/projects/p"

freeze() { ( freeze_main set --name "$t" --into "$1" --mode apply ) >"$fixture/out" 2>&1; }
back() { ( rethaw_main --name "$t" "$@" --mode apply ) >"$fixture/out" 2>&1; }
back_cut() { verb_cut rethaw_main --name "$t" --mode apply; }

# .what = the crew less its conversations, which grow once its clones are up; those are asked on their own
digest() { crew_digest "$t" 2>/dev/null | grep -v '/projects/p/'; gx -C "$gadget" reflog --format='%H %gs' cut 2>/dev/null; }
# .what = each conversation begins as it was left → "yes yes"
talks_are_whole() { local s; for s in "$session_a" "$session_b"; do head -c "$(stat -c %s "$fixture/talk.$s")" "$talks/$s.jsonl" 2>/dev/null | cmp -s - "$fixture/talk.$s" && echo yes || echo no; done | paste -sd' '; }
told_most() { local s; for s in "$session_a" "$session_b"; do cat "$talks/$s.jsonl" 2>/dev/null | grep -c 'called back'; done | sort -n | tail -n 1; }

# .what = where a whole crew sits right now, by a read of its own, never the verb's; naught = it is lost
whole_where() {
  local dir
  [[ "$(digest)" == "$was" && "$(talks_are_whole)" == "yes yes" ]] && printf 'dir '
  [[ "$(packed_is_whole "$frozen/packed")" == yes ]] && printf 'packed '
  for dir in "$BUCKET"/grove=grove-1/bound=inside/user=*/org=acme/repo=gadget/tree="$t"/freeze=*/; do
    [[ "$(packed_is_whole "${dir%/}")" == yes && ! -e "$dir/rethaw.json" ]] && printf 'bucket '
  done
}

# .what = each path that says a rethaw is not done with this crew
left_of() {
  { find "$seat" \( -name '*grove-restore*' -o -name '.grove-restore*' -o -name install-begun -o -name grove-freeze.json -o -path "$frozen" \) 2>/dev/null
    find "$STATE/tmp" -mindepth 1 -maxdepth 1 2>/dev/null; } | sed "s#$fixture/##" | paste -sd' '
}

# one crew, put down once to each tier, and kept
crew_make "$t" && clone_up "$t" mechanic "$session_a" && clone_up "$t" reviewer "$session_b" waiting && window_up "$t" foreman
for s in "$session_a" "$session_b"; do cp "$talks/$s.jsonl" "$fixture/talk.$s"; done
was="$(digest)"
# a pass of the grove first, so the one beside a cut has naught but the crew to say
run || { echo "   💥 MalfunctionError: a pass of the whole fixture failed" >&2; cat "$fixture/run.out" >&2; exit 1; }
for tier in cold deep; do
  freeze "$tier" || { echo "   💥 MalfunctionError: the freeze to $tier failed" >&2; cat "$fixture/out" >&2; exit 1; }
  mkdir -p "$fixture/kept.$tier" && cp -a -- "$HOME_ROOT" "$BUCKET" "$STATE" "$fixture/kept.$tier/"
done
crew_at() { # <tier>   the grove as it was right after that freeze
  crews_down
  rm -rf -- "$HOME_ROOT" "$BUCKET" "$STATE"
  cp -a -- "$fixture/kept.$1"/* "$fixture/"
  rm -f -- "$fixture/pnpm.act"
}

######################################################################
echo "   the acts of one rethaw, from cold and from deep"
######################################################################
for tier in cold deep; do
  crew_at "$tier"
  back_cut; claim "from $tier, with no cut, it comes back" "$? · $([[ "$(digest)" == "$was" ]] && echo same) · $(left_of)" "0 · same · "
  cp "$fixture/acts" "$fixture/acts.$tier"
  play_snap_verify dir="$SNAPS" name="acts.$tier" actual="$(acts_masked "$t")" || failed=1
done

######################################################################
echo "   [freeze.i001] cut ahead of each, and within each that can be half done"
######################################################################
act_said() { tail -n "+$2" "$fixture/acts.$1" | head -n 1; } # <tier> <act number>

# .what = one cut. from cold, the same line twice, the first of them cut too. from deep, a pass, a freeze, then a rethaw
cut_case() { # <tier> <act number> <half: 0|1>
  local tier="$1" n="$2" half="$3" rc where name again
  name="from $tier, act $n$([[ "$half" -eq 1 ]] && echo ', within it')"
  crew_at "$tier"
  CUT_AT="$n" CUT_HALF="$half" back_cut
  rc=$?
  where="$(whole_where)"
  # a run may take an act fewer than the one that was counted, a key pressed again say, and is then done
  [[ "$rc" -eq 137 || ( "$rc" -eq 0 && "$(wc -l <"$fixture/acts")" -lt "$n" ) ]] && [[ -n "$where" ]] \
    || { claim "$name · $(act_said "$tier" "$n" | crew_masked)" "exit $rc, whole at: ${where:-naught}" "exit 137, whole at one"; return; }

  if [[ "$tier" == cold ]]; then
    again=$(( n * 7 % 10 + 1 ))
    CUT_AT="$again" CUT_HALF=0 back_cut
    [[ -n "$(whole_where)" ]] || claim "$name, and the next one cut at its act $again" "whole at naught" "whole at one"
    back; rc=$?
    claim "$name, then cut again, then on: live, the same crew, told once at most, naught left" \
      "$rc · $(diff <(printf '%s\n' "$was") <(digest) | head -n 4 | paste -sd'|') · $(talks_are_whole) · $(crew_up_count "$t") · $(( $(told_most) <= 1 )) · $(left_of)" "0 ·  · yes yes · 2 3 · 1 · "
    return
  fi

  run; rc=$?
  [[ "$rc · $(status .verdict)" == "0 · ok" ]] || { claim "$name, then a pass" "$rc · $(status .verdict)" "0 · ok"; cat "$fixture/run.out" >&2; }
  freeze deep; rc=$?
  [[ "$rc" -eq 0 ]] || { grep -m 1 -F '✋' "$fixture/out" | crew_masked | sed 's/^.*✋/refused: ✋/'; }
  where="$(whole_where)"
  back --into warm
  claim "$name, then a pass, a freeze ($([[ "$rc" -eq 0 ]] && echo 'it goes' || echo '✋')), and a rethaw: whole at each, the same crew" \
    "$? · $rc · ${where:+whole} · $(diff <(printf '%s\n' "$was") <(digest) | head -n 4 | paste -sd'|') · $(talks_are_whole)" "0 · $([[ "$rc" -eq 0 ]] && echo 0 || echo 2) · whole ·  · yes yes"
}

if [[ -n "${PLAY_SHARE:-}" ]]; then
  c=0
  for tier in cold deep; do
    acts="$(wc -l <"$fixture/acts.$tier")"
    for ((n = 1; n <= acts; n++)); do
      c=$((c + 1)); [[ $((c % PLAY_SHARES)) -eq $((PLAY_SHARE - 1)) ]] || continue
      cut_case "$tier" "$n" 0
      act_has_half "$(act_said "$tier" "$n")" && cut_case "$tier" "$n" 1
    done
  done
  exit "$failed"
fi
# bash drops a whole `if` on a bad sum within it, and goes on from here: a share that came by would start eight more
[[ -z "${PLAY_SHARE:-}" ]] || { echo "   💥 MalfunctionError: share $PLAY_SHARE fell out of its cases" >&2; exit 1; }
shares=8
for ((n = 1; n <= shares; n++)); do PLAY_SHARE="$n" PLAY_SHARES="$shares" bash "${BASH_SOURCE[0]}" >"$fixture/share.$n" 2>&1 & done
for ((n = 1; n <= shares; n++)); do wait -n || failed=1; done
cat "$fixture"/share.* | grep -v -e '^🌲' -e '^   [^ •💥]' -e 'with no cut, it comes back' -e 'snapshot matches' -e 'snapshot rewritten' -e '^refused: ' | sort -sV
for tier in cold deep; do
  claim "each act from $tier was cut" "$(cat "$fixture"/share.* | grep -o "from $tier, act [0-9]*" | sort -u | wc -l)" "$(wc -l <"$fixture/acts.$tier")"
done
play_snap_verify dir="$SNAPS" name=freeze.refused actual="$(cat "$fixture"/share.* | grep '^refused: ' | sort -u)" || failed=1

######################################################################
echo "   a kill within the install"
######################################################################
lock_was="$(sha256sum <"$gadget/pnpm-lock.yaml")"
# .what = end the verb and all it started, once the install says it is at work
verb_kill_when() { local _; for _ in {1..200}; do [[ -e "$1" ]] && break; sleep 0.05; done; builtin kill -9 -- "-$(cat "$fixture/verb.pid")"; }

crew_at deep
rm -f "$fixture/tried"
cat >"$fixture/pnpm.act" <<ACT
[[ " \$* " == *" --no-frozen-lockfile "* ]] || { echo "ERR_PNPM_OUTDATED_LOCKFILE"; exit 1; }
echo torn >>pnpm-lock.yaml; mkdir -p node_modules/half; : >"$fixture/tried"; sleep 1
ACT
verb_kill_when "$fixture/tried" & back_cut; claim "within its second try, with its lockfile torn" "$? · $([[ "$(sha256sum <"$(tree_of "$t")/pnpm-lock.yaml")" == "$lock_was" ]] && echo whole || echo torn)" "137 · torn"
rm -f "$fixture/pnpm.act"
freeze deep; claim "then a freeze to deep" "$?" 0
# the torn one is kept aside in .temp, for a human may have made it
back --into warm; claim "and a rethaw: the crew's own lockfile, byte for byte, and the torn one kept aside" \
  "$? · $([[ "$(sha256sum <"$(tree_of "$t")/pnpm-lock.yaml")" == "$lock_was" ]] && echo whole) · $(diff <(printf '%s\n' "$was") <(digest) | grep -c '^[<>]') · $(tail -qn 1 "$(tree_of "$t")"/.temp/pnpm-lock.*.yaml)" "0 · whole · 1 · torn"

crew_at cold
rm -f "$fixture/tried" "$fixture/order"
cat >"$fixture/pnpm.act" <<ACT
echo begin >>"$fixture/order"; : >"$fixture/tried"; sleep 2
mkdir -p node_modules/dep; echo dep >node_modules/dep/index.js; echo end >>"$fixture/order"
ACT
verb_kill_when "$fixture/tried" & back_cut; claim "the verb is killed, and its install lives on" "$? · $(paste -sd' ' "$fixture/order")" "137 · begin"
back; claim "the next one waits for it: the two never run at once" "$? · $(paste -sd' ' "$fixture/order") · $(crew_up_count "$t")" "0 · begin end begin end · 2 3"

######################################################################
echo "   a kill within the clone of its repo"
######################################################################
# a git that takes its time over a clone, and says when
real_git="$(command -v git)"
cat >"$fixture/bin/git" <<GIT
#!/bin/bash
[[ " \$* " == *" clone "* && -e "$fixture/clone.slow" ]] || exec "$real_git" "\$@"
echo begin >>"$fixture/order"; : >"$fixture/tried"; "$real_git" "\$@"; rc=\$?; sleep 2; echo end >>"$fixture/order"; exit "\$rc"
GIT
chmod +x "$fixture/bin/git"
# this shell knows where git was, and would go on to that one
hash -r
crew_at deep
rm -rf "$gadget"; rm -f "$fixture/tried" "$fixture/order"; : >"$fixture/clone.slow"
verb_kill_when "$fixture/tried" & back_cut; claim "the verb is killed, and its git clone lives on" "$? · $(paste -sd' ' "$fixture/order")" "137 · begin"
back; rc=$?; claim "the next one waits for it, and lays its own" "$rc · $(paste -sd' ' "$fixture/order") · $(crew_up_count "$t") · $(left_of)" "0 · begin end begin end · 2 3 · "
rm -f "$fixture/clone.slow"

[[ "$failed" -ne 0 ]] && { echo "💥 MalfunctionError: a claim failed" >&2; exit 1; }
echo "🌲 all claims passed ✔"
exit 0
