#!/usr/bin/env bash
######################################################################
# .what = the pack: every rule that decides what a file of a backup carries
#
# .why a file of its own: one hash of it leads each fingerprint (grove_backup_pack_rules_digest),
#   so an edit here packs each tree once more, and an edit of aught else in the engine packs none
#
# 🛑 .why it calls no function of ours outside itself: a rule that sat elsewhere could change what
#   a pack carries, and the hash would not move, so each quiet tree would keep the old file.
#   `prove.grove-backup-pack-stands-alone` asserts it
#
# .why it is SOURCED, never run: it declares, and acts on naught until a caller asks
######################################################################

######################################################################
# the scope — what a backup carries, and what it must never carry
#
# 🛑 these two lists are CLAMPED to their one source, infra's
#   `GROVE_BACKUP_SCOPE` (`provision/aws.infra/account=camp/grove/groveBackupScope.ts`),
#   by `prove.grove-backup-scope-matches-infra`. an edit here that infra did not
#   make first turns that play red
#
# .why the excludes are PLAINTEXT credentials only
#   - every grove's role reads the bucket, so a plaintext key put there is a key
#     every grove holds. the owner re-fills them after a restore
#   - the keyrack's age-sealed vaults ride along: no private key sits under them
######################################################################
GROVE_BACKUP_SCOPE_DIRS=('~/git' '~/.claude' '~/.rhachet')
GROVE_BACKUP_SCOPE_EXCLUDE=('~/.claude/.credentials.json' '~/.rhachet/keyrack/vault/os.direct/')

# .what = names git ignores, never source, that a clone rebuilds on demand
# .why only where git IGNORES them: a tracked dir named `build` is source, and its
#   uncommitted edits must ride along (inventory b17)
# .why one list, read by ONE function (grove_backup_tree_rebuilt_paths): the pack cuts
#   these paths and the change checks prune them, so a rebuild never repacks a tree
GROVE_BACKUP_REBUILT_DIRS=(node_modules dist build out coverage .next .nuxt .turbo .parcel-cache .cache .temp .log .artifact
                           .venv venv __pycache__ .pytest_cache .mypy_cache .tox target .gradle .terraform)
# the same, by the shape of a file's name: compiled code, which its source makes again
GROVE_BACKUP_REBUILT_FILES=('*.bc' '*.jsc')

# .what = the basename shapes of a plaintext credential, cut from EVERY unit at any depth
# .why a tree unit carries its ignored and untracked files whole, and every grove's role
#   reads the bucket. a grove's trees hold `.env`, `.env.*`, `*.pem`, `*.key`, and `.npmrc`
#   files (measured 2026-11-20). the owner re-derives each through keyrack after a restore
# .note a template edit (`.env.example`) is cut too: the shape cannot tell it from a secret.
#   each cut path is recorded in the unit's manifest, and the restore names it
GROVE_BACKUP_SECRET_SHAPES=(.env '.env.*' .envrc '*.pem' '*.key' '*.p12' '*.pfx' .npmrc .pypirc .netrc .pgpass
                            .git-credentials .dockercfg .credentials.json credentials '*.tfvars' '*.tfstate'
                            '*.tfstate.backup' 'id_rsa*' 'id_ed25519*' 'id_ecdsa*')

# .what = the content of a plaintext credential, whatever its name: a private key, or a
#   token whose prefix its issuer fixed. a file that holds one is cut as a shape is
# .why a name is a guess at content; a key pasted into `notes.txt` rides by name alone
# .note a `.jsonl` transcript is never scanned: a cut would drop a whole conversation,
#   the very work the wish keeps. that residual is named in the vision's b18
GROVE_BACKUP_SECRET_CONTENT='-----BEGIN ([A-Z]+ )?PRIVATE KEY-----|ghp_[A-Za-z0-9]{36}|github_pat_[A-Za-z0-9_]{60,}|gh[osu]_[A-Za-z0-9]{36}|AKIA[0-9A-Z]{16}|sk-ant-[A-Za-z0-9_-]{20,}|xox[abpr]-[A-Za-z0-9-]{10,}'

# .what = the free space a stage or a lay must leave on its disk, after its own bytes
# .why the stage sits on the disk the clones live on; a full disk breaks every clone,
#   which costs far more than one unit that waits a pass
# .why a SIZE and never a percent: the guard asks whether THIS unit's bytes fit, so a
#   quiet unit, which stages naught, is never refused — and a 90%-used disk with 200 GiB
#   free stages as it should. the near-full disk is exactly where a pass must go on
GROVE_BACKUP_DISK_FLOOR_KB=$((2 * 1024 * 1024))

# .what = may <need kb> more land on the disk that holds <dir>, and still leave the floor?
# rc 0 = yes · 1 = no (GROVE_BACKUP_DISK_WHY)
grove_backup_disk_fits() {
  local dir="$1" need="${2:-0}" avail
  avail="$(df -Pk "$dir" 2>/dev/null | awk 'NR == 2 { print $4 }')"
  if [[ -z "$avail" ]]; then GROVE_BACKUP_DISK_WHY="df could not read the disk of $dir"; return 1; fi
  (( avail - need >= GROVE_BACKUP_DISK_FLOOR_KB )) && return 0
  GROVE_BACKUP_DISK_WHY="$((avail / 1024)) MiB free; this needs $((need / 1024)) MiB and keeps $((GROVE_BACKUP_DISK_FLOOR_KB / 1024)) MiB free"
  return 1
}

# .what = the kb a unit's files hold: <path>, and the NUL-separated list of paths under it in <list>
grove_backup_files_kb() {
  local path="$1" list="$2"
  [[ -s "$list" ]] || { printf '0'; return 0; }
  (cd "$path" && du -ck --files0-from="$list" 2>/dev/null) | tail -n 1 | cut -f1
}

# .what = the tree unit format: its version, and the git dir entries its checkout carries
# .why declared ONCE, here: the pack writes them and git.tree.backup.restore reads them,
#   and both source this file — so the writer and the reader can never drift apart
# .what v4 = a tree's contribution carries no untracked or ignored path under `.agent/.actors`: the
#   clones' conversations ride in a file of their own beside it (GROVE_BACKUP_CONVERSATION_DIR_REL), so
#   an append never repacks the tree. a path git TRACKS there is work, and rides with the tree (F8)
GROVE_BACKUP_UNIT_VERSION=4
GROVE_BACKUP_UNIT_GIT_STATE=(HEAD index ORIG_HEAD MERGE_HEAD MERGE_MSG CHERRY_PICK_HEAD rebase-merge rebase-apply)
GROVE_BACKUP_UNIT_GIT_STATE_MORE=()

# .what = the dir of a tree whose untracked paths ride as its conversation, apart from its contribution
# .why declared once: the pack cuts it, the change checks prune it, the conversation's pack reads it,
#   and the restore lays it — four readers of one fact
GROVE_BACKUP_CONVERSATION_DIR_REL=.agent/.actors

# 🛑 .what = every unit version this restore reads — the version a pass writes, and each before it
# .why an object never expires, and a dead grove's agent can never be upgraded: the objects
#   it wrote are all a restore will ever get. so a version bump ADDS a version here and keeps
#   every prior reader, and each version holds a golden object the round trip restores
#   (`prove.grove-backup-round-trip.golden/`) — a reader that drops one turns that play red
GROVE_BACKUP_UNIT_VERSIONS_READ=(2 3 4)

# .what = one hash of every rule that decides what a pack carries: the unit version, the
#   scope excludes, the rebuilt dirs, and both credential cuts
# 🛑 .why the mark holds it: a quiet unit is never packed again, so a widened cut list would
#   reach only the units that change, and every quiet tree would keep, as its latest object,
#   the file the new rule cuts. a mark made under other rules is no quiet mark, so each unit
#   packs once under the new rules; one whose bytes did not change is put no more
# 🛑 .why the code is hashed as this FILE's text: every rule a pack or its admit leans on lives
#   here, and a member chosen by name or prefix is a proxy that is too wide on one side (a
#   glyph edit) and too narrow on the other (an admit edit leaves each quiet unit ✓ on an
#   object the restore now refuses). an edit here repacks each unit once: idle cpu, where a
#   missed repack keeps a cut file on every quiet unit. it fails toward the repack
# .why the lists' live values ride beside the text: a caller that widens one at run time (a
#   play, or the agent) is a new rule too
GROVE_BACKUP_LIB_FILE="$(realpath -- "${BASH_SOURCE[0]}")"
grove_backup_pack_rules_digest() {
  {
    cat -- "$GROVE_BACKUP_LIB_FILE" || return 1
    printf '%s\0' -- "$GROVE_BACKUP_UNIT_VERSION" "${GROVE_BACKUP_SCOPE_EXCLUDE[@]}" -- "${GROVE_BACKUP_REBUILT_DIRS[@]}" \
      -- "${GROVE_BACKUP_REBUILT_FILES[@]}" -- "${GROVE_BACKUP_SECRET_SHAPES[@]}" -- "$GROVE_BACKUP_SECRET_CONTENT" -- "${GROVE_BACKUP_UNIT_GIT_STATE[@]}" --
  } | sha256sum | cut -c1-16
}

# .what = does this restore read unit version <v>? rc 0 = yes
grove_backup_unit_version_is_read() {
  local v
  for v in "${GROVE_BACKUP_UNIT_VERSIONS_READ[@]}"; do [[ "$1" == "$v" ]] && return 0; done
  return 1
}

# .why a stamp to the nanosecond: an edit in the same second as a pack start, but
#   before it, must never read as newer than the pack
grove_backup_now_precise() { date -u +%s.%N; }

# .what = the first line of tar's own messages on stdin, without tar's `tar: ` lead (the caller says `tar failed:`)
grove_backup_tar_line() { local l; l="$(head -n 1)"; printf '%s' "${l#tar: }"; }

# .what = how a kind rides: `tree` (a clone or a worktree, with its git state) or `files`
#   (a home dir, an orphan, a set-aside: plain files alone)
# .why ONE map, read by the agent's pack and the restore's lay, so a new kind is named once
grove_backup_unit_class() {
  case "$1" in
    clone|worktree) printf tree ;;
    *) printf files ;;
  esac
}

######################################################################
# 🛑 a unit is UNTRUSTED input
#
# .why every grove's role may write every grove's prefix (infra's grant, F8), so a key
#   or a manifest in the bucket may come from any box, a hostile one included. a restore
#   validates what a unit names before it lays one byte: its id, every field of it, and
#   each repo config key, so no unit can lay outside `~/git` or `~/<scope dir>`, or set a
#   git key that runs a command
######################################################################

