#!/usr/bin/env bash
######################################################################
# .what = drive the small skills this route added through help, each refusal,
#         and their work, assert each exit, and snap every word a human reads
#
# .why  = a skill's text is its contract: a fix-text that names a verb the skill
#         refuses sends a human in a circle, and a drift in a glyph or a word ships
#         unseen with no snap. the skills here:
#           git.tree.aside            set / get / bare get, by EXACT tag
#           file.exec.set             the exec bit, and each path it refuses
#           brains.auth.reset.probe   the reset reader, with jq's own stderr
#           git.grove.sync            its help and its arg refusal
#
# guarantee:
#   - HERMETIC: a temp git repo of its own (its own stash), a temp HOME; no
#     network, no grove, and the shared stash stack is never touched
#   - each call is bounded (`timeout -k 2 20`)
######################################################################

set -u

HERE="$(cd "$(dirname "${BASH_SOURCE[0]}")/../.." && pwd)"
SKILLS="$HERE/.agent/repo=.this/role=any/skills"

home="$(mktemp -d)"
repo="$(mktemp -d)"
trap 'rm -rf "$home" "$repo"' EXIT
cp "$HERE/src/grove.provision/2.shell/2.7.aliases/bash_aliases.sh" "$home/.bash_aliases"

git -C "$repo" init -q
git -C "$repo" -c user.name=test -c user.email=human@example.com commit -q --allow-empty -m root
printf 'a0\n' >"$repo/a.txt"; printf 'b0\n' >"$repo/b.txt"
git -C "$repo" add a.txt b.txt
git -C "$repo" -c user.name=test -c user.email=human@example.com commit -q -m base

failed=0
transcript=""
fail() { echo "   💥 MalfunctionError: $1" >&2; failed=1; }
claim() { local label="$1"; shift; if "$@"; then echo "   • $label ✔"; else fail "$label"; fi; }

# one call — $1 = label · $2 = exit wanted · then the skill and its args; runs in the temp repo
OUT=""
case_run() {
  local label="$1" want="$2" skill="$3" rc
  shift 3
  # BASH_ENV goes: under rhx it loads the home's aliases into each skill, so one transcript would read two ways
  OUT="$(cd "$repo" && env -u BASH_ENV HOME="$home" timeout -k 2 20 bash "$SKILLS/$skill.sh" "$@" </dev/null 2>&1)" && rc=0 || rc=$?
  OUT="$(printf '%s\n' "$OUT" | sed -e "s#$repo#<repo>#g" -e "s#$home#<home>#g" -e "s#$HERE#<checkout>#g" \
           -e 's#\b[0-9a-f]\{40\}\b#<sha>#g' -e 's#jq: .*#jq: <jq>#' -e 's#digest: [0-9a-f]\{16\}#digest: <digest>#' \
           -e 's#\(open\|closed\) after [0-9]*s#\1 after <secs>#')"
  transcript+=$'\n'"## $label"$'\n'"rc=$rc"$'\n'"$OUT"$'\n'
  if [[ "$rc" -eq "$want" ]]; then echo "   • $label → rc=$rc ✔"; return 0; fi
  fail "$label → rc=$rc, expected rc=$want"
  return 1
}
has() { [[ "$OUT" == *"$1"* ]]; }

echo "🌲 prove.small-skills-snap-what-a-human-reads"

