#!/usr/bin/env bash
######################################################################
# .what = the fixture grove a play backs up: the seams, and one dead grove behind them
#
# .why  = the round trip and each play beside it prove the same promise over the same trees. one
#         home for the fixture, so a new shape lands once and every play meets it
#
# .how  = a play sets HERE, BUNDLE, fixture, and ME, then sources this. it gives back
#         run · status · packs · packs_reset · keep_run, and the paths of the dead grove
#
# guarantee:
#   - the s3 seam is a dir under $fixture; naught reaches a bucket
#   - writes only under $fixture
######################################################################

######################################################################
# the seams — box facts point at the fixture; the bucket is a dir
######################################################################
# shellcheck source=/dev/null
source "$BUNDLE/grove-backup"
# shellcheck source=/dev/null
source "$HERE/.agent/repo=.this/role=any/skills/git.tree.backup.restore.sh"
# shellcheck source=/dev/null
source "$HERE/.agent/repo=.this/role=any/skills/git.tree.backup.get.sh"

BUCKET="$fixture/bucket"
STATE="$fixture/state"
mkdir -p "$BUCKET" "$fixture/etc" "$STATE"
grove_backup_name_file()   { printf '%s' "$fixture/etc/name"; }
grove_backup_bucket_file() { printf '%s' "$fixture/etc/bucket"; }
grove_backup_seat_home()   { printf '%s/%s' "$HOME_ROOT" "$ME"; }
grove_backup_state_dir()   { printf '%s' "$STATE"; }
MACHINE_ID_FILE="$fixture/etc/machine-id"
printf '%s\n' 0123456789abcdef0123456789abcdef >"$MACHINE_ID_FILE"
grove_backup_machine_id_file() { printf '%s' "$MACHINE_ID_FILE"; }

# the disk floor, pinned open: the play must not read this box's own disk as a verdict
GROVE_BACKUP_DISK_FLOOR_KB=0
STUB_CRED=0 STUB_PUT=0 STUB_PUT_LIMIT=-1
STUB_CLASS=STANDARD STUB_RESTORE=None   # an object's storage class, and its thaw state
STUB_LIST=0 STUB_GET=0                  # a nonzero rc for the list or the object read: 3 is a refused grant
STUB_LIST_OLD=0                         # a nonzero rc for the old lane's list alone
grove_backup_s3_whoami() { return "$STUB_CRED"; }
grove_backup_s3_list() {
  local prefix="$1" out="$2" f key
  [[ "$STUB_LIST" -ne 0 ]] && { GROVE_BACKUP_AWS_VERB=s3:ListBucket; return "$STUB_LIST"; }
  # a peer's grant reads the bound alone: its list of the old lane is refused [a007]
  [[ "$STUB_LIST_OLD" -ne 0 && "$prefix" == grove=*/user= ]] && { GROVE_BACKUP_AWS_VERB=s3:ListBucket; return "$STUB_LIST_OLD"; }
  : >"$out"
  while IFS= read -r f; do
    key="${f#"$BUCKET"/}"
    [[ "$key" == "$prefix"* ]] || continue
    printf '%s\t%s\t%s\t%s\n' "$key" "$(date -u -r "$f" +%FT%T+00:00)" "$STUB_CLASS" "$(stat -c %s "$f")" >>"$out"
  done < <(find "$BUCKET" -type f \( -name '*.tar.gz' -o -path '*/freeze=*/*.json' \) | sort)
}
STUB_PREFIXES=0 STUB_THAW=0                # 3: a grant scoped per grove refuses the fleet list, or the thaw (S8)
grove_backup_s3_prefixes() {
  [[ "$STUB_PREFIXES" -ne 0 ]] && { GROVE_BACKUP_AWS_VERB=s3:ListBucket; return "$STUB_PREFIXES"; }
  find "$BUCKET" -mindepth 1 -maxdepth 1 -type d -printf '%f/\n' | sort >"$1"
}
grove_backup_predecessor_file() { printf '%s' "$fixture/etc/predecessor"; }
grove_backup_s3_head() {
  [[ -f "$BUCKET/$1" ]] || return 6
  printf '%s\t%s\t%s\n' "$(cat "$BUCKET/$1.sha")" "$STUB_CLASS" "$STUB_RESTORE" >"$2"
}
grove_backup_s3_put() {
  [[ "$STUB_PUT" -ne 0 ]] && { GROVE_BACKUP_AWS_VERB=s3:PutObject; return "$STUB_PUT"; }
  if [[ "$STUB_PUT_LIMIT" -ge 0 && "$(wc -l <"$fixture/puts" 2>/dev/null || echo 0)" -ge "$STUB_PUT_LIMIT" ]]; then
    GROVE_BACKUP_AWS_ERR="the stub cut the pass"; return 5
  fi
  # logged as its subject: a tree, or the conversation beside it (`<tree>/actors`)
  mkdir -p "$(dirname "$BUCKET/$2")" && cp "$1" "$BUCKET/$2" && printf '%s\n' "$3" >"$BUCKET/$2.sha" \
    && printf '%s\n' "$(grove_backup_key_unit "$2")" >>"$fixture/puts"
}
grove_backup_s3_get()  {
  [[ "$STUB_GET" -ne 0 ]] && { GROVE_BACKUP_AWS_VERB=s3:GetObject; return "$STUB_GET"; }
  cp "$BUCKET/$1" "$2"
}
grove_backup_s3_thaw() { [[ "$STUB_THAW" -ne 0 ]] && { GROVE_BACKUP_AWS_VERB=s3:RestoreObject; return "$STUB_THAW"; }; return 0; }
# the in-bucket copy [a003]: a fresh stamp on the twin, as the real copy takes; its sha kept [i011]
STUB_COPY=0 STUB_COPY_LIMIT=-1          # 3: a refused copy grant · a limit cuts the move short
grove_backup_s3_copy() {
  [[ "$STUB_COPY" -ne 0 ]] && { GROVE_BACKUP_AWS_VERB=s3:CopyObject; return "$STUB_COPY"; }
  if [[ "$STUB_COPY_LIMIT" -ge 0 && "$(wc -l <"$fixture/copies" 2>/dev/null || echo 0)" -ge "$STUB_COPY_LIMIT" ]]; then
    GROVE_BACKUP_AWS_ERR="the stub cut the move"; return 5
  fi
  mkdir -p "$(dirname "$BUCKET/$2")" && cp "$BUCKET/$1" "$BUCKET/$2" && cp "$BUCKET/$1.sha" "$BUCKET/$2.sha" \
    && printf '%s\n' "$2" >>"$fixture/copies"
}

