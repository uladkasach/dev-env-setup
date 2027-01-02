#!/usr/bin/env bash
######################################################################
# .what = prove `dox.diff.verify` passes a grove slug and still flags an instance id
#
# .why  = a grove slug names a box and reaches none: every reach still needs the
#         tailnet and its keys. a scan that flags it blocks every push that cites
#         a real grove (a measurement, a vision sample) for no harm, and a check
#         that cries wolf gets silenced. an instance id stays address detail
#
# .the cases
#   1. a one-segment grove slug   — passes
#   2. a multi-segment grove slug — passes
#   3. an instance id             — flagged as machine
#   4. the bite                   — a scanner copy with the instance pattern cut misses case 3
#   5. a slug as an exid value    — flagged as exid (the carve-out's trigger), on one line or on two
#   6. a slug beside an ip        — the ip is flagged (the carve-out's cover)
#
# .what it does to the box
#   - every write lands under one `mktemp -d`, removed on exit. no network
#
# usage:
#   rhx play.run --play prove.dox-diff-passes-grove-slugs
#
# exit:
#   0 = every claim true · 1 = a claim failed · 2 = the subject is unreadable
######################################################################

set -uo pipefail

echo "🔎 prove.dox-diff-passes-grove-slugs"
echo "   └─ subject: dox.diff.verify (machine class)"
echo ""

ROOT="$(git rev-parse --show-toplevel 2>/dev/null || echo "")"
[[ -n "$ROOT" ]] || { echo "   └─ ✋ ConstraintError: not inside a git checkout" >&2; exit 2; }
SKILL="$ROOT/.agent/repo=.this/role=any/skills/dox.diff.verify.sh"
[[ -f "$SKILL" ]] || { echo "   └─ ✋ ConstraintError: the subject is absent: $SKILL" >&2; exit 2; }
INSTANCE_PATTERN='\bi-[0-9a-f]{8,17}\b'
grep -qF -- "$INSTANCE_PATTERN" "$SKILL" || { echo "   └─ ✋ ConstraintError: the instance pattern is absent from $SKILL" >&2; exit 2; }

# fixtures, fake org and fake ids
ONE="grove-acme-v20991231"
TWO="grove-acme-hetzner-v20991231"
# built at run time, so no tracked line carries an instance-shaped literal for the scanner to hit
INST="i-$(printf '%s%s' 0a1b2c3d 4e5f60718)"

failed=0; passed=0
claim() {
  local label="$1"; shift
  if "$@"; then echo "   ✔ $label"; passed=$((passed + 1)); return 0; fi
  echo "   💥 MalfunctionError: $label" >&2; failed=$((failed + 1))
}
has() { [[ "$1" == *"$2"* ]]; }

FIX="$(mktemp -d)" || { echo "   └─ 💥 MalfunctionError: could not build a fixture dir" >&2; exit 1; }
trap 'rm -rf "$FIX"' EXIT

# .what = a fresh repo with one staged file of the given text
repo_with() {
  rm -rf "$FIX/repo"; mkdir -p "$FIX/repo"
  git -C "$FIX/repo" init -q
  git -C "$FIX/repo" -c user.name=fixture -c user.email=fixture@example.com commit -q --allow-empty -m root
  printf '%s\n' "$1" > "$FIX/repo/note.md"
  git -C "$FIX/repo" add note.md
}

# .what = run a scanner copy inside the fixture repo; stdout+stderr, then rc
scan_with() { ( cd "$FIX/repo" && bash "$1" ) 2>&1; }

# case 1 — a one-segment grove slug
repo_with "# measured on $ONE, camper seat"
out="$(scan_with "$SKILL")"; rc=$?
claim "1. a one-segment grove slug passes (exit 0)" [ "$rc" -eq 0 ]

# case 2 — a multi-segment grove slug
repo_with "# measured on $TWO, camper seat"
out="$(scan_with "$SKILL")"; rc=$?
claim "2. a multi-segment grove slug passes (exit 0)" [ "$rc" -eq 0 ]

# case 3 — an instance id
repo_with "# measured on $INST, camper seat"
out="$(scan_with "$SKILL")"; rc=$?
claim "3a. an instance id fails the scan (exit 1)" [ "$rc" -eq 1 ]
claim "3b. it is named as a machine hit" has "$out" "machine  $INST"

# case 4 — the bite: cut the instance pattern, and case 3 passes clean
body="$(cat "$SKILL")"
printf '%s\n' "${body//"$INSTANCE_PATTERN"/i-NEVER}" > "$FIX/scan.cut.sh"
repo_with "# measured on $INST, camper seat"
out="$(scan_with "$FIX/scan.cut.sh")"; rc=$?
claim "4. without the instance pattern, the id passes clean (exit 0)" [ "$rc" -eq 0 ]