######################################################################
# git.tree.aside
######################################################################
case_run "tree.aside · --help"                           0 git.tree.aside --help
case_run "tree.aside · no verb refuses"                  2 git.tree.aside
case_run "tree.aside · two verbs refuse"                 2 git.tree.aside set get
case_run "tree.aside · an unknown argument refuses"      2 git.tree.aside --bogus
case_run "tree.aside · set with no --tag refuses"        2 git.tree.aside set --path a.txt
case_run "tree.aside · set with no --path refuses"       2 git.tree.aside set --tag x
claim "tree.aside · each refusal names the help" test "$(grep -c 'see: rhx git.tree.aside --help' <<<"$OUT")" -eq 1
case_run "tree.aside · bare get, none held"              0 git.tree.aside get
case_run "tree.aside · set on an unedited path refuses"  2 git.tree.aside set --tag clean --path a.txt
claim "tree.aside · it names the caller's fix, never a malfunction" has "naught to set aside"
printf 'u\n' >"$repo/untracked.txt"
case_run "tree.aside · set on an untracked path refuses" 2 git.tree.aside set --tag untracked --path untracked.txt
claim "tree.aside · it is the caller's constraint, never a malfunction" test "$(grep -c 'MalfunctionError' <<<"$OUT")" -eq 0
rm -f "$repo/untracked.txt"
printf 'a1\n' >"$repo/a.txt"
case_run "tree.aside · set feat.old (a.txt)"             0 git.tree.aside set --tag feat.old --path a.txt
printf 'b1\n' >"$repo/b.txt"
case_run "tree.aside · set feat (b.txt)"                 0 git.tree.aside set --tag feat --path b.txt
case_run "tree.aside · a held tag refuses"               2 git.tree.aside set --tag feat --path b.txt
case_run "tree.aside · bare get lists both"              0 git.tree.aside get
claim "tree.aside · both tags listed" has "feat.old"
case_run "tree.aside · an absent tag refuses"            2 git.tree.aside get --tag nope
claim "tree.aside · its fix names a verb the skill runs" has "rhx git.tree.aside get"
# a FOREIGN entry, newest, whose message merely ends in `tree.aside: feat`
printf 'f1\n' >"$repo/f.txt"; git -C "$repo" add f.txt
git -C "$repo" stash push -q -m "wip tree.aside: feat" -- f.txt
case_run "tree.aside · bare get lists no foreign entry"  0 git.tree.aside get
claim "tree.aside · the foreign entry is not listed" test "$(grep -c 'feat (' <<<"$OUT")" -eq 1
case_run "tree.aside · get feat lays feat alone"         0 git.tree.aside get --tag feat
claim "tree.aside · feat's edit is back" test "$(cat "$repo/b.txt")" = b1
claim "tree.aside · the foreign entry stays (an exact tag, never a tail match)" test ! -e "$repo/f.txt"
claim "tree.aside · feat.old's edit stays aside" test "$(cat "$repo/a.txt")" = a0
case_run "tree.aside · get feat.old lays it"             0 git.tree.aside get --tag feat.old
claim "tree.aside · feat.old's edit is back" test "$(cat "$repo/a.txt")" = a1
# HEAD moves a held path: the get refuses BEFORE it writes conflict markers
case_run "tree.aside · set moved (a.txt)"                0 git.tree.aside set --tag moved --path a.txt
printf 'a2\n' >"$repo/a.txt"
git -C "$repo" -c user.name=test -c user.email=human@example.com commit -q -am "move a"
case_run "tree.aside · a moved path refuses, entry kept" 2 git.tree.aside get --tag moved
claim "tree.aside · the live file is untouched" test "$(cat "$repo/a.txt")" = a2
case_run "tree.aside · the kept entry still lists"       0 git.tree.aside get
claim "tree.aside · moved is still held" has "moved"

######################################################################
# file.exec.set
######################################################################
printf '#!/usr/bin/env bash\n' >"$repo/run.sh"
mkdir -p "$repo/dir"; ln -s run.sh "$repo/link.sh"
case_run "exec.set · --help"                             0 file.exec.set --help
case_run "exec.set · a file gains its bit"               0 file.exec.set --path run.sh
claim "exec.set · the bit is set" test -x "$repo/run.sh"
case_run "exec.set · a second run reports, writes naught" 0 file.exec.set --path run.sh
claim "exec.set · the rerun says already runnable" has "already runnable"
case_run "exec.set · a path outside the repo refuses"    2 file.exec.set --path "$home/.bash_aliases"
case_run "exec.set · a dir refuses"                      2 file.exec.set --path dir
case_run "exec.set · a symlink refuses"                  2 file.exec.set --path link.sh
case_run "exec.set · no --path refuses"                  2 file.exec.set
claim "exec.set · no --path names the help" has "see: rhx file.exec.set --help"
case_run "exec.set · an unknown argument refuses"        2 file.exec.set --bogus