# a count of tree packs, and a hook that edits a tree as it is packed
eval "orig_$(declare -f grove_backup_pack_tree)"
EDIT_DURING_PACK=""   # a path: append to it after each pack, while edits.left > 0
grove_backup_pack_tree() {
  echo x >>"$fixture/packs"
  orig_grove_backup_pack_tree "$@" || return $?
  if [[ -n "$EDIT_DURING_PACK" && -f "$fixture/edits.left" && "$(cat "$fixture/edits.left")" -gt 0 ]]; then
    sleep 0.1
    echo "moved" >>"$EDIT_DURING_PACK"
    echo $(( $(cat "$fixture/edits.left") - 1 )) >"$fixture/edits.left"
  fi
}
# the order a pass takes its subjects in
eval "orig_$(declare -f grove_backup_unit_step)"
grove_backup_unit_step() { printf '%s\n' "$3" >>"$fixture/order"; orig_grove_backup_unit_step "$@"; }
packs() { wc -l <"$fixture/packs" 2>/dev/null || echo 0; }
packs_reset() { : >"$fixture/packs"; : >"$fixture/puts"; : >"$fixture/order"; }

######################################################################
# origin, and the dead grove: one seat, two clones, two worktrees, two home dirs
######################################################################
# .why `gx` and never `g`: the restore skill this play sources owns `g`
gx() { git -c user.name=t -c user.email=t@example.com -c init.defaultBranch=main -c advice.detachedHead=false "$@"; }
origin="$fixture/origin/widget.git"
gx init -q --bare "$origin"