# a unit id field: a plain name, never `.` or `..`, never one of the walk's own dirs
GROVE_BACKUP_UNIT_FIELD_PATTERN='^[A-Za-z0-9._@+-]+$'

# .what = is <value> safe as one path segment of a unit's target? rc 0 = yes
grove_backup_unit_field_is_valid() {
  [[ "$1" =~ $GROVE_BACKUP_UNIT_FIELD_PATTERN ]] || return 1
  [[ "$1" != . && "$1" != .. && "$1" != _worktrees && "$1" != _setaside ]]
}

# .what = is <name> a home dir the backup holds (`~/git` rides as trees, never as home)?
grove_backup_home_is_in_scope() {
  local name="$1" d
  [[ "$name" != git ]] || return 1
  for d in "${GROVE_BACKUP_SCOPE_DIRS[@]}"; do [[ "${d#\~/}" == "$name" ]] && return 0; done
  return 1
}

# .what = is <unit> one of the five shapes a pass writes, each field plain? rc 0 = yes
grove_backup_unit_is_valid() {
  local unit="$1" seg
  local -a segs
  [[ "$unit" =~ ^user=[^/]+/home=[^/]+$ \
     || "$unit" =~ ^user=[^/]+/org=[^/]+/orphan=[^/]+$ \
     || "$unit" =~ ^user=[^/]+/org=[^/]+/repo=[^/]+/setaside=[^/]+$ \
     || "$unit" =~ ^user=[^/]+/org=[^/]+/repo=[^/]+/tree=[^/]+(/actors)?$ ]] || return 1
  IFS=/ read -r -a segs <<<"$unit"
  for seg in "${segs[@]}"; do grove_backup_unit_field_is_valid "${seg#*=}" || return 1; done
  [[ "$unit" == */home=* ]] && { grove_backup_home_is_in_scope "${unit##*/home=}" || return 1; }
  return 0
}

# .what = may a repo config key ride in a unit, and be set by a restore? rc 0 = yes
# .why only the upstream and remote facts a clone needs. a key such as `core.sshCommand`,
#   `core.fsmonitor`, `alias.*`, or `remote.*.uploadpack` runs a command on the next git
#   act, so the pack never writes one and the restore never sets one. `remote.*.push` is
#   not carried: a `+` refspec there turns the human's next push into a force-push
grove_backup_config_key_is_carried() {
  local key="${1,,}"
  [[ "$key" =~ ^branch\..+\.(remote|merge|pushremote|rebase|description)$ ]] && return 0
  [[ "$key" =~ ^remote\..+\.(url|pushurl|fetch|tagopt|prune)$ ]]
}

# .what = is <url> a plain git url — a scheme a clone reads as data, no whitespace? rc 0 = yes
# .why `ext::` runs a command, and a url with a space or newline is no url a pass wrote
# .why the scp form must open with a plain user, so no url reads as a flag (`-u…`)
grove_backup_url_is_plain() {
  [[ -n "$1" && "$1" =~ ^(https?://|ssh://|git://|file://|/|[A-Za-z0-9._][A-Za-z0-9._-]*@[A-Za-z0-9.-]+:) && "$1" != *[[:space:]]* ]]
}

# .what = may this key, with this VALUE, be set by a restore? rc 0 = yes
#   usage: grove_backup_config_entry_is_carried <key> <value> <the unit's origin, or empty>
# 🛑 .why an allowed key with a forged value still redirects the human: `remote.origin.url`
#   pointed elsewhere sends the next push there, and a `branch.*.remote` that is a url does
#   the same. so the origin's url must equal the unit's own origin, and each other value
#   must have the one shape a pass writes
grove_backup_config_entry_is_carried() {
  local key="${1,,}" value="$2" origin="$3"
  grove_backup_config_key_is_carried "$key" || return 1
  [[ "$value" != *$'\n'* ]] || return 1
  case "$key" in
    remote.origin.url|remote.origin.pushurl) [[ -n "$origin" && "$value" == "$origin" ]] ;;
    remote.*.url|remote.*.pushurl) grove_backup_url_is_plain "$value" ;;
    remote.*.fetch) [[ "$value" =~ ^\+?refs/[^:[:space:]]+:refs/remotes/[^[:space:]]+$ && "$value" != *..* ]] ;;
    remote.*.tagopt) [[ "$value" =~ ^--(no-)?tags$ ]] ;;
    remote.*.prune) [[ "$value" =~ ^(true|false)$ ]] ;;
    branch.*.remote|branch.*.pushremote) [[ "$value" == . ]] || grove_backup_unit_field_is_valid "$value" ;;
    branch.*.merge) [[ "$value" =~ ^refs/heads/[^[:space:]]+$ && "$value" != *..* ]] ;;
    branch.*.rebase) [[ "$value" =~ ^(true|false|merges|interactive)$ ]] ;;
    branch.*.description) return 0 ;;
    *) return 1 ;;
  esac
}

# .what = may a unit lay or delete <rel> inside its tree? rc 0 = yes
# .why a path is untrusted as an id is: `../` would leave the tree, and a top `.git/`
#   would set config or arm a hook past the allowlist above
grove_backup_unit_rel_is_valid() {
  local rel="$1" seg
  local -a segs
  [[ -n "$rel" && "$rel" != /* && "$rel" != *$'\n'* ]] || return 1
  IFS=/ read -r -a segs <<<"$rel"
  [[ "${segs[0]}" != .git ]] || return 1
  for seg in "${segs[@]}"; do [[ "$seg" != .. ]] || return 1; done
  return 0
}

# .what = is <ref> one a unit keeps — HEAD, the stash, or a plain branch or tag? rc 0 = yes
# 🛑 .why a ref reaches git as an argument (`fetch origin <sha>`, `update-ref <ref>`), and a
#   field shaped `--upload-pack=…` would read as an option that runs a command. so each
#   component is plain: no `-` or `.` at its head, no `..`, no byte git's ref grammar
#   forbids, and no control byte, which would also print raw to the human's terminal
grove_backup_unit_ref_is_valid() {
  local ref="$1" name seg
  local -a segs
  [[ "$ref" == HEAD || "$ref" == refs/stash ]] && return 0
  [[ "$ref" =~ ^refs/(heads|tags)/(.+)$ ]] || return 1
  name="${BASH_REMATCH[2]}"
  [[ "$name" != *[[:cntrl:][:space:]~^:?*\[\\]* && "$name" != *..* && "$name" != *@\{* ]] || return 1
  [[ "$name" != */ && "$name" != *. && "$name" != *.lock ]] || return 1
  IFS=/ read -r -a segs <<<"$name"
  for seg in "${segs[@]}"; do [[ -n "$seg" && "$seg" != -* && "$seg" != .* ]] || return 1; done
  return 0
}

# .what = does a unit's refs.txt hold only "<sha> <ref>" lines a pass writes? rc 0 = yes;
#   else rc 1 and GROVE_BACKUP_UNIT_WHY names the fault
# .why every lay step reads this file, so it is admitted whole, once, before any of them
grove_backup_unit_refs_are_valid() {
  local refs="$1" line
  [[ -f "$refs" ]] || { GROVE_BACKUP_UNIT_WHY="it holds no refs.txt"; return 1; }
  while IFS= read -r line || [[ -n "$line" ]]; do
    [[ "$line" =~ ^[0-9a-f]{40}([0-9a-f]{24})?\ ([^ ]+)$ ]] \
      || { GROVE_BACKUP_UNIT_WHY="a line of refs.txt is no '<sha> <ref>' pair"; return 1; }
    grove_backup_unit_ref_is_valid "${BASH_REMATCH[2]}" \
      || { GROVE_BACKUP_UNIT_WHY="refs.txt names a ref no pass writes (a '-' or '.' at a part's head, '..', or a control byte)"; return 1; }
  done <"$refs"
  return 0
}

# .what = is the checkout's HEAD file absent, a commit id, or `ref: ` a valid branch? rc 0 = yes
grove_backup_unit_head_is_valid() {
  local file="$1" line
  [[ -f "$file" ]] || return 0
  # a HEAD no read can open is its own why: head's raw stderr would break the tree a human reads
  line="$(head -c 4096 "$file" 2>/dev/null)" \
    || { GROVE_BACKUP_UNIT_WHY="its checkout HEAD cannot be read"; return 1; }
  [[ "$line" =~ ^[0-9a-f]{40}([0-9a-f]{24})?$ ]] && return 0
  [[ "$line" =~ ^ref:\ (refs/heads/.+)$ ]] && grove_backup_unit_ref_is_valid "${BASH_REMATCH[1]}" && return 0
  GROVE_BACKUP_UNIT_WHY="its checkout HEAD is neither a commit id nor a branch"
  return 1
}

# .what = does a unit's .grove-backup hold only plain files and dirs? rc 0 = yes;
#   else rc 1 and GROVE_BACKUP_UNIT_WHY names the first member at fault
# 🛑 .why every step that reads a member there (`[[ -f ]]`, `cp`, `install`, a `while read`)
#   follows a link, so a member planted as a link to ~/.ssh would copy camper's keys into the
#   clone, and the next pass would carry them to the bucket. a pass writes no link there:
#   the writer copies each hook's and exclude's CONTENT. so the type is asked once, here
grove_backup_unit_members_are_plain() {
  local gb="$1" bad
  # absent: naught to follow (a tree unit's manifest is asked for before this)
  [[ -e "$gb" || -L "$gb" ]] || return 0
  [[ -d "$gb" && ! -L "$gb" ]] || { GROVE_BACKUP_UNIT_WHY="its .grove-backup is no plain dir"; return 1; }
  bad="$(cd "$gb" && find . -mindepth 1 ! -type f ! -type d -print -quit)"
  [[ -z "$bad" ]] && return 0
  # printed, so a byte outside a plain path's charset prints as `?`, never raw
  bad="${bad#./}"
  GROVE_BACKUP_UNIT_WHY="its .grove-backup/${bad//[^A-Za-z0-9._\/-]/?} is a link or a special file, and a restore would follow it"
  return 1
}