######################################################################
# outside any repo: both repo-bound skills refuse, and name where to run
######################################################################
case_out() {
  local label="$1" want="$2" skill="$3" rc
  shift 3
  OUT="$(cd "$home" && env HOME="$home" GIT_CEILING_DIRECTORIES="$home" timeout -k 2 20 bash "$SKILLS/$skill.sh" "$@" </dev/null 2>&1)" && rc=0 || rc=$?
  OUT="$(printf '%s\n' "$OUT" | sed -e "s#$home#<home>#g")"
  transcript+=$'\n'"## $label"$'\n'"rc=$rc"$'\n'"$OUT"$'\n'
  [[ "$rc" -eq "$want" ]] && { echo "   • $label → rc=$rc ✔"; return 0; }
  fail "$label → rc=$rc, expected rc=$want"
}
case_out "tree.aside · outside a repo refuses"           2 git.tree.aside get
case_out "exec.set · outside a repo refuses"             2 file.exec.set --path x.sh

######################################################################
# git.grove.play.stop — its help and its arg refusals (a stop needs a grove)
######################################################################
case_run "play.stop · --help"                            0 git.grove.play.stop --help
case_run "play.stop · an unknown arg refuses"            2 git.grove.play.stop --bogus
case_run "play.stop · two groves refuse"                 2 git.grove.play.stop grove-a grove-b --play x

######################################################################
# brains.auth.reset.probe — this checkout's reader, on the real-offer node
######################################################################
case_run "reset.probe · --help"                          0 brains.auth.reset.probe --help
case_run "reset.probe · the default node"                0 brains.auth.reset.probe --from checkout
claim "reset.probe · jq said naught" has "jq stderr: (none)"
# the probe's reason to exist: a node jq cannot read, so the reader's `?` gains jq's own words
case_run "reset.probe · a node jq cannot parse"          0 brains.auth.reset.probe --from checkout --node 'not json'
claim "reset.probe · the reader prints its ?" has "reader: ? could not read the reset fields"
claim "reset.probe · jq's stderr is shown, each line a child branch" has "└─ jq stderr"$'\n'"      └─ "
# saved grants of both kinds: the full row folds the week-clear grants, the fable row the rest
ce='{"cedar_ember":{"grants":[{"resets_left":2,"usable_now":true,"ends_at":"2026-12-05T00:00:00Z","clears":["seven_day","five_hour"]},{"resets_left":1,"usable_now":false,"ends_at":"2026-12-01T00:00:00Z","clears":["seven_day"]},{"resets_left":1,"usable_now":true,"ends_at":"2026-12-09T00:00:00Z","clears":["five_hour"],"gives_back_weekly":true}]}}'
case_run "reset.probe · saved grants, the full row"      0 brains.auth.reset.probe --from checkout --node "$ce"
claim "reset.probe · full folds two grants, earliest expiry" has "reader: 🎁 3 saved · 2 usable now · first expires dec 01"
case_run "reset.probe · saved grants, the fable row"     0 brains.auth.reset.probe --from checkout --node "$ce" --kind fable
claim "reset.probe · fable reads the grant that leaves the week" has "reader: 🎀 1 saved · usable now · expires dec 09"
claim "reset.probe · jq said naught on the grants" has "jq stderr: (none)"
case_run "reset.probe · an unknown arg refuses"          2 brains.auth.reset.probe --bogus
case_run "reset.probe · no installed reader refuses"     2 brains.auth.reset.probe
# a selector outside its declared set refuses, and names the set; it never falls to a reader the caller did not name
case_run "reset.probe · a typo'd --from refuses"         2 brains.auth.reset.probe --from chekout
claim "reset.probe · --from names its set" has "--from takes installed or checkout, got 'chekout'"
case_run "reset.probe · a typo'd --kind refuses"         2 brains.auth.reset.probe --from checkout --kind banana
claim "reset.probe · --kind names its set" has "--kind takes full or fable, got 'banana'"
# a reader that fails to parse never reaches its definition: the probe names the parse error, never only the absent function
printf 'if then fi (\n' >"$home/.bash_aliases.brains.auth.sh"
case_run "reset.probe · a reader that fails to parse refuses" 2 brains.auth.reset.probe
claim "reset.probe · it names the absent function" has "defines no _brains_auth_reset_line"
claim "reset.probe · it names the parse error the source said" has "the source of it said"
rm -f "$home/.bash_aliases.brains.auth.sh"