HOME_ROOT="$fixture/dead"
seat="$HOME_ROOT/$ME"
clone="$seat/git/acme/widget"
mkdir -p "$seat/git/acme"
# 🛑 .why here, for every play: a lay writes under $HOME, so a play that left it as it was laid its trees in the
#   real home of whoever ran it
export HOME="$seat"
gx clone -q "$origin" "$clone" 2>/dev/null
printf 'build/\nnode_modules/\n.agent/.actors/\n' >"$clone/.gitignore"
mkdir -p "$clone/src/build"
printf 'tracked\n' >"$clone/src/build/keep.txt"
printf 'readme\n'  >"$clone/README.md"
# a file the repo TRACKS under the conversation dir: work, so it rides in the tree (F8)
tracked_actor_rel=".agent/.actors/a/settings.of.repo.json"
mkdir -p "$clone/${tracked_actor_rel%/*}" && printf '{"repo":1}\n' >"$clone/$tracked_actor_rel"
gx -C "$clone" add .gitignore README.md && gx -C "$clone" add -f src/build/keep.txt "$tracked_actor_rel"
gx -C "$clone" commit -qm base
gx -C "$clone" push -q origin main 2>/dev/null
base_sha="$(gx -C "$clone" rev-parse HEAD)"

# a branch origin held, then dropped by a force-push the dead clone never fetched
gx -C "$clone" checkout -q -b gone && gx -C "$clone" commit -q --allow-empty -m 'on origin, then not'
gx -C "$clone" push -q origin gone 2>/dev/null
gx -C "$clone" checkout -q main
gone_sha="$(gx -C "$clone" rev-parse gone)"
gx -C "$origin" update-ref -d refs/heads/gone

# a branch the live clone will hold too, on a commit of its own: the graft must land it aside
gx -C "$clone" checkout -q -b topic && gx -C "$clone" commit -q --allow-empty -m 'dead topic'
gx -C "$clone" checkout -q main
topic_sha="$(gx -C "$clone" rev-parse topic)"

# work origin never saw
gx -C "$clone" commit -q --allow-empty -m 'main ahead'
mkdir -p "$clone/pkg/build" "$clone/node_modules/dep"
printf 'rebuilt\n' >"$clone/pkg/build/out.js"
printf 'dep\n'     >"$clone/node_modules/dep/index.js"
# a python env, which this clone alone ignores
printf '.venv/\n' >>"$clone/.git/info/exclude"
mkdir -p "$clone/.venv/lib" && printf 'env\n' >"$clone/.venv/lib/site.py"
# scratch, which this clone ignores: `.temp` is a rebuilt dir, so it never rides
printf '.temp/\n.log/\n' >>"$clone/.git/info/exclude"
mkdir -p "$clone/.temp/scratch" && printf 'scratch\n' >"$clone/.temp/scratch/a.log"
# a skill's run output: git ignores it, a run writes it, and no restore needs it
mkdir -p "$clone/.log/skill=run" && printf 'run output\n' >"$clone/.log/skill=run/out.log"
gx -C "$clone" branch feat-x
wt="$seat/git/acme/_worktrees/widget.feat-x"
gx -C "$clone" worktree add -q "$wt" feat-x
gx -C "$wt" commit -q --allow-empty -m 'unpushed one'
gx -C "$wt" commit -q --allow-empty -m 'unpushed two'
printf 'an edit nobody committed\n' >"$wt/draft.md"
printf 'staged copy\n' >"$wt/staged.txt" && gx -C "$wt" add staged.txt
printf 'worktree copy\n' >"$wt/staged.txt"
gx -C "$wt" rm -q README.md
transcript_rel=".agent/.actors/a/brain/.claude/projects/p/s.jsonl"
mkdir -p "$wt/$(dirname "$transcript_rel")"
printf '{"line":1}\n{"line":2,"text":"what we learn from"}\n' >"$wt/$transcript_rel"
# a conversation dir of real weight (deterministic bytes, so each snap reads alike run to run)
seq 1 12000 >"$wt/.agent/.actors/a/brain/history.txt"
# a credential inside a conversation dir: cut by the shapes any unit of plain files is
printf 'TOKEN=fixture\n' >"$wt/.agent/.actors/a/brain/.env"
spike="$seat/git/acme/_worktrees/widget.spike"
gx -C "$clone" worktree add -q --detach "$spike"
gx -C "$spike" commit -q --allow-empty -m 'detached work'
# a worktree git dropped: its dir stays with no `.git`, and its transcript in it
dropped="$seat/git/acme/_worktrees/widget.dropped"
mkdir -p "$dropped/$(dirname "$transcript_rel")"
printf '{"line":1,"text":"a dropped tree still talks"}\n' >"$dropped/$transcript_rel"
# a tree a clone set aside, inside its `.git`, its dir name stamped with an hour
setaside="$clone/.git/tree-del-setaside/widget.old.20261119T063248Z"
mkdir -p "$setaside/$(dirname "$transcript_rel")"
printf '{"line":1,"text":"a set-aside tree still talks"}\n' >"$setaside/$transcript_rel"
printf 'stashed\n' >"$clone/stash-me.txt"
gx -C "$clone" add stash-me.txt && gx -C "$clone" stash -q
# after the stash, which would take it
printf 'tracked, edited\n' >"$clone/src/build/keep.txt"
printf 'dead notes\n' >"$clone/notes.txt"
# the clone's own conversation, which git ignores
mkdir -p "$clone/$(dirname "$transcript_rel")"
printf '{"line":1,"text":"the clone itself talks"}\n' >"$clone/$transcript_rel"
# plaintext credentials a tree holds: loose, inside an untracked dir, and staged
printf 'TOKEN=fixture\n' >"$clone/.env"
mkdir -p "$clone/certs" && printf 'fixture key\n' >"$clone/certs/site.pem" && printf 'keep\n' >"$clone/certs/readme.txt"
printf 'S=fixture\n' >"$wt/.env.local" && gx -C "$wt" add -f .env.local
# a credential by CONTENT, under a name no shape knows; each built at run time, so no
#   scanner reads this play itself as a key
printf -- '-----BEGIN %s PRIVATE KEY-----\nfixture\n' OPENSSH >"$clone/deploy.txt"
printf 'token=ghp_%s\n' "$(printf 'a%.0s' {1..36})" >"$clone/token.txt"
# a transcript that holds a token rides whole: a cut would drop the conversation
mkdir -p "$clone/scratch" && printf '{"text":"ghp_%s"}\n' "$(printf 'b%.0s' {1..36})" >"$clone/scratch/chat.jsonl"

