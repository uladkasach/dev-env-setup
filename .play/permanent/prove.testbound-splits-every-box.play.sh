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

for case_line in "${CASES[@]}"; do
  IFS='|' read -r n want0 want1 want_quota <<< "$case_line"
  blocks="$(grove_provision_1_6_8_testbound_blocks n="$n" | paste -sd ' ' -)"
  quota="$(grove_provision_1_6_8_testbound_cpu_quota n="$n")"
  if [[ "$blocks" == "$want0 $want1" && "$quota" == "$want_quota" ]]; then
    claim_pass "$n cpus split into $want0 · $want1, quota $want_quota"
  else
    claim_fail "$n cpus split into ${blocks:-naught}, quota ${quota:-naught}" "declared: $want0 · $want1, quota $want_quota"
  fi
done

# off the cloud tier the bundle declines, said, and drives no phase; on it, it drives both
# (bundle.upgrade is replaced by a recorder, so no phase runs and naught is written)
bundle.upgrade() { DRIVEN+=("$1"); }
for server in local@unix local@cicd house@unix cloud@hetzner.hetzbot cloud@aws.ec2; do
  DRIVEN=()
  said="$(GROVE_ENV_SERVER="$server" grove_provision_1_6_8_testbound; printf '|%s' "${DRIVEN[*]}")"
  driven="${said##*|}"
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

[[ "$FAILED" -eq 0 ]] && { echo "🌲 every claim passed"; exit 0; }
echo "💥 $FAILED claim(s) failed — each is named above"
exit 1