######################################################################
# git.grove.sync — its help, and its arg refusal (a drift read needs a tailnet)
######################################################################
case_run "grove.sync · --help"                           0 git.grove.sync --help
case_run "grove.sync · an unknown arg refuses"           2 git.grove.sync --bogus
case_run "grove.sync · a --mode outside plan|apply refuses" 2 git.grove.sync --mode go

######################################################################
# aws.reach.set / .del — a given rack root that is no repo refuses before any step
######################################################################
mkdir -p "$home/notrepo"
case_run "reach.set · --help"                              0 aws.reach.set --help
claim "reach.set · its help names --gitroot" has "--gitroot"
case_run "reach.del · --help"                              0 aws.reach.del --help
claim "reach.del · its help names --gitroot" has "--gitroot"
case_run "reach.set · a --gitroot that is no repo refuses" 2 aws.reach.set --org ahbode --env test --gitroot "$home/notrepo"
claim "reach.set · it names the bundle that owns the rack root" has "5.12.rack"
case_run "reach.del · a --gitroot that is no repo refuses" 2 aws.reach.del --org ahbode --env test --gitroot "$home/notrepo"
claim "reach.del · it names the bundle that owns the rack root" has "5.12.rack"

# the credential half, on a laptop seat: a profile with no sso login is refused before any
#   write, named with the one command that declares it; a declared one needs no work. the
#   seat is pinned, so every box reads the laptop arm, and the temp HOME holds the aws config
export GROVE_ENV_SERVER=local@unix
case_run "reach.set · a laptop profile with no sso login refuses"   2 aws.reach.set --org ahbode --env test --gitroot "$repo"
claim "reach.set · it names the sso command that declares it" has "aws configure sso --profile"
reach_profile="$(grep -oE 'aws configure sso --profile [^ ]+' <<<"$OUT" | awk '{ print $NF }')"
mkdir -p "$home/.aws"; printf '[profile %s]\nregion = us-east-1\n' "$reach_profile" >"$home/.aws/config"
case_run "reach.set · a laptop profile already declared needs no work" 0 aws.reach.set --org ahbode --env test --gitroot "$repo"
claim "reach.set · it names the skill that proves it, never a raw aws call" has "prove it: rhx aws.reach.get"
rm -rf "$home/.aws"
unset GROVE_ENV_SERVER

######################################################################
# git.tree.backup.fingerprint · git.commit.switch.await · git.tree.backup.cost.get ·
# pnpm.patch.whole.set — each help, each refusal, and the cost read's off-camp decline
######################################################################
case_run "fingerprint · --help"                          0 git.tree.backup.fingerprint --help
case_run "fingerprint · no --path refuses"               2 git.tree.backup.fingerprint
case_run "fingerprint · an unknown arg refuses"          2 git.tree.backup.fingerprint --bogus
case_run "fingerprint · a dir with no git tree refuses"  2 git.tree.backup.fingerprint --path "$home"