# a repo with no origin at all
solo="$seat/git/acme/solo"
mkdir -p "$solo" && gx -C "$solo" init -q && printf 'solo\n' >"$solo/a.txt" && gx -C "$solo" add a.txt && gx -C "$solo" commit -qm solo
# a file of a shape the cut rules do not name yet: it rides until a rule widens
printf 'keystore\n' >"$solo/store.jks"

# plaintext credentials in the plain-file units: by shape and by content, as a tree holds them
printf 'TOKEN=fixture\n' >"$dropped/.env"
printf 'token=ghp_%s\n' "$(printf 'c%.0s' {1..36})" >"$dropped/notes.txt"
printf 'token=ghp_%s\n' "$(printf 'd%.0s' {1..36})" >"$setaside/notes.txt"

mkdir -p "$seat/.claude/projects/p" "$seat/.rhachet/keyrack/vault/os.direct" "$seat/.rhachet/meter"
printf '{"line":1}\n' >"$seat/.claude/projects/p/session.jsonl"
printf '{"dead":true}\n' >"$seat/.claude/settings.json"
printf 'SECRET\n' >"$seat/.claude/.credentials.json"
printf 'SECRET\n' >"$seat/.rhachet/keyrack/vault/os.direct/keys.json"
printf 'sealed\n' >"$seat/.rhachet/keyrack/host.age"
printf '3\n' >"$seat/.rhachet/meter/uses"
printf 'token=ghp_%s\n' "$(printf 'e%.0s' {1..36})" >"$seat/.rhachet/meter/notes.txt"

printf 'grove-1\n' >"$fixture/etc/name"
printf 'fixture-bucket\n' >"$fixture/etc/bucket"

status() { jq -r "$1" "$STATE/status.json"; }
run() { ( grove_backup_run ) >"$fixture/run.out" 2>&1; }
# .what = keep the agent's own pass text, the one a human reads in the journal, for run.passes.snap
snap_run=""
keep_run() { snap_run+=$'\n'"## $1 ($2)"$'\n'"$(cat "$fixture/run.out")"$'\n'; }
units=8
# the trees with a conversation beside them (the clone and the feat-x worktree): each one file more
talks=2