# .what = does an unpacked tree unit name only what a pass writes? rc 0 = yes;
#   else rc 1 and GROVE_BACKUP_UNIT_WHY names the first field at fault
# .why the manifest drives a clone, a checkout, and each delete; every field is checked
#   before a byte lays, as the unit id is
grove_backup_unit_manifest_is_valid() {
  local u="$1" rel
  [[ -d "$u" ]] || { GROVE_BACKUP_UNIT_WHY="it did not unpack"; return 1; }
  grove_backup_unit_members_are_plain "$u/.grove-backup" || return 1
  grove_backup_unit_meta_is_valid "$u/.grove-backup/meta.json" || return 1
  grove_backup_unit_refs_are_valid "$u/.grove-backup/refs.txt" || return 1
  grove_backup_unit_head_is_valid "$u/.grove-backup/checkout/HEAD" || return 1
  while IFS= read -r -d '' rel; do
    grove_backup_unit_rel_is_valid "${rel#./}" || { GROVE_BACKUP_UNIT_WHY="a file it lays reaches .git, or its name holds a newline"; return 1; }
  done < <(cd "$u" && find . -mindepth 1 -path ./.grove-backup -prune -o -print0)
  return 0
}

# 🛑 .what = the ONE admit: does an unpacked unit of <class> (tree | files) contain only
#   what a pass writes? rc 0 = yes; else rc 1 and GROVE_BACKUP_UNIT_WHY names the first fault
# .why the reader calls it on what it fetched, and the writer calls it on what it is about
#   to put — its own tar, unpacked — so both ask one question of one set. a writer check of
#   any other set (a file list whose dirs stand for their members, a path joined by hand)
#   can pass where the reader refuses, and a ✓ would stand on a unit that cannot come back
grove_backup_unit_admit() {
  local u="$1" class="$2" rel
  [[ "$class" == tree ]] && { grove_backup_unit_manifest_is_valid "$u"; return; }
  [[ -d "$u" ]] || { GROVE_BACKUP_UNIT_WHY="it did not unpack"; return 1; }
  grove_backup_unit_members_are_plain "$u/.grove-backup" || return 1
  while IFS= read -r -d '' rel; do
    grove_backup_unit_rel_is_valid "${rel#./}" && continue
    GROVE_BACKUP_UNIT_WHY="a file it lays reaches .git, or its name holds a newline"
    return 1
  done < <(cd "$u" && find . -mindepth 1 -print0)
  return 0
}

# .what = remove each <path> whole, even where a member dir denies its owner write
# rc 0 = each is gone · 1 = one survived, named on stderr
# .why a unit may hold a 0555 or 0000 dir, which `rm -rf` alone cannot empty: its scratch would
#   survive, and the next unit's scratch at that path would fail on every pack, run after run.
#   `chmod -R` follows no link it meets, so it changes naught outside <path>
grove_backup_scratch_clear() {
  local p
  for p in "$@"; do
    [[ -e "$p" || -L "$p" ]] || continue
    [[ -d "$p" && ! -L "$p" ]] && chmod -R u+rwX -- "$p" 2>/dev/null
    rm -rf -- "$p"
    [[ -e "$p" || -L "$p" ]] && { echo "💥 MalfunctionError: the scratch $p could not be removed" >&2; return 1; }
  done
  return 0
}

# .what = the writer's half of the admit: unpack the tar it is about to put, into a scratch
#   dir, and ask grove_backup_unit_admit of exactly what the restore would read
# usage: grove_backup_pack_admit <tar, or tar.gz> <scratch dir> <class>
# rc 0 = admitted · 2 = refused or unread, GROVE_BACKUP_PACK_WHY names it
grove_backup_pack_admit() {
  local tarball="$1" scratch="$2" class="$3" rc
  grove_backup_scratch_clear "$scratch" && mkdir -p "$scratch" \
    || { GROVE_BACKUP_PACK_WHY="the admit dir could not be made"; return 2; }
  tar -xf "$tarball" -C "$scratch" 2>"$scratch.err" \
    || { GROVE_BACKUP_PACK_WHY="its own tar did not unpack: $(head -n 1 "$scratch.err")"; grove_backup_scratch_clear "$scratch" "$scratch.err"; return 2; }
  grove_backup_unit_admit "$scratch" "$class"
  rc=$?
  grove_backup_scratch_clear "$scratch" "$scratch.err" \
    || { GROVE_BACKUP_PACK_WHY="its admit scratch could not be removed: $scratch"; return 2; }
  [[ "$rc" -eq 0 ]] && return 0
  GROVE_BACKUP_PACK_WHY="a restore would refuse this subject: $GROVE_BACKUP_UNIT_WHY"
  return 2
}