case_run "switch.await · --help"                         0 git.commit.switch.await --help
case_run "switch.await · an unknown flag refuses"        2 git.commit.switch.await --bogus
case_run "switch.await · a bare --within refuses"        2 git.commit.switch.await --within
case_run "switch.await · a --within that is no count refuses" 2 git.commit.switch.await --within soon
case_run "switch.await · an --every of 0 refuses"        2 git.commit.switch.await --every 0

# the work output: a clean tree (every sha masked by case_run), and the switch read through a stub rhx
case_run "fingerprint · a clean tree"                    0 git.tree.backup.fingerprint --path "$repo"
mkdir -p "$home/stub"
printf '#!/usr/bin/env bash\necho "   global: not blocked"\n' >"$home/stub/rhx"; chmod +x "$home/stub/rhx"
SAVED_PATH="$PATH"; export PATH="$home/stub:$PATH"
case_run "switch.await · an open switch reads open"      0 git.commit.switch.await --within 5 --every 1
printf '#!/usr/bin/env bash\necho "   global: blocked"\n' >"$home/stub/rhx"
case_run "switch.await · a closed switch refuses at the bound" 2 git.commit.switch.await --within 1 --every 1
printf '#!/usr/bin/env bash\necho "gibberish"\n' >"$home/stub/rhx"
case_run "switch.await · an unknown answer is a malfunction" 1 git.commit.switch.await --within 1 --every 1
export PATH="$SAVED_PATH"

case_run "pnpm.patch · --help"                           0 pnpm.patch.whole.set --help
case_run "pnpm.patch · a package of no <name@version> shape refuses" 2 pnpm.patch.whole.set --package x
case_run "pnpm.patch · an unknown arg refuses"           2 pnpm.patch.whole.set --bogus
case_run "pnpm.patch · a bare --package refuses"         2 pnpm.patch.whole.set --package

# the cost read decides off the box's own record and timer. both are faked as absent, and the tag says
#   laptop: on a grove the real record would print each crew's name into the transcript
mkdir -p "$home/stub.off"
printf '#!/usr/bin/env bash\nexit 1\n' >"$home/stub.off/systemctl"; chmod +x "$home/stub.off/systemctl"
export PATH="$home/stub.off:$PATH" GROVE_BACKUP_AGENT_DIR="$home/no-record" GROVE_ENV_SERVER=local@unix
case_run "cost.get · --help"                             0 git.tree.backup.cost.get --help
case_run "cost.get · a laptop declines, names where it runs" 0 git.tree.backup.cost.get
case_run "cost.get · --last 0 refuses"                   2 git.tree.backup.cost.get --last 0
case_run "cost.get · --since with no --why refuses"      2 git.tree.backup.cost.get --since 2026-12-02T09:00Z
case_run "cost.get · an unknown arg refuses"             2 git.tree.backup.cost.get --bogus
unset GROVE_ENV_SERVER GROVE_BACKUP_AGENT_DIR; export PATH="$SAVED_PATH"

# the help of three commands this branch changed: what a human reads, snapped so a header
# that grows can never cut a line of it unseen
case_run "branch.set · --help"                           0 git.branch.set --help
case_run "branch.set · a bare --from refuses"            2 git.branch.set --name x --from
# .what = a command's help, which opens with its own name: two that load a third once printed the help of that one
case_help() { # <label> <skill>
  case_run "$1 · --help" 0 "$2" --help
  claim "$1 · its help is its own" test "${OUT%% *}" = "$2"
}
case_help backup.recover git.tree.backup.recover
case_help backup.migrate git.grove.backup.migrate
case_help backup.backfill git.grove.backup.backfill
case_help backup.migration.verify git.grove.backup.migration.verify
case_help forest.migration.get git.forest.backup.migration.get
case_help forest.migrate git.forest.backup.migrate