# case 5 — the carve-out's trigger: a slug as the value of an exid tag finds a real instance
repo_with "git grove set grove-1 --exid $ONE --env prod"
out="$(scan_with "$SKILL")"; rc=$?
claim "5a. a slug as an exid value fails the scan (exit 1)" [ "$rc" -eq 1 ]
claim "5b. it is named as an exid hit" has "$out" "exid  $ONE"
repo_with "exid: $TWO"
out="$(scan_with "$SKILL")"; rc=$?
claim "5c. a slug as a yaml exid value fails the scan too" [ "$rc" -eq 1 ]
# the line this repo's own wake and stop look a box up by, pasted whole
repo_with "aws ec2 describe-instances --filters \"Name=tag:exid,Values=$ONE\""
out="$(scan_with "$SKILL")"; rc=$?
claim "5d. a slug in an aws filter on that tag fails the scan (exit 1)" [ "$rc" -eq 1 ]
claim "5e. it is named as an exid hit" has "$out" "exid  $ONE"
repo_with "{ \"Name\": \"tag:exid\", \"Values\": [\"$TWO\"] }"
out="$(scan_with "$SKILL")"; rc=$?
claim "5f. and so does the same filter as json" has "$out" "exid  $TWO"
# the same tag and its value on lines of their own, as the aws cli prints them
repo_with "$(printf '{\n    "Key": "exid",\n    "Value": "%s"\n},' "$ONE")"
out="$(scan_with "$SKILL")"; rc=$?
claim "5g. a tag on one line and its slug on the next fails the scan (exit 1)" [ "$rc" -eq 1 ]
claim "5h. it is named as an exid hit, at the slug's own line" has "$out" "exid  $ONE  (note.md:3)"
repo_with "$(printf '{\n    "Value": "%s",\n    "Key": "exid"\n},' "$TWO")"
claim "5i. and so does the slug ahead of its tag" has "$(scan_with "$SKILL")" "exid  $TWO"
repo_with "$(printf -- '- Key: exid\n  Value: %s' "$ONE")"
claim "5j. and so does the pair as yaml" has "$(scan_with "$SKILL")" "exid  $ONE"
repo_with "$(printf '"Name": "tag:exid",\n"Values": [\n  "%s"\n]' "$TWO")"
claim "5k. and so does a filter whose value sits two lines down" has "$(scan_with "$SKILL")" "exid  $TWO"
repo_with "$(printf 'the exid tag is how a wake finds a box.\n%s is one of ours\n' "$ONE")"
out="$(scan_with "$SKILL")"; rc=$?
claim "5l. a sentence on the tag beside one that names a grove passes (exit 0)" [ "$rc" -eq 0 ]

# case 6 — the carve-out's cover: a slug beside an address still hits as the address
# (the address is built at run time, so no tracked line carries an ip for the scanner to hit)
ADDR="198.18.$(printf '%s.%s' 7 9)"
repo_with "# $ONE answers at $ADDR"
out="$(scan_with "$SKILL")"; rc=$?
claim "6a. a slug beside an ip fails the scan (exit 1)" [ "$rc" -eq 1 ]
claim "6b. the ip is the hit, and the slug is not" bash -c '[[ "$1" == *"ipv4  $2"* && "$1" != *"$3  ("* ]]' _ "$out" "$ADDR" "$ONE"

# the renders a human reads: the clean verdict (one and multi-segment slug), the machine hit, and the exid hit
repo_with "# measured on $ONE, camper seat"; out1="$(scan_with "$SKILL")"
repo_with "# measured on $TWO, camper seat"; out2="$(scan_with "$SKILL")"
repo_with "# measured on $INST, camper seat"; out3="$(scan_with "$SKILL")"
repo_with "git grove set grove-1 --exid $ONE --env prod"; out4="$(scan_with "$SKILL")"
transcript="# one-segment slug"$'\n'"$out1"$'\n\n'"# multi-segment slug"$'\n'"$out2"$'\n\n'"# instance id"$'\n'"$out3"$'\n\n'"# a slug as an exid value"$'\n'"$out4"$'\n'
# shellcheck source=/dev/null
source "$ROOT/.play/permanent/play.snap.operations.sh"
play_snap_verify dir="$ROOT/.play/permanent/prove.dox-diff-passes-grove-slugs.snap" name=transcript actual="$(printf '%s' "${transcript//"$FIX"/<fixture>}" | sed "s/$INST/i-<instance>/g")" \
  || failed=$((failed + 1))

echo ""
echo "🌊 $passed true · $failed failed"
[[ "$failed" -eq 0 ]] || exit 1
exit 0