# .what = the manifest's own fields, alone (part of grove_backup_unit_admit)
grove_backup_unit_meta_is_valid() {
  local meta="$1" v rel
  v="$(jq -r '.head_sha // ""' "$meta")"
  [[ -z "$v" || "$v" =~ ^[0-9a-f]{40}([0-9a-f]{24})?$ ]] || { GROVE_BACKUP_UNIT_WHY="head_sha is no commit id"; return 1; }
  v="$(jq -r '.head_ref // ""' "$meta")"
  # one ref grammar for every field that reaches git: refs.txt's, held to a branch
  [[ -z "$v" ]] || { [[ "$v" == refs/heads/* ]] && grove_backup_unit_ref_is_valid "$v"; } \
    || { GROVE_BACKUP_UNIT_WHY="head_ref is no branch ref"; return 1; }
  v="$(jq -r '.origin // ""' "$meta")"
  [[ -z "$v" ]] || grove_backup_url_is_plain "$v" || { GROVE_BACKUP_UNIT_WHY="origin is no plain git url"; return 1; }
  while IFS= read -r -d '' rel; do
    grove_backup_unit_rel_is_valid "$rel" || { GROVE_BACKUP_UNIT_WHY="a delete leaves the tree or reaches .git"; return 1; }
  done < <(jq -j '.deletes[]? | (., "\u0000")' "$meta")
  return 0
}

# .what = does <path>'s basename match a secret shape? (for a copy made outside tar)
grove_backup_name_is_secret_shaped() {
  local base="${1##*/}" shape
  for shape in "${GROVE_BACKUP_SECRET_SHAPES[@]}"; do
    # shellcheck disable=SC2053 # the shape is a glob, matched on purpose
    [[ "$base" == $shape ]] && return 0
  done
  return 1
}

# .what = the find(1) terms that pass each dir a tree never carries, each led by `-o`
# usage: grove_backup_find_terms_of_rebuilt <root> [<rebuilt>]
#   <rebuilt> = the NUL list of grove_backup_tree_rebuilt_paths; only its dirs (an end `/`) are named,
#   since its files may be thousands, more than one argv can carry. with no list, the unit is plain
#   files, and each `node_modules` is passed by its name
# .why each glob byte is escaped: find reads `-path` as a glob, so a dir named `[id]` would match no
#   path, and its install would be watched and scanned as if it rode
grove_backup_find_terms_of_rebuilt() {
  local root="$1" rebuilt="${2:-}" rel
  [[ -n "$rebuilt" ]] || { printf '%s\0' -o -name node_modules; return 0; }
  root="$(sed 's/[][*?\\]/\\&/g' <<<"$root")"
  sed -z -n '/\/$/ { s#/$##; s/[][*?\\]/\\&/g; p }' "$rebuilt" \
    | while IFS= read -r -d '' rel; do printf '%s\0' -o -path "$root/$rel"; done
}

# .what = a NUL list of `<root>/<path>` on stdin, less each FILE a tree never carries (the dirs are
#   passed by the terms above) → NUL-separated, sorted
grove_backup_less_rebuilt_files() {
  local root="$1" rebuilt="${2:-}"
  [[ -n "$rebuilt" ]] || { cat; return 0; }
  LC_ALL=C sort -z | LC_ALL=C comm -z -23 - <(while IFS= read -r -d '' rel; do [[ "$rel" == */ ]] || printf '%s\0' "$root/$rel"; done <"$rebuilt" | LC_ALL=C sort -z)
}

# .what = the paths of a tree unit that hold a plaintext credential, by shape or by content
# usage: grove_backup_tree_secret_cuts <path> <files> <out> [<rebuilt>]
#   in:  <path>, and the NUL-separated list of what the unit carries (a dir stands for all under it)
#        <rebuilt>, a tree's own list of what never rides (none for a unit of plain files)
#   out: tree-relative paths, NUL-separated, into <out> — the pack cuts each, the manifest names each
# .why the list is computed, never left to tar's own excludes: a cut tar makes silently is a
#   cut no restore can name, and an edit to a tracked `.npmrc` would vanish with no word
grove_backup_tree_secret_cuts() {
  local path="$1" files="$2" out="$3" rebuilt="${4:-}" rel
  local -a prune
  : >"$out"
  [[ -s "$files" ]] || return 0
  mapfile -d '' -t prune < <(printf '%s\0' -name .git; grove_backup_find_terms_of_rebuilt . "$rebuilt")
  (cd "$path" && while IFS= read -r -d '' rel; do
      find "./$rel" \( "${prune[@]}" \) -prune -o \( -type f -o -type l \) -print0 2>/dev/null
    done <"$files") | grove_backup_less_rebuilt_files . "$rebuilt" >"$out.all"

  # by shape
  while IFS= read -r -d '' rel; do
    rel="${rel#./}"
    grove_backup_name_is_secret_shaped "$rel" && printf '%s\0' "$rel"
  done <"$out.all" >"$out"

  # by content: each plain file the shapes left, never a transcript (see GROVE_BACKUP_SECRET_CONTENT)
  (cd "$path" && while IFS= read -r -d '' rel; do
      rel="${rel#./}"
      [[ -f "$rel" && ! -L "$rel" && "$rel" != *.jsonl ]] || continue
      grove_backup_name_is_secret_shaped "$rel" && continue
      printf '%s\0' "$rel"
    done <"$out.all" | xargs -0 -r grep -lIZE -m 1 --no-messages -e "$GROVE_BACKUP_SECRET_CONTENT" --) >>"$out"
  rm -f "$out.all"
  return 0
}

# .what = cut each file of a stage dir whose content holds a credential; prints each cut,
#   NUL-separated, behind <prefix>
# usage: grove_backup_staged_secret_cuts <stage dir> [<prefix the manifest names it by>]
# .why every lane a pass copies outside tar is cut alike: the staged copies, and the repo
#   lane (its hooks, its exclude, its config), so a token in a hook never rides
grove_backup_staged_secret_cuts() {
  local staged="$1" prefix="${2:-}" rel
  [[ -d "$staged" ]] || return 0
  (cd "$staged" && grep -rlIZE -m 1 --no-messages -e "$GROVE_BACKUP_SECRET_CONTENT" -- .) \
    | while IFS= read -r -d '' rel; do
        rm -f -- "$staged/${rel#./}" && printf '%s%s\0' "$prefix" "${rel#./}"
      done
  return 0
}

######################################################################
# .what = git, as the agent runs it on a tree
#
# .why `safe.directory=*`: a clone restored from another box or seat may carry
#   another owner, and git refuses it as "dubious ownership" without it
# .why `core.quotepath=off`: a path with a byte above 0x7f prints raw, so a list
#   read back with `-z` names the file that is there
# .why `GIT_OPTIONAL_LOCKS=0`: a read such as `diff` or `status` may refresh the index
#   and so take `index.lock`; on a live clone that lock would fail a clone's own git
#   act mid-pass. the backup only reads, so it never takes a lock it can skip
# .why `core.fsmonitor=false`: a repo's config may name a command there, and each `status`
#   would run it — as us, in a tree we only read — and then trust its word on what changed
######################################################################
grove_backup_git() {
  local path="$1"
  shift
  GIT_OPTIONAL_LOCKS=0 git -c safe.directory='*' -c core.quotepath=off -c core.fsmonitor=false -C "$path" "$@"
}

# .what = a url with its credential stripped, so none lands in a unit
# .why by scheme: an http or git url's user is a token in disguise, so all of `user:secret@`
#   goes; an ssh url's user is the login a clone needs (`ssh://git@host/…`), so only the
#   `:secret` beside it goes
grove_backup_url_clean() {
  case "$1" in
    ssh://*|git+ssh://*|ssh+git://*) printf '%s' "$1" | sed -E 's#^([a-z+]+://[^/@:]*):[^/@]*@#\1@#' ;;
    *) printf '%s' "$1" | sed -E 's#^([a-z+]+://)[^/@]*@#\1#' ;;
  esac
}

######################################################################
# .what = the unit-relative paths of each scope exclude that falls inside <path>, one per line
######################################################################
grove_backup_scope_excludes_in() {
  local home="$1" path="$2" ex abs
  for ex in "${GROVE_BACKUP_SCOPE_EXCLUDE[@]}"; do
    abs="$home/${ex#\~/}"
    abs="${abs%/}"
    [[ "$abs" == "$path"/* ]] && printf '%s\n' "${abs#"$path"/}"
  done
  return 0
}

######################################################################
# .what = the paths of a FILES unit (a home dir, an orphan, a set-aside) that hold a
#   plaintext credential, by shape or by content → unit-relative, NUL-separated, into <out>
#
# 🛑 .why the SAME cut a tree unit makes: an orphan carries every file it holds, tracked
#   ones too, and every grove's role reads the bucket. a token pasted into `notes.txt` in a
#   dropped worktree is the case a shape alone misses (inventory b18: U=any)
# .why a scope exclude is left out of the list: it never rides, so the manifest need not
#   name the files inside it (the plaintext vault among them)
######################################################################
grove_backup_files_secret_cuts() {
  local home="$1" path="$2" out="$3" rel ex
  local -a scoped
  mapfile -t scoped < <(grove_backup_scope_excludes_in "$home" "$path")
  (cd "$path" && find . -mindepth 1 -maxdepth 1 ! -name .git ! -name node_modules -printf '%P\0') >"$out.top"
  grove_backup_tree_secret_cuts "$path" "$out.top" "$out.raw"
  while IFS= read -r -d '' rel; do
    for ex in "${scoped[@]}"; do [[ "$rel" == "$ex" || "$rel" == "$ex"/* ]] && continue 2; done
    printf '%s\0' "$rel"
  done <"$out.raw" | LC_ALL=C sort -zu >"$out"
  rm -f "$out.top" "$out.raw"
}

######################################################################
# .what = the tar flags that cut what a FILES unit must not carry, one per line
#
#   - `node_modules` at any depth: rebuilt by an install, never work
#   - each scope exclude that falls inside this unit, ANCHORED at its root, so
#     `~/.claude/.credentials.json` cuts that one file and no file of that name
#     deeper down
#   - a top-level `.git`: a files unit holds no git state, and the restore refuses one,
#     since an orphan lands where the walk reads `.git` as a repo (see grove_backup_lay_unit_open)
#   - each credential cut in <cuts>, by its exact path: a shape glob would also cut a dir
#     by its name
######################################################################
grove_backup_pack_excludes() {
  local home="$1" path="$2" cuts="$3" rel
  printf '%s\n' --no-anchored --exclude=node_modules --anchored --exclude=./.git
  while IFS= read -r -d '' rel; do printf -- '--exclude=./%s\n' "$rel"; done <"$cuts"
  while IFS= read -r rel; do printf -- '--exclude=./%s\n' "$rel"; done < <(grove_backup_scope_excludes_in "$home" "$path")
}

######################################################################
# .what = the top-most path under <path> whose name a restore cannot lay → unit-relative,
#   NUL-separated, on stdout; each named once on stderr as a ⚠️
#
# 🛑 .why cut the one name, never fail the unit: a restore refuses a unit that lays a name
#   with a newline (grove_backup_unit_rel_is_valid), so the old pass failed the WHOLE tree,
#   every pass, over one stray temp file — and its unpushed work rode out on no pass at all
# .why `-prune` at the match: a dir so named is cut whole, so no name below it need be asked
# .why each is printed with every odd byte as `?`: the raw name would break the line a human reads
# usage: grove_backup_unlayable_cuts <path> <label> [<rebuilt>]   (<rebuilt>, as the secret cuts take it)
######################################################################
grove_backup_unlayable_cuts() {
  local path="$1" label="$2" rebuilt="${3:-}" rel odd
  local -a prune
  mapfile -d '' -t prune < <(printf '%s\0' -path ./.git; grove_backup_find_terms_of_rebuilt . "$rebuilt")
  # a tab splits a tab-separated record, so a name with one is as unlayable as a name with a newline
  (cd "$path" && find . -mindepth 1 \( "${prune[@]}" \) -prune \
    -o \( -name $'*\n*' -o -name $'*\t*' \) -prune -printf '%P\0' 2>/dev/null) \
    | while IFS= read -r -d '' rel; do
        printf '%s\0' "$rel"
        odd="a newline"
        [[ "$rel" != *$'\n'* ]] && odd="a tab"
        echo "   ⚠️ $label · '$(printf '%s' "$rel" | tr '\n' '?' | tr -c '[:print:]' '?')' has $odd in its name; it cannot be laid back whole, so it does not ride" >&2
      done
}

######################################################################
# .what = did tar fail only because files it was told to read are gone since it was told?
#   rc 0 = yes, each named once on stderr as a ⚠️ · 1 = some other fault, or a path still there
#
# .why a busy tree deletes as it is read: a test removes its temp file, a build swaps its dir.
#   tar lists it, the file goes, tar exits 2 on "Cannot stat". that file is no longer work, so
#   it is no fault; one retry raced the same churn and lost, again and again (📜 2026-11-26)
# 🛑 .why each path is asked of the disk, never taken from the message: a file still present
#   that tar could not stat (a denied read) is a real fault, and stays one
######################################################################
grove_backup_tar_err_is_vanish() {
  local base="$1" errf="$2" label="$3" line p
  local -a gone=()
  while IFS= read -r line || [[ -n "$line" ]]; do
    [[ -z "$line" || "$line" == "tar: "*" with failure status due to previous errors" ]] && continue
    [[ "$line" == *": file changed as we read it" || "$line" == *": "[Ff]"ile removed before we read it" ]] && continue
    [[ "$line" =~ ^tar:\ (.+):\ Cannot\ (stat|open):\ No\ such\ file\ or\ directory$ ]] || return 1
    p="${BASH_REMATCH[1]#./}"
    [[ -e "$base/$p" || -L "$base/$p" ]] && return 1
    gone+=("$p")
  done <"$errf"
  [[ "${#gone[@]}" -gt 0 ]] || return 1
  for p in "${gone[@]}"; do echo "   ⚠️ $label · $p was deleted as it was read; it rides the next pass if it returns" >&2; done
  return 0
}

######################################################################
# the change check — a quiet unit costs a metadata read, never a pack
######################################################################

# .what = one line that moves whenever a tree's git state moves: its local refs,
#         its HEAD, its index, its reflog, a rebase or merge mid-flight, and the repo
#         state the unit carries (config, info/exclude, hooks)
# .why remote refs are left out: a fetch moves them and changes no work here
grove_backup_tree_fingerprint() {
  local path="$1" gd cd
  gd="$(grove_backup_git "$path" rev-parse --absolute-git-dir 2>/dev/null)" || { printf 'no-git'; return 0; }
  cd="$(grove_backup_git "$path" rev-parse --path-format=absolute --git-common-dir 2>/dev/null)"
  {
    grove_backup_git "$path" for-each-ref --format='%(objectname) %(refname)' refs/heads refs/stash refs/tags
    cat "$gd/HEAD" 2>/dev/null
    stat -c '%n %s %.9Y' "$gd/index" "$gd/logs/HEAD" "$gd/ORIG_HEAD" "$gd/MERGE_HEAD" "$gd/CHERRY_PICK_HEAD" 2>/dev/null
    ls -d "$gd/rebase-merge" "$gd/rebase-apply" 2>/dev/null
    [[ -n "$cd" ]] && stat -c '%n %s %.9Y' "$cd/config" "$cd/info/exclude" "$cd/hooks" "$cd/hooks"/* 2>/dev/null
    # each TRACKED path under the conversation dir that differs from HEAD: the change check prunes
    #   that dir, so its edit must move the fingerprint, or it would ride in no object (F8)
    grove_backup_git "$path" diff -z --name-only --no-renames HEAD -- "$GROVE_BACKUP_CONVERSATION_DIR_REL" 2>/dev/null \
      | (cd "$path" && xargs -0 -r stat -c '%n %s %.9Z' 2>/dev/null)
  } | sha256sum | cut -d' ' -f1
}

# .what = the first file or dir a unit of <class> carries under <path> that changed since <stamp> was
#   written, or empty where none did
# usage: grove_backup_unit_moved_path <path> <stamp> <tree|files> [<find test>…]
# .why ctime, never mtime: ctime moves on every content change, rename, and
#   delete (a delete moves its dir), and no tool can set it back
# .why only the TOP `.git` is passed: the fingerprint above reads its refs and index. a nested repo
#   rides in the tar whole, and the fingerprint never reads it, so a commit there moves only
#   `sub/.git/**`. passed too, that commit would ride in no object
# .why a tree passes what its pack never carries, by the pack's own list: a rebuild never repacks it,
#   and an append to a conversation, which rides in a file of its own, never does either
# .why it names a path: the pass journal names the cause of a put, so a tree that re-puts each pass is
#   read, not guessed
grove_backup_unit_moved_path() {
  local path="$1" stamp="$2" class="$3" rebuilt="" scratch=""
  local -a prune
  shift 3
  [[ -f "$stamp" ]] || return 0
  if [[ "$class" == tree ]]; then
    # with no scratch the question has no answer, so the unit reads as moved: a pack, never a lost edit
    scratch="$(mktemp)" || { printf '%s' "$path"; return 0; }
    rebuilt="$scratch"
    { printf '%s/\0' "$GROVE_BACKUP_CONVERSATION_DIR_REL"; grove_backup_tree_rebuilt_paths "$path"; } >"$rebuilt"
  fi
  mapfile -d '' -t prune < <(printf '%s\0' -path "$(sed 's/[][*?\\]/\\&/g' <<<"$path")/.git"; grove_backup_find_terms_of_rebuilt "$path" "$rebuilt")
  find "$path" \( "${prune[@]}" \) -prune -o "$@" -cnewer "$stamp" -print0 2>/dev/null \
    | grove_backup_less_rebuilt_files "$path" "$rebuilt" | head -z -n 1 | tr -d '\0'
  [[ -n "$scratch" ]] && rm -f "$scratch"
  return 0
}

# .what = did a unit change since <stamp>? rc 0 = it moved, or no stamp says · 1 = it is quiet
grove_backup_unit_moved_since() {
  local path="$1" stamp="$2" class="$3"
  [[ -f "$stamp" ]] || return 0
  [[ -n "$(grove_backup_unit_moved_path "$path" "$stamp" "$class")" ]]
}

# .what = did a pack read a still tree? rc 0 = settled · 1 = a file moved under it
# .why a `.jsonl` is skipped: a log a tool appends to lands as a whole prefix of itself
grove_backup_pack_settled() {
  local path="$1" stamp="$2"
  [[ -z "$(grove_backup_unit_moved_path "$path" "$stamp" tree \( -type f -o -type l \) ! -name '*.jsonl')" ]]
}

######################################################################
# .what = one unit's fingerprint: the pack rules' digest, then its git facts for a tree,
#         or its kind for a unit of plain files (a home dir, an orphan, a set-aside),
#         whose change check is the ctime walk alone
# .why the rules lead: a mark made under other cut rules never reads as quiet
#   (grove_backup_pack_rules_digest)
# .why it lives here: it decides what a pack carries, so the digest covers it
######################################################################
grove_backup_unit_fingerprint() {
  local kind="$1" path="$2"
  printf '%s:' "${GROVE_BACKUP_RULES_DIGEST:-$(grove_backup_pack_rules_digest)}"
  grove_backup_unit_is_files "$kind" && { printf '%s' "$kind"; return 0; }
  grove_backup_tree_fingerprint "$path"
}

# .what = does this kind ride as plain files, with no git facts? rc 0 = yes
grove_backup_unit_is_files() { [[ "$(grove_backup_unit_class "$1")" == files ]]; }

######################################################################
# .what = pack one tree until it reads a still tree, at most three packs
#
# .why a tree is captured at ONE point in time: an edit that lands mid-pack would
#   pair a file of one moment with git facts of another. so the pack re-runs
#   while its git facts or any file moved under it; the third pack lands as is,
#   marked `point_in_time: false`, so a tree in constant motion still lands
#
# sets UNIT_BEGAN + UNIT_FP to the start of the pack that landed; the sha lands in <out>.sha
######################################################################
grove_backup_pack_tree_settled() {
  local kind="$1" path="$2" out="$3" tmp="$4" stamp="$tmp/pack.stamp" try pit fp_after
  for try in 1 2 3; do
    pit=true
    [[ "$try" -eq 3 ]] && pit=false
    UNIT_BEGAN="$(grove_backup_now_precise)"
    touch -d "@$UNIT_BEGAN" "$stamp"
    UNIT_FP="$(grove_backup_unit_fingerprint "$kind" "$path")"
    grove_backup_pack_tree "$kind" "$path" "$out" "$tmp/pack" "$pit" || return $?
    [[ "$try" -eq 3 ]] && return 0
    fp_after="$(grove_backup_unit_fingerprint "$kind" "$path")"
    [[ "$fp_after" == "$UNIT_FP" ]] && grove_backup_pack_settled "$path" "$stamp" && return 0
    echo "   ↻ ${path##*/} · moved as it was packed · repack"
  done
}

######################################################################
# the tree pack — a tree carries exactly what origin and its own HEAD cannot
#   rebuild, and needs no other unit to restore
#
#   .grove-backup/objects.pack      every commit, tree, and blob the kept refs
#                                   reach that origin lacks — a plain git pack
#   .grove-backup/refs.txt          "<sha> <ref>" for HEAD, its branches, the stash, tags
#   .grove-backup/checkout/         HEAD, the index, HEAD's reflog, a rebase or merge mid-flight
#   .grove-backup/repo/             branch + remote config (urls cleaned), info/exclude, edited hooks
#   .grove-backup/staged/<path>     the index's copy of each staged file
#   .grove-backup/meta.json         { version, kind, head_sha, head_ref, origin, origin_checked,
#                                     deletes, staged, cut, conversation, point_in_time }
#                                   conversation = whether one rode beside the tree, so a restore
#                                     owes it only where one was (v3 named it `chain`, v2 had none)
#   <path>                          each file that differs from HEAD, untracked, or ignored and kept
#
# .why a plain pack and never a `git bundle`: a bundle refuses to exist when
#   every ref tip is already on origin, yet a reflog-only commit still owes a ride
# .why "on origin" is asked of origin NOW (`ls-remote`), never of this box's
#   remote refs: a branch deleted or force-pushed since the last fetch would
#   leave commits that origin no longer holds out of the pack
# 🛑 .why a unit leans ONLY on origin's default branch and its tags, never on a branch
#   a quiet unit never asks origin again, so whatever it leans on must outlive the pass.
#   a pr branch is deleted at merge, and a squash merge leaves its commits on no branch:
#   a unit that leaned on one would lose every commit above it, with its status ✓. the
#   default branch and tags move forward only; a commit only a pr branch holds rides in
#   the unit, at the cost of a few commits. a force-push to the default branch is the
#   one residual, and the restore asks origin for each absent sha before it gives up
######################################################################

# .what = the shas origin's default branch and tags hold now, that this repo also holds →
#   one per line in $2
# rc 0 = origin answered · 1 = no origin · 2 = origin did not answer (this box's own
#   view of origin is written instead, so the pack stays small, and the unit packs again)
# .why GROVE_BACKUP_ORIGIN_SHAS, where a caller sets it: that answer, asked already. a freeze packs against
#   the one it proves the pack by, and asks no network once a clone was ended
GROVE_BACKUP_ORIGIN_SHAS=""
grove_backup_origin_shas() {
  local path="$1" out="$2" raw
  [[ -n "$GROVE_BACKUP_ORIGIN_SHAS" ]] && { cat -- "$GROVE_BACKUP_ORIGIN_SHAS" >"$out"; return 0; }
  raw="$out.raw"
  grove_backup_git "$path" remote get-url origin >/dev/null 2>&1 || { : >"$out"; return 1; }
  if timeout -k 5 60 env GIT_TERMINAL_PROMPT=0 git -c safe.directory='*' -C "$path" ls-remote origin HEAD 'refs/tags/*' >"$raw" 2>/dev/null </dev/null; then
    cut -f1 "$raw" | sort -u \
      | grove_backup_git "$path" cat-file --batch-check='%(objectname) %(objecttype)' 2>/dev/null \
      | awk '$2 == "commit" || $2 == "tag" { print $1 }' >"$out"
    rm -f "$raw"
    return 0
  fi
  rm -f "$raw"
  # the same lean, as this box last saw it: origin's default branch and the tags
  if grove_backup_git "$path" rev-parse -q --verify refs/remotes/origin/HEAD >/dev/null; then
    grove_backup_git "$path" for-each-ref --format='%(objectname)' refs/remotes/origin/HEAD refs/tags | sort -u >"$out"
    return 2
  fi
  grove_backup_git "$path" for-each-ref --format='%(objectname)' refs/remotes/origin | sort -u >"$out"
  return 2
}

# .what = the refs a unit keeps → "<sha> <ref>" lines
# .why a clone keeps every branch; a worktree keeps its own HEAD and branch —
#   and each keeps the stash, shared by every tree of the clone
grove_backup_tree_refs() {
  local path="$1" kind="$2" head branch
  head="$(grove_backup_git "$path" rev-parse -q --verify HEAD 2>/dev/null)"
  branch="$(grove_backup_git "$path" symbolic-ref -q HEAD 2>/dev/null)"
  [[ -n "$head" ]] && printf '%s HEAD\n' "$head"
  if [[ "$kind" == clone ]]; then
    grove_backup_git "$path" for-each-ref --format='%(objectname) %(refname)' refs/heads refs/tags refs/stash
    return 0
  fi
  [[ -n "$branch" && -n "$head" ]] && printf '%s %s\n' "$head" "$branch"
  grove_backup_git "$path" for-each-ref --format='%(objectname) %(refname)' refs/stash
}

# .what = every sha a reflog of this tree names, each once — an undo the restore keeps
# 🛑 .why each line's OLD side too: after git lets an old entry go, the next one is all that names the
#   commit before a rebase, and `git reflog show` prints the new side alone. the pack then lacked it:
#   four of 164 crews could not be frozen, 2027-01-01 (clamp: prove.git-tree-freeze-ladder)
# .why the old sides come last: a tree that has none such packs to the same bytes as before
grove_backup_tree_reflog_shas() {
  local path="$1" kind="$2" ref log
  local -a refs=(HEAD refs/stash)
  [[ "$kind" == clone ]] && mapfile -t -O 2 refs < <(grove_backup_git "$path" for-each-ref --format='%(refname)' refs/heads)
  [[ "$kind" == clone ]] || { ref="$(grove_backup_git "$path" symbolic-ref -q HEAD 2>/dev/null)" && refs+=("$ref"); }
  {
    for ref in "${refs[@]}"; do grove_backup_git "$path" reflog show --format=%H "$ref" 2>/dev/null; done
    for ref in "${refs[@]}"; do
      log="$(grove_backup_git "$path" rev-parse --path-format=absolute --git-path "logs/$ref" 2>/dev/null)"
      [[ -f "$log" ]] && cut -d' ' -f1 -- "$log"
    done | grep -vE '^0*$' | grove_backup_git "$path" cat-file --batch-check='%(objectname) %(objecttype)' | awk '$2 == "commit" { print $1 }'
  } | awk '!seen[$1]++'
  return 0
}

# .what = is an ignored path one a build or an install makes again? by its basename; a file by its shape too
grove_backup_dir_is_rebuilt() {
  local base="${1%/}" want
  base="${base##*/}"
  for want in "${GROVE_BACKUP_REBUILT_DIRS[@]}"; do [[ "$base" == "$want" ]] && return 0; done
  [[ "$1" == */ ]] && return 1
  # shellcheck disable=SC2053 # the shape is a glob, matched on purpose
  for want in "${GROVE_BACKUP_REBUILT_FILES[@]}"; do [[ "$base" == $want ]] && return 0; done
  return 1
}

######################################################################
# .what = each path of a tree that git ignores AND a build or an install makes again, tree-relative,
#   NUL-separated; a dir ends in `/`
#
# .why the ONE answer to "what does this tree's pack never carry": the pack cuts these, and the
#   change checks pass them, so the two can never disagree
# 🛑 .why git is asked of each one, and no name alone cuts: a `node_modules` a repo tracks, or one it
#   does not ignore, is work, and rides
# .why three asks: git names an ignored dir whole, so a dir that rides is searched for an install and
#   for compiled files inside it; and git never looks inside a nested repo, so each is asked of itself
######################################################################
grove_backup_tree_rebuilt_paths() {
  local path="$1" rel sub
  local -a shapes=()
  for rel in "${GROVE_BACKUP_REBUILT_FILES[@]}"; do shapes+=(-o -name "$rel"); done
  grove_backup_git "$path" ls-files -z --others --ignored --exclude-standard --directory 2>/dev/null \
    | while IFS= read -r -d '' rel; do
        grove_backup_dir_is_rebuilt "$rel" && { printf '%s\0' "$rel"; continue; }
        [[ "$rel" == */ && "$rel" != "$GROVE_BACKUP_CONVERSATION_DIR_REL"/* ]] || continue
        (cd "$path" && find "./${rel%/}" -path "./$GROVE_BACKUP_CONVERSATION_DIR_REL" -prune \
          -o -type d -name node_modules -prune -printf '%p/\0' \
          -o -type f \( -false "${shapes[@]}" \) -print0 2>/dev/null) | sed -z 's#^\./##'
      done
  {
    grove_backup_git "$path" ls-files -z --others --exclude-standard --directory 2>/dev/null
    grove_backup_git "$path" ls-files -z --stage 2>/dev/null | sed -z -n 's#^160000 [^\t]*\t\(.*\)$#\1/#p'
  } | while IFS= read -r -d '' rel; do
        [[ "$rel" == */ && "$rel" != "$GROVE_BACKUP_CONVERSATION_DIR_REL"/* && -d "$path/$rel" ]] || continue
        (cd "$path" && find "./${rel%/}" -path "./$GROVE_BACKUP_CONVERSATION_DIR_REL" -prune -o -name .git -prune -printf '%h\0' 2>/dev/null)
      done | while IFS= read -r -d '' sub; do
        sub="${sub#./}"
        # a `.git` git does not read as a repo leaves the answer to the repo around it, asked above
        [[ -z "$(grove_backup_git "$path/$sub" rev-parse --show-prefix 2>/dev/null || echo unread)" ]] || continue
        grove_backup_tree_rebuilt_paths "$path/$sub" | while IFS= read -r -d '' rel; do printf '%s\0' "$sub/$rel"; done
      done
  return 0
}

######################################################################
# .what = NUL-separated tree-relative paths on stdin, less each untracked path under the
#   conversation dir → NUL-separated on stdout
#
# .why a list of what git does not track may name that dir itself, a path inside it, or
#   an ancestor that git collapsed whole (`.agent/` when no file in it is tracked). the first
#   two are dropped; an ancestor is opened one level and each child asked again, so the rest
#   of `.agent/` still rides and the conversation dir does not
# .note feed it ONLY untracked and ignored lists: a tracked path under the conversation dir that
#   differs from HEAD is work, and rides with the tree (F8)
######################################################################
grove_backup_rels_cut_conversation_dir() {
  local path="$1" rel a="$GROVE_BACKUP_CONVERSATION_DIR_REL"
  while IFS= read -r -d '' rel; do
    rel="${rel%/}"
    [[ "$rel" == "$a" || "$rel" == "$a"/* ]] && continue
    if [[ "$a" == "$rel"/* && -d "$path/$rel" && ! -L "$path/$rel" ]]; then
      (cd "$path" && find "$rel" -mindepth 1 -maxdepth 1 -print0 2>/dev/null) | grove_backup_rels_cut_conversation_dir "$path"
      continue
    fi
    printf '%s\0' "$rel"
  done
}

# .what = the tree-relative paths a unit carries, NUL-separated, into $2
grove_backup_tree_files() {
  local path="$1" out="$2" has_head="$3" rel flag
  {
    # what differs from HEAD, staged or not (a delete is listed, then dropped below)
    [[ "$has_head" == yes ]] && grove_backup_git "$path" diff -z --name-only --no-renames HEAD
    [[ "$has_head" != yes ]] && grove_backup_git "$path" ls-files -z --cached
    # what git does not track, and does not ignore — less the conversation, which rides beside
    grove_backup_git "$path" ls-files -z --others --exclude-standard --directory --no-empty-directory \
      | grove_backup_rels_cut_conversation_dir "$path"
    # what git ignores — kept, but for what a build or an install makes again, and the conversation
    grove_backup_git "$path" ls-files -z --others --ignored --exclude-standard --directory \
      | while IFS= read -r -d '' rel; do
          grove_backup_dir_is_rebuilt "$rel" && continue
          printf '%s\0' "$rel"
        done | grove_backup_rels_cut_conversation_dir "$path"
    # a file git is told to trust blind: packed whole, since git would vouch for it falsely
    grove_backup_git "$path" ls-files -z -v \
      | while IFS= read -r -d '' rel; do
          flag="${rel:0:1}"
          [[ "$flag" == S || "$flag" =~ [a-z] ]] && printf '%s\0' "${rel:2}"
        done
  } | sort -zu | while IFS= read -r -d '' rel; do
        rel="${rel%/}"
        [[ -e "$path/$rel" || -L "$path/$rel" ]] || continue
        grove_backup_rel_is_under_a_link "$path" "$rel" && continue
        printf '%s\0' "$rel"
      done >"$out"
}

# .what = does a tree have a conversation: a file under that dir that git does not track? rc 0 = yes
# .why the manifest names it: a restore owes one only where one rode beside the tree. a dir of
#   tracked paths alone puts none, so it must not read as one owed
grove_backup_tree_has_conversation() {
  local path="$1" first
  [[ -d "$path/$GROVE_BACKUP_CONVERSATION_DIR_REL" && ! -L "$path/$GROVE_BACKUP_CONVERSATION_DIR_REL" ]] || return 1
  first="$(grove_backup_git "$path" ls-files -z --others -- "$GROVE_BACKUP_CONVERSATION_DIR_REL" 2>/dev/null | awk 'NR == 1 { print substr($0, 1, 1) }' | tr -d '\0')"
  [[ -n "$first" ]]
}

######################################################################
# .what = does a dir above <rel>, inside <path>, read as a symlink?
# .why git names a tracked file by its old path after a clone swaps its dir for a link
#   (`.claude/settings.json` behind `.claude -> .agent/.actors/…`). that path reads THROUGH the
#   link, so a unit that carried it would lay a member under a link the unpack cannot follow
#   where the target rides elsewhere (the conversation). the file rides at its real path, the link
#   rides as itself, and the old path is HEAD's delete
######################################################################
grove_backup_rel_is_under_a_link() {
  local path="$1" rel="$2" dir
  dir="${rel%/*}"
  [[ "$dir" == "$rel" ]] && return 1
  while [[ -n "$dir" ]]; do
    [[ -L "$path/$dir" ]] && return 0
    [[ "$dir" == */* ]] || return 1
    dir="${dir%/*}"
  done
  return 1
}

# .what = stage 1 of a tree unit: its refs, and one verified pack of the objects origin lacks
# usage: grove_backup_stage_objects <path> <kind> <stage .grove-backup dir> <work dir>
# rc 0 ok · 2 fault (GROVE_BACKUP_PACK_WHY)
grove_backup_stage_objects() {
  local path="$1" kind="$2" gb="$3" work="$4" rc
  grove_backup_tree_refs "$path" "$kind" | sort -u -k2 >"$gb/refs.txt"
  # ⚠️ an `if`, never `[[ … ]] && …`: the group's status is its last command's, and
  #   under pipefail a false test with no origin fails the whole pack
  {
    cut -d' ' -f1 "$gb/refs.txt"
    grove_backup_tree_reflog_shas "$path" "$kind"
    if [[ -s "$work/origin.shas" ]]; then echo --not; cat "$work/origin.shas"; fi
  # 🛑 one thread: a threaded delta search packs the same objects into different bytes each run
  #   (measured: three runs, three hashes; one thread, one hash). the tar hash covers this pack, so
  #   a threaded pack made a tree whose content never moved hash anew and put again each pass
  } | grove_backup_git "$path" -c pack.threads=1 pack-objects --revs --stdout -q >"$gb/objects.pack" 2>"$work/pack.err"
  rc=$?
  if [[ "$rc" -ne 0 ]]; then
    GROVE_BACKUP_PACK_WHY="git pack-objects failed: $(head -n 1 "$work/pack.err")"
    return 2
  fi
  if ! git index-pack -o "$work/check.idx" "$gb/objects.pack" >/dev/null 2>"$work/pack.err"; then
    GROVE_BACKUP_PACK_WHY="the objects pack does not verify: $(head -n 1 "$work/pack.err")"
    return 2
  fi
  rm -f "$work/check.idx"
}

# .what = stage 2 of a tree unit: the checkout state — this tree's own git dir files and reflogs
# usage: grove_backup_stage_checkout <git dir> <common dir> <stage .grove-backup dir> <kind> <head ref>
# rc 0 staged · 2 a copy failed (GROVE_BACKUP_PACK_WHY)
# .why each copy is asked: a unit that silently lacks its index or HEAD would ship under a ✓,
#   and its restore would lay a tree with none. an entry a live git act removed between the
#   test and the copy (ORIG_HEAD, MERGE_HEAD) is no fault: the tree simply no longer holds it
grove_backup_stage_checkout() {
  local gd="$1" cd="$2" gb="$3" kind="$4" head_ref="$5" rel
  # a frozen crew takes each file a tool left there too (grove_backup_frozen_git_rides); a daily pack names none
  for rel in "${GROVE_BACKUP_UNIT_GIT_STATE[@]}" "${GROVE_BACKUP_UNIT_GIT_STATE_MORE[@]}" logs/HEAD; do
    [[ -e "$gd/$rel" ]] || continue
    grove_backup_stage_copy "$gd/$rel" "$gb/checkout/$rel" || return 2
  done
  [[ -d "$cd/logs/refs" ]] || return 0
  # a clone keeps every ref's reflog; a worktree keeps its own branch's, and the stash's
  if [[ "$kind" == clone ]]; then
    grove_backup_stage_copy "$cd/logs/refs" "$gb/checkout/logs/refs" || return 2
    return 0
  fi
  for rel in "${head_ref#refs/}" stash; do
    [[ -n "$rel" && -f "$cd/logs/refs/$rel" ]] || continue
    grove_backup_stage_copy "$cd/logs/refs/$rel" "$gb/checkout/logs/refs/$rel" || return 2
  done
  return 0
}

# .what = copy one git dir entry into the stage; a source gone since its test is no fault
# usage: grove_backup_stage_copy <src> <dst>   · rc 0 · 1 a fault (GROVE_BACKUP_PACK_WHY)
grove_backup_stage_copy() {
  local src="$1" dst="$2"
  mkdir -p -- "$(dirname "$dst")" && cp -a -- "$src" "$dst" && return 0
  [[ -e "$src" || -L "$src" ]] || return 0
  GROVE_BACKUP_PACK_WHY="${src##*/.git/} could not be staged"
  return 1
}

# .what = stage 3 of a tree unit: the repo config — branch upstreams and remotes, only the
#   keys grove_backup_config_key_is_carried allows, every url cleaned — plus its
#   info/exclude and its live hooks
# usage: grove_backup_stage_repo_config <path> <common dir> <stage .grove-backup dir> <the manifest's origin>
# .why origin's url is written as the manifest names it, the url git resolves: a raw value a
#   `url.insteadOf` rewrites would differ from it, and the restore drops a url that differs
# .why `git config --get-regexp` exits 1 when no key matches (a repo with no origin and no
#   upstream), and the agent runs under pipefail: so 1 reads as an empty list, and only a
#   higher code (an unreadable config) fails the stage
grove_backup_stage_repo_config() {
  local path="$1" cd="$2" gb="$3" origin="$4" key value hook
  { grove_backup_git "$path" config --get-regexp '^(branch|remote)\.' 2>/dev/null; [[ $? -le 1 ]]; } \
    | while read -r key value; do
        grove_backup_config_key_is_carried "$key" || continue
        if [[ "${key,,}" == remote.origin.url ]]; then
          [[ -n "$origin" ]] || continue
          value="$origin"
        fi
        [[ "$key" == *.url || "$key" == *.pushurl ]] && value="$(grove_backup_url_clean "$value")"
        printf '%s %s\n' "$key" "$value" || exit 1
      done >"$gb/repo/config.list" \
    || { GROVE_BACKUP_PACK_WHY="the repo config could not be staged"; return 2; }
  # the CONTENT of each, never the file: a hook a clone links in (a shared hooks dir) rides as
  #   the bytes it resolves to, so no link ever lands in .grove-backup, where the reader
  #   refuses one (grove_backup_unit_members_are_plain)
  if [[ -f "$cd/info/exclude" ]]; then
    cat -- "$cd/info/exclude" >"$gb/repo/exclude" \
      || { GROVE_BACKUP_PACK_WHY="info/exclude could not be staged"; return 2; }
  fi
  for hook in "$cd"/hooks/*; do
    [[ "$hook" != *.sample ]] || continue
    [[ -f "$hook" ]] || { [[ -L "$hook" ]] && echo "   ⚠️ ${path##*/} · hook ${hook##*/} links to no file; it does not ride" >&2; continue; }
    { mkdir -p "$gb/repo/hooks" && cat -- "$hook" >"$gb/repo/hooks/${hook##*/}"; } \
      || { GROVE_BACKUP_PACK_WHY="hook ${hook##*/} could not be staged"; return 2; }
  done
  return 0
}

# .what = stage 4 of a tree unit: the index's blob of each staged file, since no ref reaches it
# usage: grove_backup_stage_staged <path> <stage .grove-backup dir> <head sha, or empty>
grove_backup_stage_staged() {
  local path="$1" gb="$2" head_sha="$3" rel
  grove_backup_git "$path" diff -z --cached --name-only --no-renames ${head_sha:+HEAD} 2>/dev/null \
    | while IFS= read -r -d '' rel; do
        grove_backup_name_is_secret_shaped "$rel" && continue
        grove_backup_git "$path" cat-file -e ":$rel" 2>/dev/null || continue
        { mkdir -p -- "$gb/staged/$(dirname -- "$rel")" && grove_backup_git "$path" cat-file blob ":$rel" >"$gb/staged/$rel"; } \
          || exit 1
      done \
    || { GROVE_BACKUP_PACK_WHY="a staged copy could not be written to the stage"; return 2; }
  return 0
}

######################################################################
# .what = pack one tree into a gz temp file; writes the sha256 of its tar to <out.gz>.sha
#
# .why the hash is of the uncompressed tar: a gzip upgrade changes every
#   compressed byte and none of the content
# .why deterministic (`--sort=name`, numeric owner, sorted lists, the stage's
#   mtimes pinned): an unchanged tree must hash the same on every pass, or the
#   skip on the bucket's latest object never fires
#
# usage: grove_backup_pack_tree <kind> <path> <out.gz> <work dir> <point in time: true|false>
# rc 0 ok · 2 fault (GROVE_BACKUP_PACK_WHY) · 4 its bytes do not fit the disk (named) ·
#   sets GROVE_BACKUP_ORIGIN_CHECKED
######################################################################
grove_backup_pack_tree() {
  local kind="$1" path="$2" out="$3" work="$4" pit="$5"
  local stage="$work/stage" gb gd cd head_sha head_ref origin origin_rc checked rc sha rel need
  # 🛑 no shape glob reaches tar: a glob matches a DIR too, so `src/credentials/` would ride
  #   out silently under a ✓. each cut is an exact file path, computed and named below
  local -a excludes=(--anchored)
  grove_backup_scratch_clear "$stage" "$work/unit.tar"
  gb="$stage/.grove-backup"
  mkdir -p "$gb/checkout" "$gb/repo" "$gb/staged" || { GROVE_BACKUP_PACK_WHY="the stage could not be made"; return 2; }

  gd="$(grove_backup_git "$path" rev-parse --absolute-git-dir 2>/dev/null)" \
    || { GROVE_BACKUP_PACK_WHY="git does not read this tree"; return 2; }
  cd="$(grove_backup_git "$path" rev-parse --path-format=absolute --git-common-dir 2>/dev/null)"
  head_sha="$(grove_backup_git "$path" rev-parse -q --verify HEAD 2>/dev/null)"
  head_ref="$(grove_backup_git "$path" symbolic-ref -q HEAD 2>/dev/null)"
  origin="$(grove_backup_url_clean "$(grove_backup_git "$path" remote get-url origin 2>/dev/null)")"

  # 1. the objects origin lacks
  # .why an origin no restore reads (a relative path, an unknown scheme) never fails the unit:
  #   it packs as a repo with no origin, every commit in it, so the tree still comes back whole
  origin_rc=""
  if [[ -n "$origin" ]] && ! grove_backup_url_is_plain "$origin"; then
    echo "   ⚠️ ${path##*/} · its origin is no url a restore reads; it rides as a repo with no origin, every commit in it" >&2
    origin=""
    : >"$work/origin.shas"
    origin_rc=1
  fi
  [[ -z "$origin_rc" ]] && { grove_backup_origin_shas "$path" "$work/origin.shas"; origin_rc=$?; }
  checked=true
  [[ "$origin_rc" -eq 2 ]] && checked=false
  GROVE_BACKUP_ORIGIN_CHECKED="$checked"
  grove_backup_stage_objects "$path" "$kind" "$gb" "$work" || return 2

  # 2–4. the checkout state, the repo config, the staged copies
  grove_backup_stage_checkout "$gd" "$cd" "$gb" "$kind" "$head_ref" || return 2
  grove_backup_stage_repo_config "$path" "$cd" "$gb" "$origin" || return 2
  grove_backup_stage_staged "$path" "$gb" "$head_sha" || return 2

  # 5. the files, less what a build makes again and each plaintext credential
  # .why the first list reaches tar by file: it may name thousands of compiled files, more than one
  #   argv can carry. a name with a newline cannot sit in it, and is cut below as one no restore lays
  grove_backup_tree_files "$path" "$work/files" "$([[ -n "$head_sha" ]] && echo yes || echo no)"
  grove_backup_tree_rebuilt_paths "$path" >"$work/rebuilt"
  while IFS= read -r -d '' rel; do [[ "$rel" == *$'\n'* ]] || printf '%s\n' "${rel%/}"; done <"$work/rebuilt" >"$work/rebuilt.lines"
  excludes+=("--exclude-from=$work/rebuilt.lines")
  grove_backup_tree_secret_cuts "$path" "$work/files" "$work/cuts" "$work/rebuilt"
  grove_backup_staged_secret_cuts "$gb/staged" >>"$work/cuts"
  grove_backup_staged_secret_cuts "$gb/repo" .grove-backup/repo/ >>"$work/cuts"
  while IFS= read -r -d '' rel; do excludes+=("--exclude=$rel"); done <"$work/cuts"
  # a name a restore cannot lay is cut from the tar alone: the manifest cannot name it either
  while IFS= read -r -d '' rel; do excludes+=("--exclude=$rel"); done < <(grove_backup_unlayable_cuts "$path" "${path##*/}" "$work/rebuilt")

  # the disk: this unit's bytes land three times (the tar, the admit's unpack, then its gz),
  #   and must leave the floor free
  need=$(( 3 * ( $(grove_backup_files_kb "$path" "$work/files") + $(du -k "$gb/objects.pack" | cut -f1) ) ))
  grove_backup_disk_fits "$work" "$need" || { GROVE_BACKUP_PACK_WHY="disk · $GROVE_BACKUP_DISK_WHY"; return 4; }

  # 6. the manifest
  jq -n \
    --arg kind "$kind" --arg head_sha "$head_sha" --arg head_ref "$head_ref" --arg origin "$origin" \
    --argjson checked "$checked" --argjson pit "$pit" --argjson version "$GROVE_BACKUP_UNIT_VERSION" \
    --argjson conversation "$(grove_backup_tree_has_conversation "$path" && echo true || echo false)" \
    --rawfile deletes <(if [[ -n "$head_sha" ]]; then grove_backup_git "$path" diff -z --name-only --no-renames --diff-filter=D HEAD \
      | while IFS= read -r -d '' rel; do grove_backup_unit_rel_is_valid "$rel" && printf '%s\0' "$rel"; done; fi) \
    --rawfile staged <(cd "$gb/staged" && find . -type f -printf '%P\0' | sort -z) \
    --rawfile cut <(LC_ALL=C sort -zu "$work/cuts") \
    '{ version: $version, kind: $kind,
       head_sha: (if $head_sha == "" then null else $head_sha end),
       head_ref: (if $head_ref == "" then null else $head_ref end),
       origin: (if $origin == "" then null else $origin end),
       origin_checked: $checked,
       deletes: ($deletes | split("\u0000") | map(select(. != ""))),
       staged: ($staged | split("\u0000") | map(select(. != ""))),
       cut: ($cut | split("\u0000") | map(select(. != ""))),
       conversation: $conversation,
       point_in_time: $pit }' >"$gb/meta.json" \
    || { GROVE_BACKUP_PACK_WHY="the manifest could not be written"; return 2; }

  # the stage is written fresh each pack, so its mtimes are pack-time noise: pin them
  tar --no-wildcards -C "$stage" --sort=name --numeric-owner --mtime=@0 -cf "$work/unit.tar" .grove-backup 2>"$work/tar.err" \
    || { GROVE_BACKUP_PACK_WHY="tar failed: $(grove_backup_tar_line <"$work/tar.err")"; return 2; }
  if [[ -s "$work/files" ]]; then
    tar --no-wildcards "${excludes[@]}" -C "$path" --sort=name --numeric-owner \
      -rf "$work/unit.tar" --null -T "$work/files" 2>"$work/tar.err"
    rc=$?
    # 1 = a file changed as tar read it: the settle check after the pack judges that.
    #   a file deleted since it was listed is no longer work, so no fault either
    if [[ "$rc" -ge 2 ]] && ! grove_backup_tar_err_is_vanish "$path" "$work/tar.err" "${path##*/}"; then
      GROVE_BACKUP_PACK_WHY="tar failed: $(grep -v 'changed as we read it\|removed before we read it' "$work/tar.err" | grove_backup_tar_line)"
      return 2
    fi
  fi

  # the reader's own admit, asked of exactly what will leave: a unit the restore would refuse
  #   is a fault here, named, never a ✓ on a tree that cannot come back
  grove_backup_pack_admit "$work/unit.tar" "$work/admit" tree || return 2

  gzip -n <"$work/unit.tar" >"$out" 2>"$work/gz.err" \
    || { GROVE_BACKUP_PACK_WHY="the temp tar could not be written: $(head -n 1 "$work/gz.err")"; return 2; }
  sha="$(sha256sum <"$work/unit.tar")"
  grove_backup_scratch_clear "$stage" "$work/unit.tar"
  printf '%s\n' "${sha%% *}" >"$out.sha"
}

######################################################################
# .what = is each path tar saw change one a live brain changes as a matter of course?
#
# .why a live conversation APPENDS to its `.jsonl` files and adds new ones to its
#   dirs, every minute. to fail the unit on that would fail `.claude` on every
#   run of every busy grove — a check that cries wolf (inventory b10)
#
# .the rule, `.claude`, `.rhachet`, and a tree's conversation only
#   - a `*.jsonl` file (never in `.rhachet`): an append; the unit lands with its last line maybe torn
#   - a dir: an entry came or went; the new entry rides the next run. `.rhachet` has
#     skill outboxes that a timed skill fills and empties every few minutes
#   - an entry gone by the time we ask is the same: an outbox emptied, a session's lock let go
#   - aught else (a settings file rewritten mid-read): b9's retry
#
# usage: grove_backup_pack_change_is_live <unit path> <changed path>…
######################################################################
grove_backup_pack_change_is_live() {
  local path="$1" changed
  shift
  [[ "$path" == */.claude || "$path" == */.rhachet || "$path" == */"$GROVE_BACKUP_CONVERSATION_DIR_REL" ]] || return 1
  for changed in "$@"; do
    [[ "$changed" == *.jsonl && "$path" != */.rhachet ]] && continue
    [[ -d "$path/$changed" ]] && continue
    [[ ! -e "$path/$changed" && ! -L "$path/$changed" ]] && continue
    return 1
  done
  return 0
}

######################################################################
# .what = tar one FILES unit (a home dir, an orphan, a set-aside, a tree's conversation) into a gz
#         temp file, then hash its UNCOMPRESSED bytes
#
#   .grove-backup/meta.json   { version, kind, cut } — the restore names each cut path
#   ./<path>                  each file the unit holds, less its cuts
#
# .why deterministic (`--sort=name`, numeric owner, `gzip -n`, the manifest's mtime pinned):
#   an untouched unit must hash the same on every pass, or the skip never fires
# .why a temp FILE and not a stream to s3: the skip needs the hash before the put
#
# usage: grove_backup_pack_home <home> <path> <out.gz> <kind>
# writes the sha256 to <out>.sha; rc 0 ok · 1 changed while read (retry-worthy) · 2 fault
# sets GROVE_BACKUP_PACK_WHY on rc 1 or 2
######################################################################
grove_backup_pack_home() {
  local home="$1" path="$2" out="$3" kind="$4"
  local errf="$out.tarerr" gzerr="$out.gzerr" cuts="$out.cuts" stage="$out.stage" tar_rc gz_rc sha rel
  local -a flags changed codes tracked=()

  # the cuts, then the manifest that names them
  grove_backup_files_secret_cuts "$home" "$path" "$cuts"
  # a path git tracks under a conversation is work: it rides with the tree, and here it is neither
  #   carried nor named as cut
  if [[ "$kind" == conversation ]]; then
    mapfile -d '' -t tracked < <(grove_backup_git "$path" ls-files -z --cached 2>/dev/null)
    LC_ALL=C comm -z -23 "$cuts" <(printf '%s\0' "${tracked[@]}" | LC_ALL=C sort -z) >"$cuts.own" && mv -f "$cuts.own" "$cuts" \
      || { GROVE_BACKUP_PACK_WHY="the cut list could not be written"; return 2; }
  fi
  grove_backup_scratch_clear "$stage" && mkdir -p "$stage/.grove-backup" || { GROVE_BACKUP_PACK_WHY="the stage could not be made"; return 2; }
  jq -n --arg kind "$kind" --argjson version "$GROVE_BACKUP_UNIT_VERSION" --rawfile cut "$cuts" \
    '{ version: $version, kind: $kind, cut: ($cut | split("\u0000") | map(select(. != ""))) }' \
    >"$stage/.grove-backup/meta.json" || { GROVE_BACKUP_PACK_WHY="the manifest could not be written"; return 2; }
  touch -d @0 "$stage/.grove-backup/meta.json" "$stage/.grove-backup"
  mapfile -t flags < <(grove_backup_pack_excludes "$home" "$path" "$cuts")
  for rel in "${tracked[@]}"; do flags+=("--exclude=./$rel"); done
  # NUL-read, never via the line list above: the name it cuts holds a newline
  while IFS= read -r -d '' rel; do flags+=("--exclude=./$rel"); done < <(grove_backup_unlayable_cuts "$path" "${path#"$home"/}")

  # ⚠️ both exit codes in ONE read: an assignment is a command, so a second
  #   `${PIPESTATUS[1]}` after `tar_rc=${PIPESTATUS[0]}` reads a reset array
  # .why the manifest leads, from its own stage: the excludes name `./<path>` members only
  tar --no-wildcards --sort=name --numeric-owner -cf - -C "$stage" .grove-backup "${flags[@]}" -C "$path" . 2>"$errf" \
    | gzip -n 2>"$gzerr" >"$out"
  codes=("${PIPESTATUS[@]}")
  tar_rc="${codes[0]}"
  gz_rc="${codes[1]}"
  grove_backup_scratch_clear "$stage" "$cuts"

  if [[ "$gz_rc" -ne 0 ]]; then
    GROVE_BACKUP_PACK_WHY="the temp tar could not be written: $(head -n 1 "$gzerr")"
    return 2
  fi
  # a file deleted since tar listed it is no longer work: what else tar said is judged below
  if [[ "$tar_rc" -ge 2 ]] && grove_backup_tar_err_is_vanish "$path" "$errf" "${path#"$home"/}"; then
    tar_rc=0
    grep -q 'changed as we read it\|removed before we read it' "$errf" && tar_rc=1
  fi
  if [[ "$tar_rc" -ge 2 ]]; then
    GROVE_BACKUP_PACK_WHY="tar failed: $(grep -v 'changed as we read it\|removed before we read it' "$errf" | grove_backup_tar_line)"
    return 2
  fi
  if [[ "$tar_rc" -eq 1 ]]; then
    mapfile -t changed < <(sed -n -e 's#^tar: \./\(.*\): file changed as we read it$#\1#p' \
                                  -e 's#^tar: \./\(.*\): [Ff]ile removed before we read it$#\1#p' "$errf")
    if [[ "${#changed[@]}" -eq 0 ]] || ! grove_backup_pack_change_is_live "$path" "${changed[@]}"; then
      GROVE_BACKUP_PACK_WHY="changed as it was read: ${changed[0]:-$(head -n 1 "$errf")}"
      return 1
    fi
  fi

  # the reader's own admit, asked of exactly what will leave (as the tree pack asks): a name
  #   the restore refuses would land a ✓ on a unit that cannot come back
  grove_backup_pack_admit "$out" "$out.admit" files || return 2

  sha="$(gzip -dc "$out" | sha256sum)"
  printf '%s\n' "${sha%% *}" >"$out.sha"
}