# the request-shape refusals of the six: each is a ✋ exit 2 before any read of the bucket, and its fix
# line names its own skill's help
case_run "backup.recover · no --from refuses"            2 git.tree.backup.recover
case_run "backup.recover · a bare --from refuses"        2 git.tree.backup.recover --from
case_run "backup.recover · no --subject refuses"         2 git.tree.backup.recover --from grove-1
case_run "backup.recover · a --mode outside plan|apply refuses" 2 git.tree.backup.recover --from grove-1 --subject s --mode drop
case_run "backup.recover · a --day of no shape refuses"  2 git.tree.backup.recover --from grove-1 --subject s --day soon
case_run "backup.recover · an apply with no --day refuses" 2 git.tree.backup.recover --from grove-1 --subject s --mode apply
case_run "backup.recover · an unknown arg refuses"       2 git.tree.backup.recover --bogus
case_run "backup.migrate · a --mode outside plan|apply refuses" 2 git.grove.backup.migrate --mode drop
case_run "backup.migrate · a bare --mode refuses"        2 git.grove.backup.migrate --mode
case_run "backup.migrate · an unknown arg refuses"       2 git.grove.backup.migrate --bogus
case_run "backup.backfill · a bare --mode refuses"       2 git.grove.backup.backfill --mode
case_run "backup.migration.verify · a bare --grove refuses" 2 git.grove.backup.migration.verify --grove
case_run "backup.migration.verify · an unknown arg refuses" 2 git.grove.backup.migration.verify --bogus
case_run "forest.migration.get · an unknown arg refuses" 2 git.forest.backup.migration.get --bogus
case_run "forest.migrate · no --grove refuses"           2 git.forest.backup.migrate
case_run "forest.migrate · a --mode outside plan|apply refuses" 2 git.forest.backup.migrate --grove grove-9 --mode drop
case_run "forest.migrate · a bare --mode refuses"        2 git.forest.backup.migrate --grove grove-9 --mode
case_run "forest.migrate · an unknown arg refuses"       2 git.forest.backup.migrate --bogus
case_run "tailnet.peers · --help"                        0 network.tailnet.peers.get --help
case_run "tailnet.peers · an unknown arg refuses"        2 network.tailnet.peers.get --bogus

# the reads a human meets, against a stub tailscale: a direct peer, a relay peer, one with no path
# yet, an offline peer; a silent daemon; and a box with no tailscale at all
mkdir -p "$home/tsstub" "$home/min"
cat >"$home/tsstub/tailscale" <<'TS'
#!/usr/bin/env bash
[[ "$1" == status ]] || exit 2
cat <<'JSON'
{"Peer":{
 "a":{"DNSName":"grove-direct.tail.example.invalid.","Online":true,"CurAddr":"192.0.2.7:41641","Relay":"sfo","Tags":["tag:grove"],"LastSeen":"2026-12-01T10:00:00Z"},
 "b":{"DNSName":"grove-relay.tail.example.invalid.","Online":true,"CurAddr":"","Relay":"fra","Tags":[],"LastSeen":"2026-12-01T10:00:00Z"},
 "c":{"DNSName":"grove-fresh.tail.example.invalid.","Online":true,"CurAddr":"","Relay":"","Tags":[],"LastSeen":"2026-12-01T10:00:00Z"},
 "d":{"DNSName":"grove-off.tail.example.invalid.","Online":false,"CurAddr":"","Relay":"","Tags":["tag:grove"],"LastSeen":"2026-11-30T08:30:00Z"}
}}
JSON
TS
chmod +x "$home/tsstub/tailscale"
SAVED_PATH="$PATH"; export PATH="$home/tsstub:$PATH"
case_run "tailnet.peers · each peer's path and status"    0 network.tailnet.peers.get
case_run "tailnet.peers · --match keeps one peer"         0 network.tailnet.peers.get --match relay
case_run "tailnet.peers · --match no peer reads none"     0 network.tailnet.peers.get --match zzz
printf '#!/usr/bin/env bash\nexit 1\n' >"$home/tsstub/tailscale"
case_run "tailnet.peers · a silent daemon is a malfunction" 1 network.tailnet.peers.get
export PATH="$SAVED_PATH"
for t in bash timeout env sed jq wc; do ln -sf "$(command -v "$t")" "$home/min/$t"; done
export PATH="$home/min"
case_run "tailnet.peers · a box with no tailscale refuses" 2 network.tailnet.peers.get
export PATH="$SAVED_PATH"
case_run "dox.diff · --help"                             0 dox.diff.verify --help

