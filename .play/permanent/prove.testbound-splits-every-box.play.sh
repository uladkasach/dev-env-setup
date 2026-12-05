#!/usr/bin/env bash
######################################################################
# prove.testbound-splits-every-box — the slot blocks and the slice quota are
# right on every box size, not only on the 36-cpu grove this was built on
#
# .what = asks the bundle's own renderers, one case per box size:
#           36 → 28-31 · 32-35 · 800%     the hetzner grove
#            8 → 0-3 · 4-7 · 800%         all 8 cpus, no spill past the top
#            5 → 0-1 · 2-3 · 500%         an odd count: two even blocks
#            3 → 0 · 1 · 300%             1-cpu blocks, printed bare
#            1 → 0 · 0 · 100%             both slots share the one cpu
#         then the tier gate, per server: off `cloud@*` the bundle declines with
#         its 🌙 and drives no phase; on `cloud@*` it drives both
#
# .why  = a grove of another size gets its blocks from the same arithmetic;
#         a wrong split pins two runs to the same cores, or past the last cpu
#
# guarantee:
#   - it writes naught: each renderer prints to stdout
#
# usage:
#   rhx play.run --play prove.testbound-splits-every-box
######################################################################
set -uo pipefail

REPO="${GROVE_SRC:-}"
if [[ -z "$REPO" ]]; then
  for cand in "$PWD/src" "$HOME/git/more/dev-env-setup/src"; do
    [[ -d "$cand/grove.provision" ]] && { REPO="$cand"; break; }
  done
fi
REPO="${REPO:-$PWD/src}"
BUNDLE="$REPO/grove.provision/1.system/1.6.procs/1.6.8.testbound"
FAILED=0

claim_pass() { echo "   • $1 ✔"; }
claim_fail() { echo "   💥 MalfunctionError: $1"; shift; local why; for why in "$@"; do echo "      ⇒ $why"; done; FAILED=$((FAILED + 1)); }

echo "🌲 prove.testbound-splits-every-box"
echo "   └─ bundle: $BUNDLE"

if [[ ! -f "$BUNDLE/_.sh" ]]; then
  echo "   💥 MalfunctionError: this checkout lacks the testbound bundle — no claim can be asked"
  exit 1
fi

# shellcheck source=/dev/null
source "$BUNDLE/_.sh"

# cpus|block 0|block 1|quota
CASES=(
  "36|28-31|32-35|800%"
  "8|0-3|4-7|800%"
  "5|0-1|2-3|500%"
  "3|0|1|300%"
  "1|0|0|100%"
)

SPLIT_LINES="━━ the split per box size: each slot's cores, and the CPUQuota of test.slice as a whole"
SPLIT_LINES+=$'\n'"   (the quota caps every run in the slice together, so it can exceed one slot's cores;"
SPLIT_LINES+=$'\n'"    on a 1-core box both slots name core 0, as there is no second core to give)"
SPLIT_LINES+=$'\n'"box cores · slot 0 cores · slot 1 cores · test.slice CPUQuota"
for case_line in "${CASES[@]}"; do
  IFS='|' read -r n want0 want1 want_quota <<< "$case_line"
  blocks="$(grove_provision_1_6_8_testbound_blocks n="$n" | paste -sd ' ' -)"
  quota="$(grove_provision_1_6_8_testbound_cpu_quota n="$n")"
  SPLIT_LINES+=$'\n'"$n · ${blocks// / · } · $quota"
  if [[ "$blocks" == "$want0 $want1" && "$quota" == "$want_quota" ]]; then
    claim_pass "$n cpu$([[ $n == 1 ]] || echo s) split into $want0 · $want1, quota $want_quota"
  else
    claim_fail "$n cpus split into ${blocks:-naught}, quota ${quota:-naught}" "declared: $want0 · $want1, quota $want_quota"
  fi
done

# off the cloud tier the bundle declines, said, and drives no phase; on it, it drives both
# (bundle.upgrade is replaced by a recorder, so no phase runs and naught is written)
bundle.upgrade() { DRIVEN+=("$1"); }
DECLINE_LINES=""
for server in local@unix local@cicd house@unix cloud@hetzner.hetzbot cloud@aws.ec2; do
  DRIVEN=()
  said="$(GROVE_ENV_SERVER="$server" grove_provision_1_6_8_testbound; printf '|%s' "${DRIVEN[*]}")"
  driven="${said##*|}"
  # one blank line before each ━━ title: the space every testbound snap shares
  DECLINE_LINES+=$'\n'"━━ $server"$'\n'
  body="${said%|*}"; body="${body%$'\n'}"
  [[ -n "$body" ]] && DECLINE_LINES+="$body"$'\n'
  # a cloud box says no line of its own, so the play names the phases it drove
  [[ "$server" == cloud@* ]] && DECLINE_LINES+="   (no line said; drove: ${driven:-naught})"$'\n'
  if [[ "$server" == cloud@* ]]; then
    if [[ "$driven" == "1.6.8.testbound.provision.upsert 1.6.8.testbound.provision.verify" ]]; then
      claim_pass "$server drives both phases"
    else
      claim_fail "$server did not drive both phases" "driven: ${driven:-naught}"
    fi
    continue
  fi
  if [[ -z "$driven" && "$said" == *"🌙 testbound: this box is $server, not a cloud grove"* ]]; then
    claim_pass "$server declines with its 🌙, and drives no phase"
  else
    claim_fail "$server did not decline cleanly" "driven: ${driven:-naught}" "said: ${said%|*}"
  fi
done

# the lines a human reads per box, snapped: the decline on every non-cloud box, byte for byte
# shellcheck source=/dev/null
source "$(dirname "${BASH_SOURCE[0]}")/play.snap.operations.sh"
play_snap_verify dir="$(dirname "${BASH_SOURCE[0]}")/prove.testbound-splits-every-box.snap" \
  name=decline-lines actual="${DECLINE_LINES%$'\n'}" || FAILED=$((FAILED + 1))
# the split per box size, snapped: a change to the slot or quota math is a reviewed diff
play_snap_verify dir="$(dirname "${BASH_SOURCE[0]}")/prove.testbound-splits-every-box.snap" \
  name=split-table actual="$SPLIT_LINES" || FAILED=$((FAILED + 1))

[[ "$FAILED" -eq 0 ]] && { echo "🌲 every claim passed"; exit 0; }
echo "💥 MalfunctionError: $FAILED claim(s) failed — each is named above"
exit 1