######################################################################
# play.fault.verify — its help, each refusal, and one fault a play catches beside one it does not
######################################################################
mkdir -p "$repo/src" "$repo/.play/permanent" "$repo/.agent/repo=.this"
printf 'LIMIT=3\n# a note\n# a note\n' >"$repo/src/limit.sh"
printf '#!/usr/bin/env bash\nsource "$GROVE_SRC/limit.sh"\n[[ "$LIMIT" -eq 3 ]] || { echo "   💥 MalfunctionError: the limit is $LIMIT, want 3"; exit 1; }\necho "   • the limit ✔"\n' >"$repo/.play/permanent/prove.limit.play.sh"
printf '#!/usr/bin/env bash\necho "   💥 MalfunctionError: red from the start"\nexit 1\n' >"$repo/.play/permanent/prove.red.play.sh"
case_run "fault.verify · --help"                         0 play.fault.verify --help
case_run "fault.verify · no --play refuses"              2 play.fault.verify
case_run "fault.verify · a bare --play refuses"          2 play.fault.verify --play
case_run "fault.verify · a play that is not there refuses" 2 play.fault.verify --play prove.absent
case_run "fault.verify · no --fault refuses"             2 play.fault.verify --play prove.limit
case_run "fault.verify · a --fault of two words refuses" 2 play.fault.verify --play prove.limit --fault src/limit.sh LIMIT=3
case_run "fault.verify · a file the copy has not refuses" 2 play.fault.verify --play prove.limit --fault a.txt a b
case_run "fault.verify · a file that is not there refuses" 2 play.fault.verify --play prove.limit --fault src/absent.sh a b
case_run "fault.verify · a text that is not in it refuses" 2 play.fault.verify --play prove.limit --fault src/limit.sh LIMIT=4 LIMIT=9
case_run "fault.verify · a text that is in it twice refuses" 2 play.fault.verify --play prove.limit --fault src/limit.sh '# a note' '# b'
case_run "fault.verify · an unknown option refuses"      2 play.fault.verify --bogus
case_run "fault.verify · a play that is red with no fault refuses" 2 play.fault.verify --play prove.red --fault src/limit.sh LIMIT=3 LIMIT=9
case_run "fault.verify · one caught, one not"            1 play.fault.verify --play prove.limit --fault src/limit.sh LIMIT=3 LIMIT=9 --fault src/limit.sh 'LIMIT=3' 'LIMIT=3 # the same'
claim "fault.verify · it says which was caught, and which was not" test "$(grep -c -e 'caught ✔' -e 'NOT caught' <<<"$OUT")" -eq 2
case_run "fault.verify · each one caught"                0 play.fault.verify --play prove.limit --fault src/limit.sh LIMIT=3 LIMIT=9
claim "fault.verify · the file it broke a copy of is as it was" test "$(head -n 1 "$repo/src/limit.sh")" = LIMIT=3

# shellcheck source=/dev/null
source "$HERE/.play/permanent/play.snap.operations.sh"
play_snap_verify dir="$HERE/.play/permanent/prove.small-skills-snap-what-a-human-reads.snap" name=transcript actual="$transcript" \
  || failed=1

[[ "$failed" -eq 0 ]] && echo "🌲 all claims held ✔"
exit "$failed"
