#!/usr/bin/env bash
######################################################################
# .what = the grove backup's shared operations — one library, four callers
#
# .who reads it
#   - the agent, `grove-backup`, run as camper by `grove-backup.service`
#   - `rhx git.tree.backup.get` and `rhx git.tree.backup.restore`, run by a seat
#   - the plays that prove the reach order and the round trip
#
# .why every box fact is a FUNCTION
#   - a play redefines it to point at a fixture, so the logic is driven with
#     no root, no /etc write, and no runtime override a human could set by
#     accident (the shape `grove_env_platform_file` set)
#   - the s3 calls are the same kind of seam: a play swaps them for a local
#     dir, and every tar, hash, and git step above them runs for real
#
# .why it is SOURCED, never run
#   - it declares; it acts on naught until a caller asks
#   - it sets no shell option, so a caller's `set -e` or `nullglob` holds
#
# 🛑 .what it never holds
#   - the bucket name. this repo is public; the name is read from the box,
#     where infra declares it from its one source (`CAMP_GROVE_BUCKET_NAME`)
#   - the grove name. same channel, same reason: a guessed name would let
#     two groves overwrite each other's prefix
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
# .why one list, read by ONE function (grove_backup_tree_rebuilt_dirs): the pack cuts
#   these dirs and the change checks prune them, so a rebuild never repacks a tree
GROVE_BACKUP_REBUILT_DIRS=(node_modules dist build out coverage .next .nuxt .turbo .parcel-cache .cache .temp .log
                           .venv venv __pycache__ .pytest_cache .mypy_cache .tox target .gradle .terraform)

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
# .what v3 = a tree unit carries no untracked or ignored path under `.agent/.actors`: the clones'
#   conversations ride in the tree's own chain (GROVE_BACKUP_CHAIN_DIR_REL), so an append never
#   repacks the tree. a path git TRACKS there is work, and stays in the unit (F8)
GROVE_BACKUP_UNIT_VERSION=3
GROVE_BACKUP_UNIT_GIT_STATE=(HEAD index ORIG_HEAD MERGE_HEAD MERGE_MSG CHERRY_PICK_HEAD rebase-merge rebase-apply)

# .what = the dir of a tree whose untracked paths ride in a chain, apart from the tree unit
# .why declared once: the pack cuts it, the change checks prune it, the chain reads it, and the
#   restore lays it — four readers of one fact
GROVE_BACKUP_CHAIN_DIR_REL=.agent/.actors

# 🛑 .what = every unit version this restore reads — the version a pass writes, and each before it
# .why an object never expires, and a dead grove's agent can never be upgraded: the objects
#   it wrote are all a restore will ever get. so a version bump ADDS a version here and keeps
#   every prior reader, and each version holds a golden object the round trip restores
#   (`prove.grove-backup-round-trip.golden/`) — a reader that drops one turns that play red
GROVE_BACKUP_UNIT_VERSIONS_READ=(2 3)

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
      -- "${GROVE_BACKUP_SECRET_SHAPES[@]}" -- "$GROVE_BACKUP_SECRET_CONTENT" -- "${GROVE_BACKUP_UNIT_GIT_STATE[@]}" --
  } | sha256sum | cut -c1-16
}

# .what = did the pack rules move since this box's last pass? rc 0 = yes. it records <digest>
#   in <dir> (the agent's own dir) as it reads, so a pass cut short and resumed names the
#   move once
# .why the first pass under new rules repacks every unit and lays every chain's base: hours,
#   where a steady pass takes minutes. a commander who reads the journal sees why at its top
# .note a box with no landed pass has no prior rules, so its first pass is no move. a box
#   whose agent landed passes before this record existed ran under other rules
grove_backup_pack_rules_moved() {
  local dir="$1" digest="$2" prior=""
  [[ -f "$dir/rules.digest" ]] && prior="$(cat -- "$dir/rules.digest")"
  printf '%s\n' "$digest" >"$dir/rules.digest.tmp" && mv -f -- "$dir/rules.digest.tmp" "$dir/rules.digest"
  [[ -n "$prior" ]] && { [[ "$prior" != "$digest" ]]; return; }
  [[ -n "$(jq -r '.last_ok // empty' "$dir/status.json" 2>/dev/null)" ]]
}

# .what = does this restore read unit version <v>? rc 0 = yes
grove_backup_unit_version_is_read() {
  local v
  for v in "${GROVE_BACKUP_UNIT_VERSIONS_READ[@]}"; do [[ "$1" == "$v" ]] && return 0; done
  return 1
}

# .what = the suffix a restore writes beside a target it lays, until its last act lands
# .why declared here: the restore writes it, and the walk skips a target that bears it,
#   so a pass never backs up a half-laid tree as if it were whole
GROVE_BACKUP_RESTORE_UNFINISHED_SUFFIX=.grove-restore.unfinished
GROVE_BACKUP_RESTORE_UNFINISHED_MARK=grove-restore.unfinished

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

# .what = is <unit> one of the four shapes a pass writes, each field plain? rc 0 = yes
grove_backup_unit_is_valid() {
  local unit="$1" seg
  local -a segs
  [[ "$unit" =~ ^user=[^/]+/home=[^/]+$ \
     || "$unit" =~ ^user=[^/]+/org=[^/]+/orphan=[^/]+$ \
     || "$unit" =~ ^user=[^/]+/org=[^/]+/repo=[^/]+/setaside=[^/]+$ \
     || "$unit" =~ ^user=[^/]+/org=[^/]+/repo=[^/]+/tree=[^/]+$ ]] || return 1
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

# 🛑 .what = the ONE admit: does an unpacked unit of <class> (tree | files | chain) contain only
#   what a pass writes? rc 0 = yes; else rc 1 and GROVE_BACKUP_UNIT_WHY names the first fault
# .why the reader calls it on what it fetched, and the writer calls it on what it is about
#   to put — its own tar, unpacked — so both ask one question of one set. a writer check of
#   any other set (a file list whose dirs stand for their members, a path joined by hand)
#   can pass where the reader refuses, and a ✓ would stand on a unit that cannot come back
grove_backup_unit_admit() {
  local u="$1" class="$2" rel
  [[ "$class" == tree ]] && { grove_backup_unit_manifest_is_valid "$u"; return; }
  [[ "$class" == chain ]] && { grove_backup_chain_admit "$u"; return; }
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

# .what = the paths of a tree unit that hold a plaintext credential, by shape or by content
#   in:  <path>, and the NUL-separated list of what the unit carries (a dir stands for all under it)
#   out: tree-relative paths, NUL-separated, into <out> — the pack cuts each, the manifest names each
# .why the list is computed, never left to tar's own excludes: a cut tar makes silently is a
#   cut no restore can name, and an edit to a tracked `.npmrc` would vanish with no word
grove_backup_tree_secret_cuts() {
  local path="$1" files="$2" out="$3" rel
  : >"$out"
  [[ -s "$files" ]] || return 0
  (cd "$path" && while IFS= read -r -d '' rel; do
      find "./$rel" \( -name .git -o -name node_modules \) -prune -o \( -type f -o -type l \) -print0 2>/dev/null
    done <"$files") >"$out.all"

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

# a grove slug, and an s3 bucket name — a declaration that fails its shape is a fault
GROVE_BACKUP_SLUG_PATTERN='^[a-z0-9][a-z0-9-]{0,62}$'
GROVE_BACKUP_BUCKET_PATTERN='^[a-z0-9][a-z0-9.-]{1,61}[a-z0-9]$'

# a status older than this reads ✗ STALE: two missed passes of the 3-hour timer, plus an
#   hour for a long pass. it moves with the timer: a bound under one interval reads a
#   healthy box as ✗ between passes
GROVE_BACKUP_STALE_SECS=25200

# a pass at work past this reads ✗, however long it runs: it has run too long to vouch for
GROVE_BACKUP_PASS_BOUND_SECS=43200

# every aws call is bounded, so a hung endpoint fails one run and never holds the timer
GROVE_BACKUP_AWS_TIMEOUT_SECS=900

######################################################################
# the box facts — each a function, so a play can point it at a fixture
######################################################################
grove_backup_name_file()   { printf '/etc/grove/name'; }
grove_backup_bucket_file() { printf '%s' "${GROVE_BACKUP_BUCKET_FILE:-/etc/grove/backup.bucket}"; }
# the grove this one replaced, declared by infra beside the bucket name (S8); absent on a box
#   that replaced none
grove_backup_predecessor_file() { printf '/etc/grove/backup.predecessor'; }
grove_backup_seat_home()   { printf '%s' "$HOME"; }
grove_backup_state_dir()   { printf '%s' "${GROVE_BACKUP_AGENT_DIR:-/var/lib/grove-backup}"; }

# .what = point the admin tier at the dirs a laptop really has, for the forms that run with no box
#   (git.forest.backup.migrate, git.forest.backup.migration.get, git.grove.backup.migration.verify --grove)
# .why the box's own paths (/var/lib/grove-backup, /etc/grove/backup.bucket) are the camp grove's: a
#   non-root admin seat on a laptop can write the first and declares the second nowhere. the admin dir is
#   ${GROVE_BACKUP_ADMIN_DIR:-${XDG_DATA_HOME:-~/.local/share}/grove-backup}:
#   - the plan stamp lives there, never in the box agent's dir (an admin on a camp box leaves its own alone)
#   - the bucket name is read from <admin dir>/backup.bucket (one line) when that file exists, or when the
#     box declares none; a GROVE_BACKUP_BUCKET_FILE already set wins
grove_backup_admin_seat_use() {
  local dir="${GROVE_BACKUP_ADMIN_DIR:-${XDG_DATA_HOME:-${HOME:-}/.local/share}/grove-backup}"
  GROVE_BACKUP_AGENT_DIR="${GROVE_BACKUP_AGENT_DIR:-$dir}"
  if [[ -z "${GROVE_BACKUP_BUCKET_FILE:-}" ]]; then
    if [[ -r "$dir/backup.bucket" || ! -r "$(grove_backup_bucket_file)" ]]; then
      GROVE_BACKUP_BUCKET_FILE="$dir/backup.bucket"
    fi
  fi
}
grove_backup_status_file() { printf '%s/status.json' "$(grove_backup_state_dir)"; }
grove_backup_now()         { date -u +%s; }
# .why a stamp to the nanosecond: an edit in the same second as a pack start, but
#   before it, must never read as newer than the pack
grove_backup_now_precise() { date -u +%s.%N; }
grove_backup_today()       { date -u -d "@$(grove_backup_now)" +%F; }

######################################################################
# .what = may this box write its name's prefix? yes once it claimed it, once it ever
#   ran a GOOD pass (a status whose `last_ok` is set: a box enrolled before the claim),
#   or while the prefix is empty
#
# 🛑 .why never the bare status file: every early exit writes a FAILED status, the
#   guard's own refusal and a reach that fails before the guard included. so a status
#   file proves only that the agent ran, never that this box wrote the prefix
#
# .why a rebuild may keep its name (`howto.adopt-a-replacement-grove`, the mirror case).
#   its first pass would put fresh, near-empty units over the dead grove's latest, and a
#   restore would lay those. so a box writes a prefix that holds objects only once a human
#   adopts it (`grove-backup --adopt`). the claim lands before the first put, so a first
#   pass cut short never reads its own objects as a stranger's
######################################################################
grove_backup_prefix_is_ours() {
  local state="$1" index="$2"
  [[ -e "$state/prefix.claimed" ]] && return 0
  [[ -n "$(jq -r '.last_ok // empty' "$state/status.json" 2>/dev/null)" ]] && return 0
  [[ ! -s "$index" ]]
}
grove_backup_prefix_claim() {
  [[ -e "$1/prefix.claimed" ]] || grove_backup_now >"$1/prefix.claimed"
}
grove_backup_iso()         { date -u -d "@$1" +%Y-%m-%dT%H:%MZ; }

######################################################################
# .what = read a one-line declaration from the box, three-valued
#
# 🛑 .three answers, never two
#   rc 0 = declared (the value on stdout) · rc 1 = absent or empty ·
#   rc 2 = present and unreadable, a dir, or a value outside its shape.
#   rc 2 is a FAULT and never a decline: read as "absent", it would send the
#   human to infra for a file that is there and broken
#
# usage: value="$(grove_backup_decl_read "$file" "$pattern")"; rc=$?
######################################################################
grove_backup_decl_read() {
  local file="$1" pattern="$2" value
  [[ -e "$file" ]] || return 1
  [[ -f "$file" && -r "$file" ]] || return 2
  value="$(head -n 1 "$file")"
  value="${value//[[:space:]]/}"
  [[ -n "$value" ]] || return 1
  [[ "$value" =~ $pattern ]] || return 2
  printf '%s\n' "$value"
}

######################################################################
# .what = run one aws call, bounded, and sort its failure into a CAUSE
#
# .why a wrapper
#   - the reach order needs to tell "no credential" from "denied" from a blip,
#     and only the cli's own stderr knows which. one sort, declared once
#   - the stdout goes to a FILE, never through `$(…)`: a subshell would drop the
#     fault vars this sets, and the caller would read a blank cause
#
# rc: 0 ok · 3 denied (GROVE_BACKUP_AWS_VERB names the verb) · 4 no credential ·
#     5 a run-time fault (GROVE_BACKUP_AWS_ERR) · 6 the key is absent
#
# usage: grove_backup_aws s3:PutObject /dev/null s3 cp …
######################################################################
grove_backup_aws() {
  local verb="$1" out="$2" errf rc
  shift 2
  errf="$(mktemp)" || { GROVE_BACKUP_AWS_ERR="💥 MalfunctionError: mktemp failed, so aws's words could not be kept (check TMPDIR and the disk)"; return 1; }
  # -k: a bare timeout only asks; a TERM-deaf aws would hold the call past its bound
  timeout -k 30 "$GROVE_BACKUP_AWS_TIMEOUT_SECS" aws "$@" >"$out" 2>"$errf" </dev/null
  rc=$?
  GROVE_BACKUP_AWS_ERR="$(head -c 400 "$errf" | tr '\n' ' ')"
  rm -f "$errf"
  [[ "$rc" -eq 0 ]] && return 0

  GROVE_BACKUP_AWS_VERB="$verb"
  case "$GROVE_BACKUP_AWS_ERR" in
    *AccessDenied*|*"(403)"*|*Forbidden*) return 3 ;;
    *"Unable to locate credentials"*|*NoCredentialProviders*|*ExpiredToken*|*InvalidClientTokenId*|*"Error when retriev"*|*"credential provider"*) return 4 ;;
    *NoSuchKey*|*"(404)"*|*"Not Found"*) return 6 ;;
  esac
  [[ "$rc" -eq 124 || "$rc" -eq 137 ]] && GROVE_BACKUP_AWS_ERR="no answer from aws in ${GROVE_BACKUP_AWS_TIMEOUT_SECS}s"
  [[ "$rc" -eq 127 ]] && GROVE_BACKUP_AWS_ERR="the aws cli is absent from PATH"
  return 5
}

######################################################################
# the s3 seam — every call the backup and the restore make, one function each
#
# .why each is its own function: a play swaps them for a local dir, so the
#   tar, hash, git, and lay steps above them all run for real
######################################################################

# the credential, asked on its own: GetCallerIdentity needs no grant, so a
# failure here is the credential and never the policy
grove_backup_s3_whoami() {
  grove_backup_aws sts:GetCallerIdentity /dev/null sts get-caller-identity
}

# every key under a prefix → "key<TAB>last-modified<TAB>class" lines in $2
# .why read as json, never text: s3 allows a tab or a newline inside a key, and a text read
#   splits on both, so a key could forge the last-modified column latest is chosen by
grove_backup_s3_list() {
  local prefix="$1" out="$2" raw rc
  raw="$(mktemp)"
  grove_backup_aws s3:ListBucket "$raw" s3api list-objects-v2 \
    --bucket "$GROVE_BACKUP_BUCKET" --prefix "$prefix" \
    --query 'Contents[].[Key,LastModified,StorageClass]' --output json
  rc=$?
  [[ "$rc" -eq 0 ]] && { grove_backup_s3_list_rows "$raw" "$out" || rc=1; }
  rm -f "$raw"
  return "$rc"
}

# .what = a list call's json → its rows, each admitted by its grammar, in <out>; each row
#   dropped is counted and named on stderr, as json, any byte outside print shown as `?`
# .why the ONE seam every lister reads through (the agent's latest, `get`, the restore): a key
#   with a control byte, a last-modified or a class outside its shape, is no row a put wrote
# usage: grove_backup_s3_list_rows <json file> <out>
GROVE_BACKUP_S3_ROW_ADMIT='type == "array" and length == 3
  and (.[0] | type == "string" and (test("[\u0001-\u001f\u007f-\u009f]") | not))
  and (.[1] | type == "string" and test("^[0-9]{4}-[0-9]{2}-[0-9]{2}T[0-9]{2}:[0-9]{2}:[0-9]{2}(\\.[0-9]+)?(Z|[+-][0-9]{2}:[0-9]{2})$"))
  and (.[2] | type == "string" and test("^[A-Z_]{1,32}$"))'
grove_backup_s3_list_rows() {
  local json="$1" out="$2" n
  jq -r "(. // [])[] | select($GROVE_BACKUP_S3_ROW_ADMIT) | @tsv" "$json" >"$out" || return 1
  n="$(jq "[(. // [])[] | select(($GROVE_BACKUP_S3_ROW_ADMIT) | not)] | length" "$json")" || return 1
  [[ "$n" -eq 0 ]] && return 0
  echo "⚠️ $(grove_backup_plural "$n" "listed row") dropped: no put writes a row of that shape" >&2
  jq -r "(. // [])[] | select(($GROVE_BACKUP_S3_ROW_ADMIT) | not) | @json" "$json" \
    | LC_ALL=C tr -c '\040-\176\n' '?' | awk 'NR <= 8 { print "   · " $0 }' >&2
  return 0
}

# the grove prefixes at the bucket root → one `grove=<slug>/` per line in $1
grove_backup_s3_prefixes() {
  local out="$1" raw rc
  raw="$(mktemp)"
  grove_backup_aws s3:ListBucket "$raw" s3api list-objects-v2 \
    --bucket "$GROVE_BACKUP_BUCKET" --delimiter / \
    --query 'CommonPrefixes[].Prefix' --output json
  rc=$?
  [[ "$rc" -eq 0 ]] && { jq -r '(. // [])[] | strings | select(test("[\u0001-\u001f\u007f-\u009f]") | not)' "$raw" >"$out" || rc=1; }
  rm -f "$raw"
  return "$rc"
}

# one object's facts → "sha256<TAB>class<TAB>restore" in $2 (`None` where unset)
grove_backup_s3_head() {
  local key="$1" out="$2"
  grove_backup_aws s3:GetObject "$out" s3api head-object \
    --bucket "$GROVE_BACKUP_BUCKET" --key "$key" \
    --query '[Metadata.sha256,StorageClass,Restore]' --output text
}

# .what = a write's key must sit in this grove's bound, else rc 7 with the cause named [i008]
# .why the one write path: a hand-composed key would reach the bucket policy and read as an
#   infra refusal; this names the box-side defect where it is made. rc 7 is its own code, apart
#   from the rc 6 an absent key answers; a retry reads the same key and names the same defect
grove_backup_assert_in_bound() {
  grove_backup_key_is_in_bound "$1" && [[ "$1" == "grove=$GROVE_BACKUP_GROVE/"* ]] && return 0
  GROVE_BACKUP_AWS_ERR="✋ ConstraintError: a write names '$1', outside grove=$GROVE_BACKUP_GROVE/$GROVE_BACKUP_BOUND_INSIDE/; build each written key with grove_backup_key or grove_backup_chain_key"
  return 7
}

grove_backup_s3_put() {
  local file="$1" key="$2" sha="$3"
  grove_backup_assert_in_bound "$key" || return
  grove_backup_aws s3:PutObject /dev/null s3 cp "$file" "s3://$GROVE_BACKUP_BUCKET/$key" \
    --metadata "sha256=$sha" --only-show-errors --no-progress
}

# .what = copy one object to another key, within the bucket: no download, its metadata (the
#   sha256) kept [i011]
# .why the move into the bound [a003]: it reads the old address and writes its twin under the
#   grove's own seat
# ⚠️ the source goes in RAW: the api asks for a url-encoded source, and the cli encodes it itself.
#   encoded here too, `grove=` leaves as `grove%253D`, and s3 answers NoSuchKey on every copy
#   (clamp: prove.grove-backup-copy-source-on-the-wire)
grove_backup_s3_copy() {
  local src="$1" dst="$2"
  grove_backup_assert_in_bound "$dst" || return
  grove_backup_aws s3:CopyObject /dev/null s3api copy-object \
    --bucket "$GROVE_BACKUP_BUCKET" --copy-source "$GROVE_BACKUP_BUCKET/$src" --key "$dst" --metadata-directive COPY
}

grove_backup_s3_get() {
  local key="$1" file="$2"
  grove_backup_aws s3:GetObject /dev/null s3 cp "s3://$GROVE_BACKUP_BUCKET/$key" "$file" \
    --only-show-errors --no-progress
}

grove_backup_s3_thaw() {
  local key="$1"
  grove_backup_aws s3:RestoreObject /dev/null s3api restore-object \
    --bucket "$GROVE_BACKUP_BUCKET" --key "$key" \
    --restore-request '{"Days":7,"GlacierJobParameters":{"Tier":"Standard"}}'
}

######################################################################
# .what = walk the reach in its WRITTEN order; the first that fails is the cause
#
# 🛑 .the order is the contract (vision `.reach order`)
#   grove name → bucket name → credential. the verb's grant is the fourth, and
#   only a real call can ask it, so each caller reports `access denied` itself
#   - a fresh hetzner box that lacks the bucket AND its identity reports the
#     bucket. it never probes a credential with no bucket to aim it at
#   - a retry cures none of these, so each fails the whole run
#
# usage: grove_backup_reach_check yes|no    # yes = this caller needs the grove name
#   sets GROVE_BACKUP_GROVE, GROVE_BACKUP_BUCKET
#   on a failure: GROVE_BACKUP_CAUSE + GROVE_BACKUP_FIX, and rc 2
######################################################################
grove_backup_reach_check() {
  local need_name="$1" file rc
  GROVE_BACKUP_CAUSE="" GROVE_BACKUP_FIX=""

  # 1. the grove name — a backup's own prefix. a restore names its source instead
  if [[ "$need_name" == yes ]]; then
    file="$(grove_backup_name_file)"
    GROVE_BACKUP_GROVE="$(grove_backup_decl_read "$file" "$GROVE_BACKUP_SLUG_PATTERN")"
    rc=$?
    if [[ "$rc" -eq 1 ]]; then
      GROVE_BACKUP_CAUSE="grove name undeclared"
      GROVE_BACKUP_FIX="owed by ahbode/infrastructure: the grove name, declared at $file (owed item 2)"
      return 2
    fi
    if [[ "$rc" -ne 0 ]]; then
      GROVE_BACKUP_CAUSE="grove name unreadable"
      GROVE_BACKUP_FIX="$file is present and holds no readable slug; owed by ahbode/infrastructure, which writes it"
      return 2
    fi
  fi

  # 2. the bucket name
  file="$(grove_backup_bucket_file)"
  GROVE_BACKUP_BUCKET="$(grove_backup_decl_read "$file" "$GROVE_BACKUP_BUCKET_PATTERN")"
  rc=$?
  if [[ "$rc" -eq 1 ]]; then
    GROVE_BACKUP_CAUSE="bucket name undeclared"
    GROVE_BACKUP_FIX="owed by ahbode/infrastructure: the bucket name, declared on the box at $file (owed item 1)"
    # the admin tier's own copy (grove_backup_admin_seat_use): the human writes it, one line
    [[ -n "${GROVE_BACKUP_BUCKET_FILE:-}" ]] && GROVE_BACKUP_FIX="write the bucket's name, one line, at $file: the admin tier declares it here, on a seat with no box"
    return 2
  fi
  if [[ "$rc" -ne 0 ]]; then
    GROVE_BACKUP_CAUSE="bucket name unreadable"
    GROVE_BACKUP_FIX="$file is present and holds no readable bucket name; owed by ahbode/infrastructure, which writes it"
    return 2
  fi

  # 3. the credential — the default chain, so ec2 and hetzner take one path
  grove_backup_s3_whoami
  rc=$?
  if [[ "$rc" -eq 4 ]]; then
    GROVE_BACKUP_CAUSE="no aws credential"
    GROVE_BACKUP_FIX="owed by ahbode/infrastructure: this grove's aws identity — the instance profile on ec2, roles anywhere on hetzner (infra#64, part 3)"
    return 2
  fi
  if [[ "$rc" -ne 0 ]]; then
    GROVE_BACKUP_CAUSE="aws unreachable"
    GROVE_BACKUP_FIX="the credential probe failed (${GROVE_BACKUP_AWS_ERR:-no stderr}); a transient reach heals on the next timed pass, or retry now: sudo systemctl start grove-backup.service"
    return 2
  fi
  return 0
}

# .what = the cause and fix for a grant the bucket refused (the fourth reach)
# .why the grant reaches this grove and its declared predecessor alone (S8): a refusal there
#   is infra's to fix; a refusal anywhere else is the isolation line at work
grove_backup_cause_denied() {
  GROVE_BACKUP_CAUSE="access denied: ${GROVE_BACKUP_AWS_VERB:-s3}"
  GROVE_BACKUP_FIX="the grant refused it. a box writes only under grove=<its slug>/$GROVE_BACKUP_BOUND_INSIDE/ [g001], and reads its own grove and its declared predecessor alone: on those, owed by ahbode/infrastructure (the per-grove grant); on any other grove, the admin tier holds it"
}

######################################################################
# .what = the groves this box may read: its own, then its declared predecessor
# .why a grant scoped per grove refuses the fleet-wide list (S8), so a box names the groves it
#   reaches from its own declarations, never from the bucket
######################################################################
# .note = rc 2 when a declaration is present and broken: a fault, never read as absent
grove_backup_groves_in_reach() {
  local file g rc
  for file in "$(grove_backup_name_file)" "$(grove_backup_predecessor_file)"; do
    g="$(grove_backup_decl_read "$file" "$GROVE_BACKUP_SLUG_PATTERN")"; rc=$?
    [[ "$rc" -eq 2 ]] && { GROVE_BACKUP_DECL_BROKEN="$file"; return 2; }
    [[ "$rc" -eq 0 ]] && printf '%s\n' "$g"
  done
  return 0
}

######################################################################
# keys — the one shape every object takes
#
#   grove=<slug>/bound=inside/user=<seat>/org=<org>/repo=<repo>/tree=<dir>/date=<YYYY-MM-DD>.tar.gz
#   grove=<slug>/bound=inside/user=<seat>/home=<.claude|.rhachet>/date=<YYYY-MM-DD>.tar.gz
#
# .why `date=` marks the day a unit last CHANGED, never the day of the run: an
#   untouched clone is put once per refresh age (F8, S8)
# .why a clone's `tree=` is its repo name: the clone is the tree its repo contains
# .why `bound=inside/` [i008, g001]: a grove writes only its own bound. the bucket policy
#   refuses a put outside the allowed shapes, so this builder (and grove_backup_chain_key) is
#   the one place a write's address is made. the old lane, `grove=<slug>/user=…`, is read
#   until infra's purge, and written by naught but the move's copy into the bound
######################################################################
GROVE_BACKUP_BOUND_INSIDE='bound=inside'
grove_backup_key() { printf 'grove=%s/%s/%s/date=%s.tar.gz' "$1" "$GROVE_BACKUP_BOUND_INSIDE" "$2" "$3"; }

# .what = a key with its lane dropped: `grove=<slug>/<rest>`, the same for its old address and
#   its twin in the bound; rc 1 for a key in any other bound (an intake, a probe) [i009]
# .why the ONE parse: a subject's id, a mark's match, and the move's twin all read through it
grove_backup_key_rel() {
  local key="$1" g rest
  [[ "$key" == grove=?*/* ]] || return 1
  g="${key%%/*}"
  rest="${key#*/}"
  [[ "$rest" == bound=* && "$rest" != "$GROVE_BACKUP_BOUND_INSIDE"/* ]] && return 1
  [[ "$rest" == "$GROVE_BACKUP_BOUND_INSIDE"/* ]] && rest="${rest#"$GROVE_BACKUP_BOUND_INSIDE"/}"
  printf '%s/%s' "$g" "$rest"
}

# .what = is this key in the grove's own bound? rc 0 = yes; an old-lane key answers no
grove_backup_key_is_in_bound() { [[ "${1#grove=*/}" == "$GROVE_BACKUP_BOUND_INSIDE"/* ]]; }

# .what = the twin in the bound of an old-lane key: `grove=<slug>/bound=inside/<rest>`
grove_backup_key_twin() { printf '%s/%s/%s' "${1%%/*}" "$GROVE_BACKUP_BOUND_INSIDE" "${1#*/}"; }

######################################################################
# .what = one grove's objects, both lanes, merged: "key<TAB>lastmod<TAB>class" in <out>,
#   one line per snapshot; the raw lines of both lanes in <out>.raw, for the move
#
# .the merge [i010, i011]
#   - a snapshot in the bound wins: its line names the bound's key
#   - its lastmod is the old copy's while one is listed: a copy is stamped the moment it
#     lands, and that stamp would read a moved 11-30 snapshot as newer than a 12-05 one
#   - an old-lane snapshot with no twin in the bound is the fallback, named by its old key
#   - a key in any other bound (an intake, a probe) is dropped: it is no subject [i009]
#
# .two lists, never the grove's whole prefix
#   - a peer's grant reads the bound alone [a007]: a list of `grove=<g>/` would be refused
#   - the old lane's list may be refused to a peer: the merge proceeds on the bound, and
#     GROVE_BACKUP_OLD_LANE_UNREAD=1 names the edge for the reader [i013]
#
# rc: as grove_backup_s3_list, of the bound's list
######################################################################
grove_backup_s3_list_grove() {
  local g="$1" out="$2" rc
  GROVE_BACKUP_OLD_LANE_UNREAD=0
  grove_backup_s3_list "grove=$g/$GROVE_BACKUP_BOUND_INSIDE/" "$out.inside" || { rc=$?; rm -f "$out.inside"; return "$rc"; }
  grove_backup_s3_list "grove=$g/user=" "$out.old"
  rc=$?
  [[ "$rc" -eq 3 ]] && { GROVE_BACKUP_OLD_LANE_UNREAD=1; : >"$out.old"; rc=0; }
  [[ "$rc" -ne 0 ]] && { rm -f "$out.inside" "$out.old"; return "$rc"; }
  cat "$out.inside" "$out.old" >"$out.raw"
  rm -f "$out.inside" "$out.old"
  grove_backup_index_merge <"$out.raw" >"$out"
}

# .what = lines of both lanes on stdin → one line per snapshot, by the merge rule above
grove_backup_index_merge() {
  awk -F'\t' -v bound="$GROVE_BACKUP_BOUND_INSIDE/" '
    {
      k = $1
      if (k !~ /^grove=[^\/]+\//) next
      g = substr(k, 1, index(k, "/"))
      r = substr(k, length(g) + 1)
      lane = "old"
      if (index(r, bound) == 1) { lane = "in"; r = substr(r, length(bound) + 1) }
      else if (r ~ /^bound=/) next
      id = g r
      if (!(id in seen)) { seen[id] = 1; order[++n] = id }
      if (lane == "in") { ik[id] = $1; il[id] = $2; ic[id] = $3 }
      else { ok[id] = $1; ol[id] = $2; oc[id] = $3 }
    }
    END {
      for (i = 1; i <= n; i++) {
        id = order[i]
        if (id in ik) print ik[id] "\t" ((id in ol) ? ol[id] : il[id]) "\t" ic[id]
        else print ok[id] "\t" ol[id] "\t" oc[id]
      }
    }'
}

######################################################################
# .what = the move into the bound: copy each old-lane snapshot with no twin in the bound to its
#   twin, within the bucket
# usage: grove_backup_move_into_bound <raw lines of both lanes> <failures file>
#   sets GROVE_BACKUP_MOVE_COPIED · _LEFT · _REFUSED (counts); a copy refused or
#   failed is named in <failures>, kind "move"
# rc: 0 when naught refused or failed · 2 when any copy did not land
#
# .why a copy, never a re-put [i011]: each snapshot keeps its day and its content, and the
#   fleet pays no second upload. a findsert [i012]: a twin present is left as is, so a run cut
#   short, or run again, converges. the old address stays until infra's purge [i010, a004]
# .why in lastmod order: a copy is stamped the moment it lands, and the merge reads the old
#   copy's lastmod while one is listed, so the order of the copies never changes which is newest
# .why an archived snapshot is counted and named, never silent: a copy cannot read it before a
#   thaw, which is the admin's; the newest stays out of archive [a005], so a hit here is a
#   break of a005 the pass surfaces
######################################################################
grove_backup_class_needs_thaw() { [[ "$1" == DEEP_ARCHIVE || "$1" == GLACIER ]]; }

# .what = the cause a failed copy names, from the copy's rc: 3 is the denied grant
grove_backup_move_fail_why_get() {
  [[ "$1" -eq 3 ]] && { echo "access denied: s3:CopyObject"; return 0; }
  echo "the copy failed: ${GROVE_BACKUP_AWS_ERR:-no stderr}"
}

grove_backup_move_into_bound() {
  local raw="$1" failures="$2" key class twin rc subj
  GROVE_BACKUP_MOVE_COPIED=0 GROVE_BACKUP_MOVE_LEFT=0 GROVE_BACKUP_MOVE_REFUSED=0 GROVE_BACKUP_MOVE_AWAIT=0
  while IFS=$'\t' read -r key class; do
    [[ -n "$key" ]] || continue
    if grove_backup_class_needs_thaw "${class:-STANDARD}"; then
      # an archived snapshot is no failure and no silence: the pass names it, and an admin thaws it [a005]
      GROVE_BACKUP_MOVE_AWAIT=$((GROVE_BACKUP_MOVE_AWAIT + 1))
      subj="$(grove_backup_key_unit "$key")"
      subj="${subj%/chain=*}"
      jq -nc --arg unit "$subj" --arg key "$key" --arg leaf "${key##*"$subj"/}" --arg class "$class" \
        '{ unit: $unit, kind: "thaw", key: $key, leaf: $leaf, why: ("in " + $class + ": a copy reads it only after an admin thaw") }' >>"$failures"
      continue
    fi
    twin="$(grove_backup_key_twin "$key")"
    grove_backup_s3_copy "$key" "$twin"
    rc=$?
    if [[ "$rc" -eq 0 ]]; then
      GROVE_BACKUP_MOVE_COPIED=$((GROVE_BACKUP_MOVE_COPIED + 1))
      continue
    fi
    [[ "$rc" -eq 3 ]] && GROVE_BACKUP_MOVE_REFUSED=$((GROVE_BACKUP_MOVE_REFUSED + 1))
    [[ "$rc" -ne 3 ]] && GROVE_BACKUP_MOVE_LEFT=$((GROVE_BACKUP_MOVE_LEFT + 1))
    # its subject, and the snapshot within it: `date=<day>.tar.gz`, or `chain=<ts>/seg=NNNN.tar.gz`
    subj="$(grove_backup_key_unit "$key")"
    subj="${subj%/chain=*}"
    jq -nc --arg unit "$subj" --arg key "$key" --arg leaf "${key##*"$subj"/}" \
      --arg why "$(grove_backup_move_fail_why_get "$rc")" \
      '{ unit: $unit, kind: "move", key: $key, leaf: $leaf, why: $why }' >>"$failures"
  done < <(grove_backup_move_todo "$raw")
  [[ $((GROVE_BACKUP_MOVE_REFUSED + GROVE_BACKUP_MOVE_LEFT)) -eq 0 ]]
}

# .what = the old-lane snapshots the move copies, in lastmod order: "key<TAB>class"
# .why latest only [i016]: per subject, the newest tree snapshot and the newest chain (every
#   segment of it); older history is redundant, and a copy of it would double the bytes the move
#   exists to cut. a kind the bound already contains for a subject is left: the bound is newer
grove_backup_move_todo() {
  awk -F'\t' -v bound="$GROVE_BACKUP_BOUND_INSIDE/" '
    # sets subj, kind ("t" tree, "c" chain), stamp, seg; rc 1 when the rest names a snapshot
    function parse(r) {
      if (match(r, /\/date=[^\/]*$/)) { subj = substr(r, 1, RSTART - 1); kind = "t"; stamp = ""; seg = ""; return 1 }
      if (match(r, /\/chain=[^\/]*\/seg=[^\/]*$/)) {
        subj = substr(r, 1, RSTART - 1); stamp = substr(r, RSTART + 7); sub(/\/.*/, "", stamp)
        seg = substr(r, RSTART + RLENGTH - 11, 4); kind = "c"; return 1 }
      return 0
    }
    { k = $1; if (k !~ /^grove=[^\/]+\//) next
      g = substr(k, 1, index(k, "/")); r = substr(k, length(g) + 1)
      if (index(r, bound) == 1) {
        inb[k] = 1
        if (parse(substr(r, length(bound) + 1))) {
          inbound[g subj SUBSEP kind] = 1
          if (kind == "c" && stamp > bstamp[g subj]) bstamp[g subj] = stamp }
        next }
      if (r ~ /^bound=/) next
      if (!parse(r)) next
      id = g subj SUBSEP kind
      # a tree ranks by its lastmod, the stamp the bucket put on it, never the key text; a chain
      # by its stamp, and only a chain whose base landed counts [units_latest, chain_segs]
      rank = (kind == "t") ? $2 "\t" k : stamp
      if (kind == "c" && seg == "0000") based[id SUBSEP stamp] = 1
      old[NR] = k; oid[NR] = id; osubj[NR] = g subj; okind[NR] = kind; ostamp[NR] = stamp; orank[NR] = rank; olm[NR] = $2; ocls[NR] = $3 }
    END {
      for (n in old) {
        id = oid[n]
        if (okind[n] == "c" && !((id SUBSEP ostamp[n]) in based)) continue
        if (!(id in top) || orank[n] > top[id]) top[id] = orank[n] }
      for (n in old) {
        id = oid[n]
        if (!(id in top) || orank[n] != top[id]) continue
        k = old[n]; g = substr(k, 1, index(k, "/"))
        # a tree in the bound is newer than any in the old lane. a chain in the bound is newer only
        # with a later stamp: the same stamp is this chain, cut short, and its rest is still owed
        if (okind[n] == "t" && (id in inbound)) continue
        if (okind[n] == "c" && bstamp[osubj[n]] > ostamp[n]) continue
        if ((g bound substr(k, length(g) + 1)) in inb) continue
        print olm[n] "\t" k "\t" ocls[n] } }' "$1" \
    | LC_ALL=C sort -t$'\t' -k1,1 -k2,2 | cut -f2,3
}

# how many copies that did not land a pass names in full; the rest are counted
GROVE_BACKUP_MOVE_NAMED_MAX=8

# .what = the move line a pass prints, empty when there was naught to move
grove_backup_move_line() {
  local done_n="$GROVE_BACKUP_MOVE_COPIED" left=$((GROVE_BACKUP_MOVE_LEFT + GROVE_BACKUP_MOVE_REFUSED)) await="${GROVE_BACKUP_MOVE_AWAIT:-0}" note=""
  [[ "$await" -gt 0 ]] && note=" · a thaw is owed for $(grove_backup_plural "$await" snapshot): an admin thaws $([[ "$await" -eq 1 ]] && echo it || echo each), then the next pass copies $([[ "$await" -eq 1 ]] && echo it || echo them)"
  [[ $((done_n + left + await)) -eq 0 ]] && return 0
  if [[ "$left" -eq 0 && "$await" -gt 0 && "$done_n" -eq 0 ]]; then
    echo "   ✗ the move into $GROVE_BACKUP_BOUND_INSIDE/: 0 copied${note}"
    return 0
  fi
  if [[ "$left" -eq 0 && "$await" -gt 0 ]]; then
    echo "   ✗ the move into $GROVE_BACKUP_BOUND_INSIDE/: $(grove_backup_plural "$done_n" snapshot) copied · each keeps its day · no upload${note}"
    return 0
  fi
  if [[ "$left" -eq 0 ]]; then
    echo "   ⏳ the move into $GROVE_BACKUP_BOUND_INSIDE/: $(grove_backup_plural "$done_n" snapshot) copied, 0 left · each keeps its day · no upload"
    return 0
  fi
  # a grant that refused every copy that failed says "refused"; any other cause says "not moved"
  local verb="not moved"
  [[ "$GROVE_BACKUP_MOVE_LEFT" -eq 0 ]] && verb="refused"
  echo "   ✗ the move into $GROVE_BACKUP_BOUND_INSIDE/: $done_n of $((done_n + left)) copied · $left $verb${note}"
}

# .what = the key in <index> of the same snapshot as <key>, in whichever lane the index names it;
#   rc 1 when the index lists no such snapshot
# .why a mark names the key it was put or found at; after the move that snapshot's index line
#   names its twin in the bound, and the mark must still vouch for it, or every subject would
#   pack again and every chain lay a fresh base
grove_backup_index_key_of() {
  local index="$1" rel
  rel="$(grove_backup_key_rel "$2")" || return 1
  awk -F'\t' -v rel="$rel" -v bound="$GROVE_BACKUP_BOUND_INSIDE/" '
    { k = $1; g = substr(k, 1, index(k, "/")); r = substr(k, length(g) + 1)
      if (index(r, bound) == 1) r = substr(r, length(bound) + 1)
      if (g r == rel) { print $1; f = 1; exit } }
    END { exit !f }' "$index"
}

######################################################################
# .what = is a key's date at or past the refresh age?
# .why infra's archive rule moves a `keep` snapshot to `DEEP_ARCHIVE` 30 days after it was put,
#   and an archived object locks camper out (S8; the archive is ahbode/infrastructure's). a live
#   unit put again at 21 days keeps its latest object in reach, so the box restores it with no
#   admin thaw
######################################################################
GROVE_BACKUP_REFRESH_DAYS=21
grove_backup_key_is_stale() {
  local day="${1##*date=}" epoch
  day="${day%.tar.gz}"
  [[ "$day" =~ ^[0-9]{4}-[0-9]{2}-[0-9]{2}$ ]] || return 1
  epoch="$(date -u -d "$day" +%s 2>/dev/null)" || return 1
  (( $(grove_backup_now) - epoch >= GROVE_BACKUP_REFRESH_DAYS * 86400 ))
}

# .what = the first line of tar's own messages on stdin, without tar's `tar: ` lead (the caller says `tar failed:`)
grove_backup_tar_line() { local l; l="$(head -n 1)"; printf '%s' "${l#tar: }"; }

# .what = "1 commit", "3 commits" — a count with its noun, singular at one
# usage: grove_backup_plural <n> <noun> [<plural noun>]   (the third for a noun that takes no bare -s: entry → entries)
# .why prefixed: the provision verify sources this library into the runner's own shell
grove_backup_plural() { [[ "$1" -eq 1 ]] && printf '1 %s' "$2" || printf '%s %s' "$1" "${3:-${2}s}"; }

# .what = top-level bucket prefixes on stdin → one grove slug per line
# .why the bucket holds prefixes that are no grove's (infra keeps a `probe/` one);
#   read as a grove, each would render a row with no backup and a made-up date
# .why the slug meets the grammar a `--from` meets: a prefix no `--from` accepts names no
#   grove to read, and its raw text would reach the terminal as typed
grove_backup_groves_of_prefixes() {
  local p
  while IFS= read -r p; do
    [[ "$p" == grove=?*/ ]] || continue
    p="${p#grove=}"
    p="${p%/}"
    [[ "$p" =~ $GROVE_BACKUP_SLUG_PATTERN ]] || continue
    printf '%s\n' "$p"
  done
}

# the unit id of a key: drop `grove=<slug>/`, its lane, and `/date=….tar.gz`; a key in any
#   other bound prints naught, rc 1 [i009]
grove_backup_key_unit() {
  local key
  key="$(grove_backup_key_rel "$1")" || return 1
  key="${key#grove=*/}"
  printf '%s' "${key%/date=*}"
}

# .what = the chain unit id of each segment key in <keys file> (its first field): drop `grove=<slug>/`,
#   its lane, and `/chain=…/seg=NNNN.tar.gz`; a key that is no segment, or sits in another bound, prints naught
grove_backup_chain_units_of_keys() {
  awk -F'\t' -v bound="$GROVE_BACKUP_BOUND_INSIDE/" '{ k = $1; sub(/^grove=[^\/]*\//, "", k)
    if (index(k, bound) == 1) k = substr(k, length(bound) + 1); else if (k ~ /^bound=/) next
    if (k ~ /\/chain=[^\/]*\/seg=[0-9]+\.tar\.gz$/) { sub(/\/chain=.*$/, "", k); print k } }' "$1"
}

# clone | worktree | orphan | setaside | home, from a unit id
grove_backup_unit_kind() {
  local unit="$1" repo tree
  [[ "$unit" == */home=* ]] && { printf 'home'; return; }
  [[ "$unit" == */orphan=* ]] && { printf 'orphan'; return; }
  [[ "$unit" == */setaside=* ]] && { printf 'setaside'; return; }
  repo="${unit#*/repo=}"; repo="${repo%%/*}"
  tree="${unit##*/tree=}"
  [[ "$repo" == "$tree" ]] && { printf 'clone'; return; }
  printf 'worktree'
}

# .what = how a kind rides: `tree` (a clone or a worktree, with its git state) or `files`
#   (a home dir, an orphan, a set-aside: plain files alone)
# .why ONE map, read by the agent's pack and the restore's lay, so a new kind is named once
grove_backup_unit_class() {
  case "$1" in
    clone|worktree) printf tree ;;
    *) printf files ;;
  esac
}

# the field <name>= of a unit id
grove_backup_unit_field() {
  local unit="$1" name="$2" value
  [[ "/$unit/" == */"$name"=* ]] || return 1
  value="${unit#*"$name"=}"
  printf '%s' "${value%%/*}"
}

# .what = is the reach fault one a retry may cure (no answer), rather than one a human fixes?
# .why the exit follows the cause: a transient fault is a malfunction (1), a credential,
#   a bucket name, or a grant is a constraint (2)
grove_backup_cause_is_transient() {
  [[ "${GROVE_BACKUP_CAUSE:-}" == "aws unreachable" || "${GROVE_BACKUP_CAUSE:-}" == "the list failed" ]]
}

# the day a key's unit last changed: its `date=` value; for a chain segment, its chain's day
grove_backup_key_day() {
  local day
  if grove_backup_key_is_chain "$1"; then
    day="${1##*/chain=}"
    printf '%s' "${day%%T*}"
    return 0
  fi
  day="${1##*/date=}"
  printf '%s' "${day%.tar.gz}"
}

# a unit id with its seat (`user=<seat>/`) dropped, for display under that seat
grove_backup_unit_without_seat() { printf '%s' "${1#user=*/}"; }

# .what = the order a unit lays in: 1 clone · 2 worktree · 3 orphan or set-aside · 4 home
# .why a worktree needs its clone laid first; plain files come last. the list reads the
#   same order, so what a human sees is what `--all` will do
grove_backup_unit_rank() {
  case "$(grove_backup_unit_kind "$1")" in
    clone) printf 1 ;; worktree) printf 2 ;; orphan|setaside) printf 3 ;; *) printf 4 ;;
  esac
}

# (the newest rules, `units_latest` · `units_listed` · `units_latest_field` · `chain_segs`, live in grove.backup.snapshots.sh)

# .what = one seat's units from a units_latest file, in the order `--all` lays them
#   (grove_backup_unit_rank): a worktree finds its clone laid first
grove_backup_units_in_lay_order() {
  local file="$1" seat="$2" unit
  awk -F'\t' -v me="user=$seat/" 'index($1, me) == 1 { print $1 }' "$file" \
    | while read -r unit; do printf '%s %s\n' "$(grove_backup_unit_rank "$unit")" "$unit"; done \
    | sort | cut -d' ' -f2-
}

# .what = the newest last-modified of a SNAPSHOT in a list file ("key<TAB>lastmod<TAB>class"), as
#   `YYYY-MM-DDTHH:MMZ`; the raw stamp when it does not parse; empty when no snapshot is listed
# .why `date -d ""` answers today's midnight, so an empty list would read as a backup today
# .why a dot prefix names a record beside the snapshots (the migration receipt, `.proof/`), put after
#   the last backup: it is no backup, so it never sets the date (the rule is grove_backup_key_is_snapshot's,
#   `*/.*`, written inline since `ops` calls no file above it)
grove_backup_latest_object_time() {
  local lm
  lm="$(awk -F'\t' '$1 !~ /\/\./ { print $2 }' "$1" | sort | tail -n 1)"
  [[ -n "$lm" ]] || return 0
  date -u -d "$lm" +%Y-%m-%dT%H:%MZ 2>/dev/null || printf '%s\n' "$lm"
}

# .what = the restore state from a head-object facts file ("sha256<TAB>class<TAB>restore")
grove_backup_s3_head_restore() { cut -f3 "$1"; }

# .what = the glyph a tree row takes: └─ for the last of $2 rows, ├─ for the rest
grove_backup_tree_glyph() { [[ "$1" -eq $(( $2 - 1 )) ]] && printf '└─' || printf '├─'; }

######################################################################
# .what = the repo a worktree belongs to, read from its `.git` link
#
# .why the worktree dir's own name says naught of its repo — `svc-quotes.feat-x`
#   could be any repo's. the link file is the box's own answer
# .why `_unlinked` and never a skip: a worktree whose link is broken still holds
#   files nobody pushed. the walk reads `_unlinked` as "ride as an orphan", since git
#   cannot read that tree. so no unit ever bears `repo=_unlinked`: a `.git` DIR is read
#   by the walk before this is asked, as a clone of its own
######################################################################
grove_backup_worktree_repo() {
  local line gitdir
  [[ -f "$1/.git" ]] || { printf '_unlinked'; return; }
  line="$(head -n 1 "$1/.git")"
  gitdir="${line#gitdir: }"
  [[ "$gitdir" == */.git/worktrees/* ]] || { printf '_unlinked'; return; }
  # a link of the right shape whose clone is gone: git cannot read it either
  [[ -d "$gitdir" ]] || { printf '_unlinked'; return; }
  gitdir="${gitdir%%/.git/worktrees/*}"
  printf '%s' "${gitdir##*/}"
}

######################################################################
# .what = a set-aside tree's unit name: its dir name, with no time in it
#
# .why a set-aside dir is named `<tree>.<YYYYMMDDTHHMMSSZ>`, the hour a clone set
#   it aside. a unit name is a bucket key, and a key carries no time of work. so
#   the stamp is cut, and in its place goes 8 hex of a hash keyed by this box's
#   machine-id: two set-asides of one tree stay apart, and the stamp cannot be
#   read back from the hash without the key, which never leaves the box
# .why a name with no stamp passes as is: a set-aside a restore laid back already
#   bears its hash, so the next box backs it up under the same unit
# 🛑 .why no machine-id means NO hash, never an unsalted one
#   a year holds ~31M seconds, so an unsalted hash of `<tree>.<stamp>` is read back
#   to its stamp by brute force in seconds. with no key, the stamp is cut and naught
#   stands in: the key leaks no time, and two set-asides of one tree share a unit,
#   whose bucket versions keep both. the fault is named on stderr, so it is no silent
#   degrade (a systemd box always holds a machine-id; its absence is a broken box)
######################################################################
grove_backup_machine_id_file() { printf '/etc/machine-id'; }
grove_backup_setaside_name() {
  local name="$1" base salt
  [[ "$name" =~ ^(.+)\.[0-9]{8}T[0-9]{6}Z$ ]] || { printf '%s' "$name"; return 0; }
  base="${BASH_REMATCH[1]}"
  salt="$(head -n 1 "$(grove_backup_machine_id_file)" 2>/dev/null)"
  if [[ -z "$salt" ]]; then
    echo "💥 MalfunctionError: $(grove_backup_machine_id_file) is absent or empty, so set-aside '$base' rides with no hash" >&2
    printf '%s' "$base"
    return 0
  fi
  printf '%s.%s' "$base" "$(printf '%s\n%s' "$salt" "$name" | sha256sum | cut -c1-8)"
}

######################################################################
# .what = every unit on this box → "kind<TAB>user<TAB>path<TAB>unit" lines, plus one
#   "gap<TAB>user<TAB>path<TAB>unit<TAB>why" line per tree whose work rides in no unit
#   (a reader of units skips a gap; the agent fails its pass on one, by name)
#
# .the walk
#   ~/git/<org>/<repo>             a clone      (its `.git` is a dir)
#   ~/git/<org>/_worktrees/<dir>   a worktree   (its `.git` is a link)
#   ~/git/<org>/_worktrees/<dir>   an orphan    (no `.git` at all: git dropped the
#                                  worktree, and its ignored files stayed — its
#                                  transcripts among them)
#   ~/git/<org>/<repo>/.git/tree-del-setaside/<dir>   a set-aside tree
#   ~/git/<org>/_setaside/<repo>/<dir>                a set-aside a restore laid
#   ~/<dir>                        a home unit, one per scope dir beside `~/git`
#
# .why orphans and set-asides ride as plain files: neither holds git state, and
#   each may hold the only copy of a conversation (📜 2026-11-20, 0901: 66 trees
#   that held transcripts sat inside no unit)
#
# .why ONE home, the agent's own: only the camper seat holds work, the scope
#   `git backup` carries. the key keeps `user=<seat>`, so a restore names it
######################################################################
# .what = the half-lay mark INSIDE <target>'s own git dir, the twin of the one beside it
# .why the mark beside a target outlives the target: a clone that failed, or a dir a human
#   removed and cloned again by hand, leaves it there. only a mark inside the target's git
#   dir proves the target in place is the one the cut restore laid — git puts it there at
#   its first act (`--template`), so it dies with that target, and no clone a human makes
#   holds one
grove_backup_restore_inner_mark_path() {
  local gd
  [[ -e "$1/.git" ]] || return 1
  gd="$(grove_backup_git "$1" rev-parse --absolute-git-dir 2>/dev/null)" || return 1
  printf '%s/%s' "$gd" "$GROVE_BACKUP_RESTORE_UNFINISHED_MARK"
}

# .what = did a restore leave <target> half-laid? the ONE predicate the walk and the restore
#   both ask. rc 0 = yes: the mark beside it is set, and either naught is there, or the
#   target holds the twin of that mark inside its own git dir
# 🛑 .why the twin, and never the mark beside alone: a wipe on the mark beside alone deletes
#   a clone a human made after the cut restore's target was gone, with its unpushed work
# .why a regular file only: a unit may lay a DIR of the sentinel's name (`.` is in the id
#   pattern), and a dir must never read as a half-lay
grove_backup_restore_is_unfinished() {
  local beside="$1$GROVE_BACKUP_RESTORE_UNFINISHED_SUFFIX" inner
  [[ -f "$beside" && ! -L "$beside" ]] || return 1
  [[ -e "$1" || -L "$1" ]] || return 0
  inner="$(grove_backup_restore_inner_mark_path "$1")" || return 1
  [[ -f "$inner" ]] && cmp -s -- "$beside" "$inner"
}

# .what = a mark beside <target> that the target in place never matched: a cut restore's
#   leftover, beside a tree that restore did not lay. rc 0 = yes
grove_backup_restore_mark_is_stale() {
  [[ -f "$1$GROVE_BACKUP_RESTORE_UNFINISHED_SUFFIX" ]] && ! grove_backup_restore_is_unfinished "$1"
}

# .what = did a restore leave <dir> half-laid? then the walk passes over it, and names it
# .why a half-laid clone holds no checkout: packed, its unit would vouch for a tree that is
#   not there, and on the next restore lay that hollow tree in place of the whole one
grove_backup_walk_is_half_laid() {
  if grove_backup_restore_mark_is_stale "$1"; then
    echo "   ⚠️ ${1#"$(grove_backup_seat_home)"/} · a cut restore's mark sits beside it, yet this tree is not what that restore laid; it rides" >&2
    return 1
  fi
  grove_backup_restore_is_unfinished "$1" || return 1
  echo "   ⏸ ${1#"$(grove_backup_seat_home)"/} · a restore is laid in part here; it rides once that restore lands" >&2
  return 0
}

# .what = a GAP row for a clone whose submodules are initialized, else naught
# usage: grove_backup_walk_submodules_gap <user> <clone path> <its unit id>
# .why a submodule's git dir sits at `.git/modules/<x>`, which no unit carries: its unpushed
#   commits ride nowhere, and its gitfile points at a dir a new box lacks. the clone itself
#   rides; the gap row names what does not, and fails the pass while it stands
grove_backup_walk_submodules_gap() {
  local m
  for m in "$2/.git/modules"/*; do
    [[ -e "$m" ]] || continue
    printf 'gap\t%s\t%s\t%s\tits submodules'"'"' commits ride in no subject (.git/modules)\n' "$1" "$2" "$3"
    return 0
  done
  return 0
}

grove_backup_units_walk() {
  local home user org org_name entry name wt wt_repo sa dir hd
  home="$(grove_backup_seat_home)"
  [[ -d "$home" ]] || return 0
  user="${home##*/}"

  for dir in "${GROVE_BACKUP_SCOPE_DIRS[@]}"; do
    hd="${dir#\~/}"

    # the home dirs beside ~/git: one unit each
    if [[ "$hd" != git ]]; then
      [[ -d "$home/$hd" ]] && printf 'home\t%s\t%s\tuser=%s/home=%s\n' "$user" "$home/$hd" "$user" "$hd"
      continue
    fi

    # ~/git: one unit per clone, one per worktree
    [[ -d "$home/git" ]] || continue
    for org in "$home/git"/*/; do
      [[ -d "$org" ]] || continue
      org="${org%/}"
      org_name="${org##*/}"
      for entry in "$org"/*/; do
        [[ -d "$entry" ]] || continue
        entry="${entry%/}"
        name="${entry##*/}"
        if [[ "$name" == _worktrees ]]; then
          for wt in "$entry"/*/; do
            [[ -d "$wt" ]] || continue
            wt="${wt%/}"
            grove_backup_walk_is_half_laid "$wt" && continue
            # a `.git` DIR here is a clone of its own (a `git clone` or a `restore --into`
            #   pointed here): it rides as a clone, every branch with it, and a restore lays
            #   it at ~/git/<org>/<dir>. where a clone of that name already sits there, the
            #   two would share one unit id: its files ride as an orphan, `.git` cut, and its
            #   commits ride in no unit — a GAP row, which fails the pass until it is renamed
            if [[ -d "$wt/.git" && ! -L "$wt/.git" ]]; then
              if [[ ! -e "$org/${wt##*/}" ]]; then
                printf 'clone\t%s\t%s\tuser=%s/org=%s/repo=%s/tree=%s\n' \
                  "$user" "$wt" "$user" "$org_name" "${wt##*/}" "${wt##*/}"
                grove_backup_walk_submodules_gap "$user" "$wt" "user=$user/org=$org_name/repo=${wt##*/}/tree=${wt##*/}"
                continue
              fi
              printf 'gap\t%s\t%s\tuser=%s/org=%s/orphan=%s\tits files ride; its commits do not, since the clone %s/%s holds that name; rename the dir\n' \
                "$user" "$wt" "$user" "$org_name" "${wt##*/}" "$org_name" "${wt##*/}"
            fi
            wt_repo="$(grove_backup_worktree_repo "$wt")"
            # rides as plain files when git cannot name it as a worktree apart from its clone:
            #   no link, a broken link, or a dir named as its repo (its id would BE the clone's,
            #   and one unit would overwrite the other). its commits ride in its clone's unit,
            #   since a worktree shares its clone's object store
            if [[ ! -f "$wt/.git" || "$wt_repo" == _unlinked || "$wt_repo" == "${wt##*/}" ]]; then
              printf 'orphan\t%s\t%s\tuser=%s/org=%s/orphan=%s\n' "$user" "$wt" "$user" "$org_name" "${wt##*/}"
              continue
            fi
            printf 'worktree\t%s\t%s\tuser=%s/org=%s/repo=%s/tree=%s\n' \
              "$user" "$wt" "$user" "$org_name" "$wt_repo" "${wt##*/}"
          done
          continue
        fi
        if [[ "$name" == _setaside ]]; then
          for sa in "$entry"/*/*/; do
            [[ -d "$sa" ]] || continue
            sa="${sa%/}"
            printf 'setaside\t%s\t%s\tuser=%s/org=%s/repo=%s/setaside=%s\n' "$user" "$sa" "$user" "$org_name" \
              "$(basename "$(dirname "$sa")")" "$(grove_backup_setaside_name "${sa##*/}")"
          done
          continue
        fi
        [[ -d "$entry/.git" ]] || continue
        grove_backup_walk_is_half_laid "$entry" && continue
        printf 'clone\t%s\t%s\tuser=%s/org=%s/repo=%s/tree=%s\n' \
          "$user" "$entry" "$user" "$org_name" "$name" "$name"
        grove_backup_walk_submodules_gap "$user" "$entry" "user=$user/org=$org_name/repo=$name/tree=$name"
        for sa in "$entry"/.git/tree-del-setaside/*/; do
          [[ -d "$sa" ]] || continue
          sa="${sa%/}"
          printf 'setaside\t%s\t%s\tuser=%s/org=%s/repo=%s/setaside=%s\n' "$user" "$sa" "$user" "$org_name" \
            "$name" "$(grove_backup_setaside_name "${sa##*/}")"
        done
      done
    done
  done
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
######################################################################
grove_backup_git() {
  local path="$1"
  shift
  GIT_OPTIONAL_LOCKS=0 git -c safe.directory='*' -c core.quotepath=off -C "$path" "$@"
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
#     since an orphan lands where the walk reads `.git` as a repo (see restore_unit_open)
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
######################################################################
grove_backup_unlayable_cuts() {
  local path="$1" label="$2" rel odd
  # a tab splits a tab-separated record, so a name with one is as unlayable as a name with a newline
  (cd "$path" && find . -mindepth 1 \( -path ./.git -o -name node_modules \) -prune \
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
    # each TRACKED path under the chain dir that differs from HEAD: the change check prunes that
    #   dir, so its edit must move the fingerprint, or it would ride in no object (F8)
    grove_backup_git "$path" diff -z --name-only --no-renames HEAD -- "$GROVE_BACKUP_CHAIN_DIR_REL" 2>/dev/null \
      | (cd "$path" && xargs -0 -r stat -c '%n %s %.9Z' 2>/dev/null)
  } | sha256sum | cut -d' ' -f1
}

# .what = did any file or dir under <path> change since <stamp> was written?
# usage: grove_backup_unit_moved_since <path> <stamp> [tree|files]
# rc 0 = it moved · 1 = it is quiet
# .why ctime, never mtime: ctime moves on every content change, rename, and
#   delete (a delete moves its dir), and no tool can set it back
# .why the top `.git` is pruned: the fingerprint above reads its refs and index; each dir the
#   pack never carries is pruned too, so a rebuild never repacks (grove_backup_prune_args)
# .why a tree's chain dir is pruned: its conversations ride in a chain, so an append there
#   must never repack the tree (v3)
grove_backup_unit_moved_since() {
  local path="$1" stamp="$2" class="${3:-}"
  local -a prune
  [[ -f "$stamp" ]] || return 0
  mapfile -d '' -t prune < <(grove_backup_prune_args "$path" "$class")
  [[ -n "$(find "$path" "${prune[@]}" -cnewer "$stamp" -print -quit 2>/dev/null)" ]]
}

# .what = the first path under <path> that moved since <stamp>, or empty where none did
# usage: grove_backup_unit_moved_path <path> <stamp> [tree|files]
# .why it names the cause of a put in the pass journal, so a tree that re-puts each pass is read, not guessed
grove_backup_unit_moved_path() {
  local path="$1" stamp="$2" class="${3:-}"
  local -a prune
  [[ -f "$stamp" ]] || return 0
  mapfile -d '' -t prune < <(grove_backup_prune_args "$path" "$class")
  find "$path" "${prune[@]}" -cnewer "$stamp" -print -quit 2>/dev/null
}

# .what = did a pack read a still tree? rc 0 = settled · 1 = a file moved under it
# .why a `.jsonl` is skipped: a live conversation appends as a matter of course,
#   and it lands as a whole prefix of itself
# .why the chain dir is pruned: the tree unit no longer carries what moves there
grove_backup_pack_settled() {
  local path="$1" stamp="$2"
  local -a prune
  mapfile -d '' -t prune < <(grove_backup_prune_args "$path" tree)
  [[ -z "$(find "$path" "${prune[@]}" \( -type f -o -type l \) ! -name '*.jsonl' -cnewer "$stamp" -print -quit 2>/dev/null)" ]]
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
# the marks — each unit records its own last pass, the moment it lands
#
#   <state>/marks/<id>.json   { unit, at, sha, key, fingerprint, origin_checked }
#   <state>/marks/<id>.stamp  mtime = the pack start, to the nanosecond, for the ctime check
#
# .why `at` is the pack START: a file that changes while the unit packs is newer
#   than the stamp, so the next pass sees it
# .why `key` is the object the mark vouches for: a mark is a claim about the
#   BUCKET, so it counts only while the bucket's index still holds that key. a
#   mark whose object was deleted, or a mark from before keys were kept, counts
#   for naught
######################################################################
grove_backup_mark_id()   { printf '%s' "$1" | sha256sum | cut -c1-32; }
grove_backup_mark_file() { printf '%s/marks/%s.json' "$(grove_backup_state_dir)" "$(grove_backup_mark_id "$1")"; }
# .why `== null`, never `// empty`: jq's `//` reads `false` as absent, so a mark's
#   `origin_checked: false` would read back as no answer at all
grove_backup_mark_get()  { jq -r --arg f "$2" 'if .[$f] == null then empty else .[$f] end' "$(grove_backup_mark_file "$1")" 2>/dev/null; }

# .what = does the bucket's index still hold the object this unit's mark vouches for?
grove_backup_mark_is_in_bucket() {
  local unit="$1" index="$2" key
  key="$(grove_backup_mark_get "$unit" key)"
  [[ -n "$key" ]] || return 1
  # by its snapshot, in either lane: the move leaves a mark's old key vouched for by its twin
  grove_backup_index_key_of "$index" "$key" >/dev/null
}

grove_backup_mark_set() {
  local unit="$1" at="$2" sha="$3" fp="$4" checked="$5" key="$6" file tmp
  file="$(grove_backup_mark_file "$unit")"
  mkdir -p "$(dirname "$file")" || return 1
  tmp="$file.tmp.$$"
  jq -n --arg unit "$unit" --argjson at "$at" --arg sha "$sha" --arg key "$key" --arg fp "$fp" --argjson checked "$checked" \
    '{ unit: $unit, at: ($at | floor), sha: $sha, key: $key, fingerprint: $fp, origin_checked: $checked }' >"$tmp" \
    && mv -f "$tmp" "$file" \
    && touch -d "@$at" "${file%.json}.stamp"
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
#                                     deletes, staged, cut, chain, point_in_time }
#                                   chain (v3) = whether a conversation dir rode beside the tree,
#                                     so a restore owes its chain only where one was owed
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
grove_backup_origin_shas() {
  local path="$1" out="$2" raw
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

# .what = every sha a reflog of this tree holds — an undo the restore keeps
grove_backup_tree_reflog_shas() {
  local path="$1" kind="$2" branch
  grove_backup_git "$path" reflog show --format=%H HEAD 2>/dev/null
  grove_backup_git "$path" reflog show --format=%H refs/stash 2>/dev/null
  if [[ "$kind" == clone ]]; then
    grove_backup_git "$path" for-each-ref --format='%(refname)' refs/heads \
      | while read -r branch; do grove_backup_git "$path" reflog show --format=%H "$branch" 2>/dev/null; done
    return 0
  fi
  branch="$(grove_backup_git "$path" symbolic-ref -q HEAD 2>/dev/null)"
  [[ -n "$branch" ]] && grove_backup_git "$path" reflog show --format=%H "$branch" 2>/dev/null
  return 0
}

# .what = is an ignored path one of the dirs a build or an install rebuilds? (by its basename)
grove_backup_dir_is_rebuilt() {
  local base="${1%/}" want
  base="${base##*/}"
  for want in "${GROVE_BACKUP_REBUILT_DIRS[@]}"; do [[ "$base" == "$want" ]] && return 0; done
  return 1
}

# .what = the dirs of a tree that git ignores AND a build rebuilds, tree-relative, NUL-separated
# .why the ONE answer to "what does this tree's unit never carry, by dir": the pack cuts
#   these, and the change checks prune them, so the two can never disagree. a dir not
#   under git (a home unit) has none
grove_backup_tree_rebuilt_dirs() {
  local path="$1" rel
  grove_backup_git "$path" ls-files -z --others --ignored --exclude-standard --directory 2>/dev/null \
    | while IFS= read -r -d '' rel; do
        grove_backup_dir_is_rebuilt "$rel" && printf '%s\0' "${rel%/}"
      done
}

# .what = the find(1) args that prune what the change checks must not watch: the unit's own
#   top `.git` (the fingerprint reads it), node_modules, and each rebuilt dir this tree ignores
# .why only the TOP `.git`: a nested repo rides in the tar whole, and the fingerprint never
#   reads it, so a commit there moves only `sub/.git/**`. pruned too, that commit would ride
#   in no object. a nested `.git` that churns costs a repack, never a lost commit
# .why the chain dir is pruned for a TREE alone (class `tree`): a files unit (an orphan) still
#   carries its `.agent/.actors` inside it, so a move there must still repack it
grove_backup_prune_args() {
  local path="$1" class="${2:-}" rel
  printf '%s\0' '(' -path "$path/.git" -o -name node_modules
  [[ "$class" == tree ]] && printf '%s\0' -o -path "$path/$GROVE_BACKUP_CHAIN_DIR_REL"
  while IFS= read -r -d '' rel; do printf '%s\0' -o -path "$path/$rel"; done < <(grove_backup_tree_rebuilt_dirs "$path")
  printf '%s\0' ')' -prune -o
}

######################################################################
# .what = NUL-separated tree-relative paths on stdin, less each untracked path under the
#   chain dir → NUL-separated on stdout
#
# .why a list of what git does not track may name the chain dir itself, a path inside it, or
#   an ancestor that git collapsed whole (`.agent/` when no file in it is tracked). the first
#   two are dropped; an ancestor is opened one level and each child asked again, so the rest
#   of `.agent/` still rides and the chain dir does not
# .note feed it ONLY untracked and ignored lists: a tracked path under the chain dir that
#   differs from HEAD is work, and rides in the tree unit (F8)
######################################################################
grove_backup_rels_cut_chain_dir() {
  local path="$1" rel a="$GROVE_BACKUP_CHAIN_DIR_REL"
  while IFS= read -r -d '' rel; do
    rel="${rel%/}"
    [[ "$rel" == "$a" || "$rel" == "$a"/* ]] && continue
    if [[ "$a" == "$rel"/* && -d "$path/$rel" && ! -L "$path/$rel" ]]; then
      (cd "$path" && find "$rel" -mindepth 1 -maxdepth 1 -print0 2>/dev/null) | grove_backup_rels_cut_chain_dir "$path"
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
    # what git does not track, and does not ignore — less the chain dir, whose paths ride in a chain
    grove_backup_git "$path" ls-files -z --others --exclude-standard --directory --no-empty-directory \
      | grove_backup_rels_cut_chain_dir "$path"
    # what git ignores — kept, but for the dirs a build or an install rebuilds, and the chain dir
    grove_backup_git "$path" ls-files -z --others --ignored --exclude-standard --directory \
      | while IFS= read -r -d '' rel; do
          grove_backup_dir_is_rebuilt "$rel" && continue
          printf '%s\0' "$rel"
        done | grove_backup_rels_cut_chain_dir "$path"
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

# .what = does a tree owe a chain: a file under its chain dir that git does not track? rc 0 = yes
# .why the manifest's `chain` field: a restore owes a chain only where one rode beside the tree.
#   a dir of tracked paths alone puts no chain, so it must not read as one owed
grove_backup_tree_owes_chain() {
  local path="$1" first
  [[ -d "$path/$GROVE_BACKUP_CHAIN_DIR_REL" && ! -L "$path/$GROVE_BACKUP_CHAIN_DIR_REL" ]] || return 1
  first="$(grove_backup_git "$path" ls-files -z --others -- "$GROVE_BACKUP_CHAIN_DIR_REL" 2>/dev/null | awk 'NR == 1 { print substr($0, 1, 1) }' | tr -d '\0')"
  [[ -n "$first" ]]
}

######################################################################
# .what = does a dir above <rel>, inside <path>, read as a symlink?
# .why git names a tracked file by its old path after a clone swaps its dir for a link
#   (`.claude/settings.json` behind `.claude -> .agent/.actors/…`). that path reads THROUGH the
#   link, so a unit that carried it would lay a member under a link the unpack cannot follow
#   where the target rides elsewhere (the chain). the file rides at its real path, the link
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
  for rel in "${GROVE_BACKUP_UNIT_GIT_STATE[@]}" logs/HEAD; do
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
  local -a excludes=(--no-anchored --exclude=node_modules --anchored)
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

  # 5. the files, less the dirs a build rebuilds and each plaintext credential
  grove_backup_tree_files "$path" "$work/files" "$([[ -n "$head_sha" ]] && echo yes || echo no)"
  while IFS= read -r -d '' rel; do excludes+=("--exclude=$rel"); done < <(grove_backup_tree_rebuilt_dirs "$path")
  grove_backup_tree_secret_cuts "$path" "$work/files" "$work/cuts"
  grove_backup_staged_secret_cuts "$gb/staged" >>"$work/cuts"
  grove_backup_staged_secret_cuts "$gb/repo" .grove-backup/repo/ >>"$work/cuts"
  while IFS= read -r -d '' rel; do excludes+=("--exclude=$rel"); done <"$work/cuts"
  # a name a restore cannot lay is cut from the tar alone: the manifest cannot name it either
  while IFS= read -r -d '' rel; do excludes+=("--exclude=$rel"); done < <(grove_backup_unlayable_cuts "$path" "${path##*/}")

  # the disk: this unit's bytes land three times (the tar, the admit's unpack, then its gz),
  #   and must leave the floor free
  need=$(( 3 * ( $(grove_backup_files_kb "$path" "$work/files") + $(du -k "$gb/objects.pack" | cut -f1) ) ))
  grove_backup_disk_fits "$work" "$need" || { GROVE_BACKUP_PACK_WHY="disk · $GROVE_BACKUP_DISK_WHY"; return 4; }

  # 6. the manifest
  jq -n \
    --arg kind "$kind" --arg head_sha "$head_sha" --arg head_ref "$head_ref" --arg origin "$origin" \
    --argjson checked "$checked" --argjson pit "$pit" --argjson version "$GROVE_BACKUP_UNIT_VERSION" \
    --argjson chain "$(grove_backup_tree_owes_chain "$path" && echo true || echo false)" \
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
       chain: $chain,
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
# .the rule, `.claude` and `.rhachet` only
#   - a `*.jsonl` file (`.claude` only): an append; the unit lands with its last line maybe torn
#   - a dir: an entry came or went; the new entry rides the next run. `.rhachet` has
#     skill outboxes that a timed skill fills and empties every few minutes. in `.rhachet`
#     an entry that is gone by the time we ask is the same: an outbox emptied and removed
#   - aught else (a settings file rewritten mid-read): b9's retry
#
# usage: grove_backup_pack_change_is_live <unit path> <changed path>…
######################################################################
grove_backup_pack_change_is_live() {
  local path="$1" changed
  shift
  [[ "$path" == */.claude || "$path" == */.rhachet ]] || return 1
  for changed in "$@"; do
    [[ "$changed" == *.jsonl && "$path" == */.claude ]] && continue
    [[ -d "$path/$changed" ]] && continue
    [[ "$path" == */.rhachet && ! -e "$path/$changed" ]] && continue
    return 1
  done
  return 0
}

######################################################################
# .what = tar one FILES unit (a home dir, an orphan, a set-aside) into a gz temp file,
#         then hash its UNCOMPRESSED bytes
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
  local -a flags changed codes

  # the cuts, then the manifest that names them
  grove_backup_files_secret_cuts "$home" "$path" "$cuts"
  grove_backup_scratch_clear "$stage" && mkdir -p "$stage/.grove-backup" || { GROVE_BACKUP_PACK_WHY="the stage could not be made"; return 2; }
  jq -n --arg kind "$kind" --argjson version "$GROVE_BACKUP_UNIT_VERSION" --rawfile cut "$cuts" \
    '{ version: $version, kind: $kind, cut: ($cut | split("\u0000") | map(select(. != ""))) }' \
    >"$stage/.grove-backup/meta.json" || { GROVE_BACKUP_PACK_WHY="the manifest could not be written"; return 2; }
  touch -d @0 "$stage/.grove-backup/meta.json" "$stage/.grove-backup"
  mapfile -t flags < <(grove_backup_pack_excludes "$home" "$path" "$cuts")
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

######################################################################
# the chain — a conversation dir rides as a base, then one segment per pass in which it moved
#
#   grove=<g>/<chain unit>/chain=<YYYY-MM-DDTHHMMZ>/seg=<NNNN>.tar.gz
#     <chain unit> = <tree unit>/actors (its `.agent/.actors`) · user=<u>/home=.claude
#
#   a segment's tar
#     .grove-backup/meta.json   { version, kind: "chain", chain, seg, tails: { <path>: <offset> },
#                                 deletes: [<path>], cut: [<path>] }
#     whole/<path>              a file new, rewritten, or in the base: its bytes from 0
#     tail/<path>               an append: its bytes from the offset `tails` names
#
# .why a chain and never one object per pass: a live clone appends to its transcript each turn,
#   so a whole-dir object would carry every transcript again each pass. a tail carries the new
#   bytes alone
# .why seg 0000 is the base, the whole dir: a restore reads no object older than its chain
# .why a restore may meet a file LONGER than a tail's offset: tar reads a whole member at the
#   length it finds, which a live append may have grown past the length the pass listed. the
#   window check proved the bytes before the offset unchanged, so the restore cuts the file
#   back to the offset, then appends. a file SHORTER than the offset is refused, by name
######################################################################
GROVE_BACKUP_CHAIN_VERSION=1
GROVE_BACKUP_CHAIN_SEGS_MAX=24
GROVE_BACKUP_CHAIN_WINDOW=4096

# .what = the chain a unit's conversations ride in → "<chain unit><TAB><dir>", or naught
# .why a tree's chain is its chain dir; `~/.claude` IS its own chain, with no unit beside it
grove_backup_unit_chain() {
  local kind="$1" unit="$2" path="$3"
  case "$kind" in
    clone|worktree) printf '%s/actors\t%s/%s' "$unit" "$path" "$GROVE_BACKUP_CHAIN_DIR_REL" ;;
    home) grove_backup_unit_rides_as_chain "$unit" && printf '%s\t%s' "$unit" "$path" ;;
  esac
  return 0
}

# .what = does this unit ride as a chain alone, with no files unit? rc 0 = yes
grove_backup_unit_rides_as_chain() { [[ "$1" == */home=.claude ]]; }

# .what = is <key> a chain segment's key? rc 0 = yes
grove_backup_key_is_chain() { [[ "$1" == */chain=*/seg=*.tar.gz ]]; }

# usage: grove_backup_chain_key <grove> <chain unit> <stamp> <seg as an integer>
grove_backup_chain_key() { printf 'grove=%s/%s/%s/chain=%s/seg=%04d.tar.gz' "$1" "$GROVE_BACKUP_BOUND_INSIDE" "$2" "$3" "$4"; }

# .what = does the bucket index already list any segment of this chain id, for this unit
# usage: grove_backup_chain_id_is_taken <index> <chain unit> <chain id>
grove_backup_chain_id_is_taken() {
  awk -F'\t' -v p="/$2/chain=$3/" 'index($1, p) { f = 1 } END { exit !f }' "$1"
}

# .what = the mark files of one chain unit, sans suffix: <base>.json · <base>.files · <base>.stamp
#   .json   { unit, chain, seg, key, bytes, base_bytes, base_at, rules }
#   .files  "<inode><TAB><size><TAB><ctime><TAB><window sha><TAB><path>", one per file it vouches for
#   .stamp  mtime = the moment the last segment listed its dir, for the ctime check
grove_backup_chain_mark_base() { printf '%s/chains/%s' "$(grove_backup_state_dir)" "$(grove_backup_mark_id "$1")"; }

# .what = <len> bytes of <file> from byte <offset>, on stdout; fewer where the file is shorter
#   usage: grove_backup_file_slice <file> <offset> <len>      rc of the read
# .why dd reads exactly the count and ends, so no producer sits ahead of a consumer that quits early: a
#   `tail | head -c` pair takes a SIGPIPE under pipefail when the file grew past the count
grove_backup_file_slice() {
  dd if="$1" iflag=skip_bytes,count_bytes skip="$2" count="$3" bs=65536 2>/dev/null
}

# .what = a short hash of the <window> bytes before <size> in <file>; `-` for an empty file
# .why the proof that a file only grew: if the bytes just before the last length are the ones
#   recorded, the file was appended to, and its tail alone is new (F2)
grove_backup_chain_window() {
  local file="$1" size="$2" start
  [[ "$size" -gt 0 ]] || { printf -- '-'; return 0; }
  start=$(( size > GROVE_BACKUP_CHAIN_WINDOW ? size - GROVE_BACKUP_CHAIN_WINDOW : 0 ))
  grove_backup_file_slice "$file" "$start" "$((size - start))" | sha256sum | cut -c1-16
}

# .what = is a file as the last segment listed it: the same inode, size and change time? rc 0 = yes
# usage: grove_backup_chain_file_unchanged <inode> <size> <ctime> <inode before> <size before> <ctime before>
grove_backup_chain_file_unchanged() { [[ "$1" == "$4" && "$2" == "$5" && "$3" == "$6" ]]; }

# .what = did a file only grow: a regular file, the same inode, a larger size from a size above 0? rc 0 = yes
#   the bytes before the old size must match the recorded window besides; the caller proves that
# usage: grove_backup_chain_file_grew <kind> <inode> <inode before> <size> <size before>
grove_backup_chain_file_grew() { [[ "$1" == f && "$2" == "$3" && "$4" -gt "$5" && "$5" -gt 0 ]]; }

# is <key> a member of the associative array named <set>? (a path the chain tracks or has seen)
grove_backup_set_has() { local -n _set="$1"; [[ -n "${_set[$2]:-}" ]]; }

# does <path> equal, or sit under, any of the entries that follow it?
grove_backup_path_is_under_any() {
  local p="$1" under
  shift
  for under in "$@"; do [[ "$p" == "$under" || "$p" == "$under"/* ]] && return 0; done
  return 1
}

# .what = why a chain starts over with a fresh base; empty when it carries on
#   in order: the segment cap, its segments outweigh its base, its base reached the refresh age
# usage: grove_backup_chain_rotate_reason <next seg> <segment bytes> <base bytes> <now> <base at>
grove_backup_chain_rotate_reason() {
  local seg="$1" bytes="$2" base_bytes="$3" now="$4" base_at="$5"
  [[ "$seg" -ge "$GROVE_BACKUP_CHAIN_SEGS_MAX" ]] && { echo "it has $GROVE_BACKUP_CHAIN_SEGS_MAX segments"; return 0; }
  [[ "$bytes" -gt "$base_bytes" ]] && { echo "its segments outweigh its base"; return 0; }
  [[ $(( now - base_at )) -ge $(( GROVE_BACKUP_REFRESH_DAYS * 86400 )) ]] && echo "its base reached the refresh age"
  return 0
}

# .what = a byte count as a human reads it: 512 B · 640 KB · 1.2 MB · 11.2 GB
grove_backup_bytes_human() {
  awk -v b="${1:-0}" 'BEGIN {
    if (b < 1024) { printf "%d B", b; exit }
    if (b < 1048576) { printf "%d KB", b / 1024; exit }
    if (b < 1073741824) { printf "%.1f MB", b / 1048576; exit }
    printf "%.1f GB", b / 1073741824 }'
}

######################################################################
# .what = the admit of an unpacked chain segment: only `.grove-backup`, `whole/`, and `tail/`;
#   each member and each path the manifest names may lay inside its dir. rc 0 = yes
# .why a segment is untrusted input, as a unit is: a tail or a delete that named `../` would
#   reach outside the chain dir
######################################################################
grove_backup_chain_admit() {
  local u="$1" rel top meta
  [[ -d "$u" ]] || { GROVE_BACKUP_UNIT_WHY="it did not unpack"; return 1; }
  grove_backup_unit_members_are_plain "$u/.grove-backup" || return 1
  meta="$u/.grove-backup/meta.json"
  [[ -f "$meta" ]] || { GROVE_BACKUP_UNIT_WHY="it holds no manifest"; return 1; }
  [[ "$(jq -r '.kind // ""' "$meta" 2>/dev/null)" == chain ]] || { GROVE_BACKUP_UNIT_WHY="its manifest is no chain's"; return 1; }
  [[ "$(jq -r '.version // ""' "$meta")" == "$GROVE_BACKUP_CHAIN_VERSION" ]] \
    || { GROVE_BACKUP_UNIT_WHY="its manifest is a chain version this restore does not read"; return 1; }
  jq -e '(.tails | type == "object") and (.tails | all(.[]; type == "number" and . >= 0 and . == floor))
         and (.deletes | type == "array") and (.cut | type == "array")' "$meta" >/dev/null 2>&1 \
    || { GROVE_BACKUP_UNIT_WHY="its manifest's tails, deletes, or cuts are not of the shape a pass writes"; return 1; }
  while IFS= read -r -d '' rel; do
    grove_backup_unit_rel_is_valid "$rel" || { GROVE_BACKUP_UNIT_WHY="a tail or a delete it names leaves its dir"; return 1; }
  done < <(jq -j '(.tails | keys[]), .deletes[] | (., "\u0000")' "$meta")
  while IFS= read -r -d '' rel; do
    rel="${rel#./}"
    top="${rel%%/*}"
    [[ "$top" == .grove-backup ]] && continue
    [[ "$top" == whole || "$top" == tail ]] || { GROVE_BACKUP_UNIT_WHY="it holds a member outside whole/ and tail/"; return 1; }
    [[ "$rel" == "$top" ]] && continue
    grove_backup_unit_rel_is_valid "${rel#*/}" || { GROVE_BACKUP_UNIT_WHY="a file it lays leaves its dir, or its name holds a newline"; return 1; }
    [[ -L "$u/$rel" ]] && [[ "$top" == tail ]] && { GROVE_BACKUP_UNIT_WHY="a tail is a link"; return 1; }
  done < <(cd "$u" && find . -mindepth 1 -print0)
  return 0
}

######################################################################
# .what = one pass of one chain: put a segment of what moved in <dir>, or skip
# usage: grove_backup_chain_once <chain unit> <dir> <tmp> <index> [<tree root>]
#   with a tree root, each path git tracks under <dir> is skipped: it rides in the tree unit (F8)
# rc: 0 put · 1 skipped (quiet, or naught that rides moved) · 2 failed, retry-worthy ·
#     3 denied · 4 its bytes do not fit the disk
# sets GROVE_BACKUP_CHAIN_BYTES and GROVE_BACKUP_CHAIN_LABEL on a put; GROVE_BACKUP_PACK_WHY on a fault
#
# .the classes of a file, against its record in the mark
#   - no record, another inode, or a link that moved → `whole`
#   - same inode, same size, same ctime → unchanged, carried forward
#   - same inode, larger, and the bytes before the old size match the recorded window → `tail`
#   - aught else (shorter, or the window differs: a rewrite in place) → `whole`
#   - a record whose file is gone → a delete
#
# .when a fresh chain (a base): no mark, a mark whose segment the bucket lacks, rules moved,
#   GROVE_BACKUP_CHAIN_SEGS_MAX segments, the segments' bytes past the base's, or a base at the
#   refresh age (F5)
######################################################################
grove_backup_chain_once() {
  local cu="$1" dir="$2" tmp="$3" index="$4" root="${5:-}"
  local mb valid="" mk now t0 stamp chain chain_at seg base_at base_bytes bytes rotate="" key rc sha size
  local i s c y p rec i0 s0 c0 w0 w off label why ship
  local st="$tmp/chain"
  local -A prior=() seen=() tracked=()
  GROVE_BACKUP_CHAIN_BYTES=0
  GROVE_BACKUP_CHAIN_LABEL=""
  [[ -d "$dir" && ! -L "$dir" ]] || return 1
  mb="$(grove_backup_chain_mark_base "$cu")"
  mkdir -p "${mb%/*}" || { GROVE_BACKUP_PACK_WHY="the chain marks dir could not be made"; return 2; }
  grove_backup_scratch_clear "$st" && mkdir -p "$st/stage/.grove-backup" "$st/stage/tail" && chmod 700 "$st" \
    || { GROVE_BACKUP_PACK_WHY="the chain stage could not be made"; return 2; }

  # the mark counts only while the bucket holds the segment it vouches for, under these rules
  if [[ -f "$mb.json" && -f "$mb.files" && -f "$mb.stamp" ]]; then
    mk="$(jq -r '.key // empty' "$mb.json" 2>/dev/null)"
    # by its snapshot, in either lane: a chain moved into the bound carries on, never re-bases
    [[ -n "$mk" && "$(jq -r '.rules // empty' "$mb.json")" == "${GROVE_BACKUP_RULES_DIGEST:-}" ]] \
      && grove_backup_index_key_of "$index" "$mk" >/dev/null && valid=yes
  fi

  # a fresh chain, or the next segment of this one
  now="$(grove_backup_now)"
  # a mark the bucket cannot vouch for rotates; no mark at all is the chain's first
  rotate="its first"
  [[ -f "$mb.json" ]] && rotate="no chain this box vouches for"
  if [[ -n "$valid" ]]; then
    rotate=""
    chain="$(jq -r '.chain' "$mb.json")"
    seg="$(( 10#$(jq -r '.seg' "$mb.json") + 1 ))"
    base_at="$(jq -r '.base_at // 0' "$mb.json")"
    base_bytes="$(jq -r '.base_bytes // 0' "$mb.json")"
    bytes="$(jq -r '.bytes // 0' "$mb.json")"
    rotate="$(grove_backup_chain_rotate_reason "$seg" "$bytes" "$base_bytes" "$now" "$base_at")"
  fi

  # quiet: naught under the dir moved since the last segment listed it
  # .why after the age read, never before: a quiet dir's base still owes its refresh, else its
  #   objects age into the archive class and the box can no longer read its own chain (S8)
  if [[ -z "$rotate" && -z "$(find "$dir" -cnewer "$mb.stamp" -print -quit 2>/dev/null)" ]]; then
    grove_backup_scratch_clear "$st"
    return 1
  fi
  [[ -n "$rotate" ]] && {
    # an id is minute-grained; a rotation inside the minute of a chain the bucket knows takes the
    #   next free minute, else seg 0 would overwrite that chain's base and stitch to its old tails
    chain_at="$now"
    chain="$(date -u -d "@$chain_at" +%Y-%m-%dT%H%MZ)"
    while grove_backup_chain_id_is_taken "$index" "$cu" "$chain"; do
      chain_at="$((chain_at + 60))"
      chain="$(date -u -d "@$chain_at" +%Y-%m-%dT%H%MZ)"
    done
    seg=0
    base_at="$now"
    bytes=0
  }
  [[ -z "$rotate" ]] && {
    while IFS=$'\t' read -r i s c w p; do
      [[ -n "$p" ]] && prior["$p"]="$i"$'\t'"$s"$'\t'"$c"$'\t'"$w"
    done <"$mb.files"
  }

  # the list, at one moment: each file and link, less a name no restore can lay
  t0="$(grove_backup_now_precise)"
  stamp="$st/list.stamp"
  touch -d "@$t0" "$stamp"
  (cd "$dir" && find . -mindepth 1 \( -name $'*\n*' -o -name $'*\t*' -o -name node_modules \) -prune -o \( -type f -o -type l \) \
     -printf '%i\t%s\t%C@\t%y\t%P\n' 2>/dev/null) >"$st/list"
  local -a scoped=()
  mapfile -t scoped < <(grove_backup_scope_excludes_in "$(grove_backup_seat_home)" "$dir")
  if [[ -n "$root" ]]; then
    while IFS= read -r -d '' p; do tracked["${p#"$GROVE_BACKUP_CHAIN_DIR_REL"/}"]=1; done \
      < <(grove_backup_git "$root" ls-files -z --cached -- "$GROVE_BACKUP_CHAIN_DIR_REL" 2>/dev/null)
  fi

  : >"$st/whole" ; : >"$st/tails" ; : >"$st/records" ; : >"$st/cut"
  while IFS=$'\t' read -r i s c y p; do
    [[ -n "$p" ]] || continue
    # a tracked path is work: the tree unit carries it, never the chain (F8)
    grove_backup_set_has tracked "$p" && continue
    seen["$p"]=1
    # a scope exclude never rides, and is named nowhere (as a files unit does)
    grove_backup_path_is_under_any "$p" "${scoped[@]}" && continue
    rec="${prior[$p]:-}"
    if [[ -n "$rec" ]]; then
      IFS=$'\t' read -r i0 s0 c0 w0 <<<"$rec"
      if grove_backup_chain_file_unchanged "$i" "$s" "$c" "$i0" "$s0" "$c0"; then
        printf '%s\t%s\n' "$rec" "$p" >>"$st/records"
        continue
      fi
    fi
    # a credential by its name never rides; its record keeps it from a re-ask each pass
    if grove_backup_name_is_secret_shaped "$p"; then
      printf '%s\0' "$p" >>"$st/cut"
      printf '%s\t%s\t%s\t-\t%s\n' "$i" "$s" "$c" "$p" >>"$st/records"
      continue
    fi
    # only a transcript is append-only by name; an append to one whose prior bytes are unchanged
    #   ships as a tail, and every other file, or a rewritten transcript, ships whole
    ship=whole
    [[ "$p" == *.jsonl && -n "$rec" ]] && grove_backup_chain_file_grew "$y" "$i" "$i0" "$s" "$s0" \
      && [[ "$(grove_backup_chain_window "$dir/$p" "$s0")" == "$w0" ]] && ship=tail
    # a transcript with the same inode and size whose last bytes are unchanged moved only in its ctime
    #   (a touch, a chmod, a link): its bytes are on the chain, so it rides nowhere and its record moves
    if [[ "$ship" == whole && "$p" == *.jsonl && -n "$rec" && "$y" == f && "$i" == "$i0" && "$s" == "$s0" && "$s" -gt 0 \
      && "$(grove_backup_chain_window "$dir/$p" "$s")" == "$w0" ]]; then
      printf '%s\t%s\t%s\t%s\t%s\n' "$i" "$s" "$c" "$w0" "$p" >>"$st/records"
      continue
    fi
    [[ "$ship" == tail ]] && printf '%s\t%s\t%s\n' "$s0" "$s" "$p" >>"$st/tails"
    [[ "$ship" == whole ]] && printf '%s\0' "$p" >>"$st/whole"
    w="-"
    [[ "$y" == f ]] && w="$(grove_backup_chain_window "$dir/$p" "$s")"
    printf '%s\t%s\t%s\t%s\t%s\n' "$i" "$s" "$c" "$w" "$p" >>"$st/records"
  done <"$st/list"

  # the deletes: a record whose file is gone
  : >"$st/deletes"
  for p in "${!prior[@]}"; do grove_backup_set_has seen "$p" || printf '%s\0' "$p" >>"$st/deletes"; done

  # a credential by its content: each whole member and each staged tail, never a transcript
  grove_backup_chain_cut_by_content "$dir" "$st"

  # a first chain with naught to ride (a dir of tracked paths alone): no base, no mark; a tree
  #   whose manifest owes no chain (`chain: false`) asks for none
  if [[ -z "$valid" && ! -s "$st/whole" && ! -s "$st/tails" ]]; then
    grove_backup_scratch_clear "$st"
    return 1
  fi

  # naught that rides moved (a chmod, a dir touched, a cut file): the stamp moves, no put
  if [[ -z "$rotate" && ! -s "$st/whole" && ! -s "$st/tails" && ! -s "$st/deletes" ]]; then
    mv -f "$st/records" "$mb.files" && touch -d "@$t0" "$mb.stamp"
    grove_backup_scratch_clear "$st"
    return 1
  fi

  # the disk: the whole members land twice (the tar, then its gz) and the admit's unpack once
  size="$(grove_backup_files_kb "$dir" "$st/whole")"
  grove_backup_disk_fits "$st" "$(( 3 * ${size:-0} ))" \
    || { GROVE_BACKUP_PACK_WHY="disk · $GROVE_BACKUP_DISK_WHY"; grove_backup_scratch_clear "$st"; return 4; }

  grove_backup_chain_pack "$dir" "$st" "$chain" "$seg" || { grove_backup_scratch_clear "$st"; return 2; }

  # the put — and the mark, the moment it lands
  key="$(grove_backup_chain_key "$GROVE_BACKUP_GROVE" "$cu" "$chain" "$seg")"
  sha="$(cat "$st/seg.tar.gz.sha")"
  size="$(stat -c %s "$st/seg.tar.gz")"
  grove_backup_s3_put "$st/seg.tar.gz" "$key" "$sha"
  rc=$?
  if [[ "$rc" -ne 0 ]]; then
    grove_backup_scratch_clear "$st"
    [[ "$rc" -eq 3 ]] && return 3
    GROVE_BACKUP_PACK_WHY="the put failed: $GROVE_BACKUP_AWS_ERR"
    return 2
  fi
  [[ "$seg" -eq 0 ]] && base_bytes="$size"
  [[ "$seg" -ne 0 ]] && bytes=$(( bytes + size ))
  jq -n --arg unit "$cu" --arg chain "$chain" --argjson seg "$seg" --arg key "$key" --argjson bytes "$bytes" \
     --argjson base_bytes "$base_bytes" --argjson base_at "$base_at" --arg rules "${GROVE_BACKUP_RULES_DIGEST:-}" \
     '{ unit: $unit, chain: $chain, seg: $seg, key: $key, bytes: $bytes, base_bytes: $base_bytes, base_at: $base_at, rules: $rules }' \
     >"$mb.json.tmp.$$" \
    && mv -f "$mb.json.tmp.$$" "$mb.json" && mv -f "$st/records" "$mb.files" && touch -d "@$t0" "$mb.stamp" \
    || { GROVE_BACKUP_PACK_WHY="the segment landed, its mark could not be written; the next pass lays a fresh base"; rm -f "$mb.json"; grove_backup_scratch_clear "$st"; return 2; }

  GROVE_BACKUP_CHAIN_BYTES="$size"
  label="seg $(printf '%04d' "$seg")"
  [[ "$seg" -eq 0 ]] && label="new chain $chain · base · $rotate"
  GROVE_BACKUP_CHAIN_LABEL="$label"
  grove_backup_scratch_clear "$st"
  return 0
}

######################################################################
# .what = cut each whole member and each tail whose content holds a credential: dropped from
#   its list, named in <st>/cut, and its record set so the next pass ships it whole again
# .why the same content rule a files unit meets (GROVE_BACKUP_SECRET_CONTENT); a `.jsonl` is
#   never scanned, as a files unit never scans one: a cut would drop a whole conversation
######################################################################
grove_backup_chain_cut_by_content() {
  local dir="$1" st="$2" p off s slice
  local -a hits=()
  slice="$st/tail.slice"
  mapfile -d '' -t hits < <(cd "$dir" && tr '\0' '\n' <"$st/whole" | grep -v '\.jsonl$' | tr '\n' '\0' \
    | xargs -0 -r grep -lIZE -m 1 --no-messages -e "$GROVE_BACKUP_SECRET_CONTENT" --)
  while IFS=$'\t' read -r off s p; do
    [[ -n "$p" && "$p" != *.jsonl ]] || continue
    # the slice lands in a file and the grep reads the file: a `grep -q` at the tail of a pipe under
    #   pipefail takes the producer's SIGPIPE on a match, and a credential would read as clean
    grove_backup_file_slice "$dir/$p" "$off" "$((s - off))" >"$slice"
    grep -qIE -m 1 -e "$GROVE_BACKUP_SECRET_CONTENT" "$slice" && hits+=("$p")
  done <"$st/tails"
  rm -f "$slice"
  [[ "${#hits[@]}" -gt 0 ]] || return 0
  for p in "${hits[@]}"; do
    printf '%s\0' "$p" >>"$st/cut"
    # the cut file's record drops, so it is asked again the next pass it moves
    awk -F'\t' -v p="$p" '$5 != p' "$st/records" >"$st/records.tmp" && mv -f "$st/records.tmp" "$st/records"
  done
  printf '%s\0' "${hits[@]}" | grove_backup_chain_list_less "$st/whole"
  awk -F'\t' 'NR == FNR { cut[$0] = 1; next } !($3 in cut)' <(printf '%s\n' "${hits[@]}") "$st/tails" >"$st/tails.tmp" \
    && mv -f "$st/tails.tmp" "$st/tails"
}

# .what = drop from the NUL list file <list> each NUL path on stdin
grove_backup_chain_list_less() {
  local list="$1" p
  local -A drop=()
  while IFS= read -r -d '' p; do drop["$p"]=1; done
  while IFS= read -r -d '' p; do [[ -n "${drop[$p]:-}" ]] || printf '%s\0' "$p"; done <"$list" >"$list.tmp"
  mv -f "$list.tmp" "$list"
}

######################################################################
# .what = write one segment's tar.gz at <st>/seg.tar.gz, its sha at <st>/seg.tar.gz.sha
# rc 0 ok · 2 fault (GROVE_BACKUP_PACK_WHY)
#
# .why each tail is copied by exact length (`grove_backup_file_slice`): a transcript grows as the pass
#   reads it, and the bytes past the listed size belong to the next segment
# .why a whole member is read by tar from the live dir: a base can be gigabytes, and a stage
#   would hold a second copy on the disk the clones live on
######################################################################
grove_backup_chain_pack() {
  local dir="$1" st="$2" chain="$3" seg="$4" off s p rc sha
  local stage="$st/stage"
  while IFS=$'\t' read -r off s p; do
    [[ -n "$p" ]] || continue
    mkdir -p "$stage/tail/$(dirname -- "$p")" \
      && grove_backup_file_slice "$dir/$p" "$off" "$((s - off))" >"$stage/tail/$p" \
      || { GROVE_BACKUP_PACK_WHY="a tail could not be staged: $p"; return 2; }
  done <"$st/tails"

  LC_ALL=C tar --no-wildcards --sort=name --numeric-owner -C "$stage" -cf "$st/seg.tar" tail 2>"$st/tar.err" \
    || { GROVE_BACKUP_PACK_WHY="tar failed: $(grove_backup_tar_line <"$st/tar.err")"; return 2; }
  if [[ -s "$st/whole" ]]; then
    # LC_ALL=C: the misses below read tar's own words, which a locale would translate
    LC_ALL=C tar --no-wildcards --no-recursion --sort=name --numeric-owner --transform='flags=r;s|^|whole/|' \
      -C "$dir" -rf "$st/seg.tar" --null -T "$st/whole" 2>"$st/tar.err"
    rc=$?
    # a file deleted since the list is no longer work: it is listed as a delete, below
    if [[ "$rc" -ge 2 ]] && ! grove_backup_tar_err_is_vanish "$dir" "$st/tar.err" "${dir##*/}"; then
      GROVE_BACKUP_PACK_WHY="tar failed: $(grep -v 'changed as we read it\|removed before we read it\|File shrank' "$st/tar.err" | grove_backup_tar_line)"
      return 2
    fi
    grove_backup_chain_tar_misses "$st"
  fi

  # the manifest, last: the misses above may add deletes and drop records
  jq -n --arg chain "$chain" --argjson seg "$seg" --argjson version "$GROVE_BACKUP_CHAIN_VERSION" \
     --rawfile tails "$st/tails" --rawfile deletes "$st/deletes" --rawfile cut <(LC_ALL=C sort -zu "$st/cut") \
     '{ version: $version, kind: "chain", chain: $chain, seg: $seg,
        tails: ($tails | split("\n") | map(select(. != "") | split("\t") | { key: (.[2:] | join("\t")), value: (.[0] | tonumber) }) | from_entries),
        deletes: ($deletes | split("\u0000") | map(select(. != ""))),
        cut: ($cut | split("\u0000") | map(select(. != ""))) }' >"$stage/.grove-backup/meta.json" \
    || { GROVE_BACKUP_PACK_WHY="the chain manifest could not be written"; return 2; }
  touch -d @0 "$stage/.grove-backup/meta.json" "$stage/.grove-backup"
  tar --no-wildcards --sort=name --numeric-owner -C "$stage" -rf "$st/seg.tar" .grove-backup 2>"$st/tar.err" \
    || { GROVE_BACKUP_PACK_WHY="tar failed: $(grove_backup_tar_line <"$st/tar.err")"; return 2; }

  # the reader's own admit, asked of exactly what will leave
  grove_backup_pack_admit "$st/seg.tar" "$st/admit" chain || return 2

  gzip -n <"$st/seg.tar" >"$st/seg.tar.gz" 2>"$st/gz.err" \
    || { GROVE_BACKUP_PACK_WHY="the segment could not be compressed: $(head -n 1 "$st/gz.err")"; return 2; }
  sha="$(sha256sum <"$st/seg.tar")"
  printf '%s\n' "${sha%% *}" >"$st/seg.tar.gz.sha"
  rm -f "$st/seg.tar"
}

######################################################################
# .what = after tar read the whole members: a file gone since the list becomes a delete, and a
#   file that shrank as tar read it (padded with zeros) loses its record, so the next pass
#   ships it whole again
######################################################################
grove_backup_chain_tar_misses() {
  local st="$1" line p
  while IFS= read -r line; do
    p=""
    [[ "$line" =~ ^tar:\ (.+):\ Cannot\ (stat|open):\ No\ such\ file\ or\ directory$ ]] && {
      p="${BASH_REMATCH[1]}"
      printf '%s\0' "$p" >>"$st/deletes"
    }
    [[ "$line" =~ ^tar:\ (.+):\ File\ shrank\ by\ [0-9]+\ bytes ]] && p="${BASH_REMATCH[1]}"
    [[ -n "$p" ]] || continue
    awk -F'\t' -v p="$p" '$5 != p' "$st/records" >"$st/records.tmp" && mv -f "$st/records.tmp" "$st/records"
  done <"$st/tar.err"
}

######################################################################
# the status — one file, world-readable, the one source every surface renders
#
#   { version, grove, began, at, verdict: ok|failed, cause, fix,
#     units, put, skipped, failed, failures: [{unit, why}], origin_unchecked, last_ok }
#
# .why `last_ok` is carried across a failed run: STALE is judged from the last
#   GOOD run, so a box that fails every hour still ages toward ✗ STALE
# .why `origin_unchecked` (GROVE_BACKUP_ORIGIN_UNCHECKED) counts the trees whose origin did
#   not answer this pass: each packed against this box's view of origin, and packs again
#   every pass until it answers, so a lapsed git credential reads here, not in the journal
######################################################################
grove_backup_status_write() {
  local began="$1" verdict="$2" cause="$3" fix="$4" units="$5" put="$6" skipped="$7" failures_file="$8"
  local file at last_ok tmp
  file="$(grove_backup_status_file)"
  at="$(grove_backup_now)"
  last_ok="$(jq -r '.last_ok // empty' "$file" 2>/dev/null)"
  [[ "$verdict" == ok ]] && last_ok="$(grove_backup_iso "$at")"

  tmp="$file.tmp.$$"
  jq -n \
    --arg grove "${GROVE_BACKUP_GROVE:-}" \
    --arg began "$(grove_backup_iso "$began")" \
    --arg at "$(grove_backup_iso "$at")" \
    --arg verdict "$verdict" --arg cause "$cause" --arg fix "$fix" \
    --argjson units "$units" --argjson put "$put" --argjson skipped "$skipped" \
    --arg last_ok "$last_ok" --argjson unchecked "${GROVE_BACKUP_ORIGIN_UNCHECKED:-0}" \
    --argjson bytes "${GROVE_BACKUP_PASS_BYTES:-0}" \
    --slurpfile failures "$failures_file" \
    '{ version: 1,
       grove: (if $grove == "" then null else $grove end),
       began: $began, at: $at, verdict: $verdict,
       cause: (if $cause == "" then null else $cause end),
       fix: (if $fix == "" then null else $fix end),
       units: $units, put: $put, skipped: $skipped, bytes: $bytes,
       failed: ($failures | length), failures: $failures,
       origin_unchecked: $unchecked,
       last_ok: (if $last_ok == "" then null else $last_ok end) }' >"$tmp" || return 1
  chmod 644 "$tmp" && mv -f "$tmp" "$file" || return 1
  grove_backup_passes_append "$began" "$at" "$verdict" "$put" "$skipped" "$failures_file"
}

######################################################################
# the pass history — one line per pass, the last GROVE_BACKUP_PASSES_KEPT kept
#
#   /var/lib/grove-backup/passes.jsonl
#     { began, at, secs, verdict, put, skipped, bytes, failed, heaviest: [{unit, bytes}] }
#
# .why `rhx git.tree.backup.cost.get` reads it: what each pass cost, and which units cost it, with
#   no walk of the box. the by-dir read of WHY a unit moved walks every tree, so it runs only
#   when a traveler asks, never inside a pass
######################################################################
GROVE_BACKUP_PASSES_KEPT=64
grove_backup_passes_file() { printf '%s/passes.jsonl' "$(grove_backup_state_dir)"; }

# .what = does this box run the grove backup? rc 0 = yes: it wrote a status or a pass, its
#   timer is enrolled, or it says it is a camp grove
# 🛑 .why the box's own record wins over the env tag: a seat's shell can lack
#   GROVE_ENV_SERVER (a `zsh -ic` read over a duct), and a read that trusts the tag alone
#   declines on the one box it exists for
grove_backup_box_runs_backup() {
  [[ -f "$(grove_backup_status_file)" || -s "$(grove_backup_passes_file)" ]] && return 0
  systemctl is-enabled grove-backup.timer >/dev/null 2>&1 && return 0
  [[ "${GROVE_ENV_SERVER:-}" == cloud@* ]]
}

# .what = the eight heaviest puts of a pass as json `[{unit, bytes}]`, from its puts file ("bytes<TAB>unit")
#   usage: grove_backup_heaviest_units_get <puts file>
# .why awk reads to the end of its input, so the sort never takes a SIGPIPE under pipefail
grove_backup_heaviest_units_get() {
  [[ -s "$1" ]] || { echo "[]"; return 0; }
  sort -t$'\t' -k1,1nr "$1" | awk 'NR <= 8' \
    | jq -Rsc 'split("\n") | map(select(. != "") | split("\t") | { unit: (.[1:] | join("\t")), bytes: (.[0] | tonumber) })'
}

grove_backup_passes_append() {
  local began="$1" at="$2" verdict="$3" put="$4" skipped="$5" failures_file="$6" file tmp heavy
  file="$(grove_backup_passes_file)"
  heavy="$(grove_backup_heaviest_units_get "${GROVE_BACKUP_PASS_PUTS:-}")" || return 1
  tmp="$file.tmp.$$"
  {
    [[ -f "$file" ]] && tail -n $((GROVE_BACKUP_PASSES_KEPT - 1)) "$file"
    jq -nc --arg began "$(grove_backup_iso "$began")" --arg at "$(grove_backup_iso "$at")" \
      --argjson secs "$(( at - began ))" --arg verdict "$verdict" --argjson put "$put" --argjson skipped "$skipped" \
      --argjson bytes "${GROVE_BACKUP_PASS_BYTES:-0}" --argjson heavy "$heavy" --slurpfile failures "$failures_file" \
      '{ began: $began, at: $at, secs: $secs, verdict: $verdict, put: $put, skipped: $skipped,
         bytes: $bytes, failed: ($failures | length), heaviest: $heavy }'
  } >"$tmp" && chmod 644 "$tmp" && mv -f "$tmp" "$file"
}

# .what = an age in seconds, as a human reads it: 20m · 3h · 2d
grove_backup_age() {
  local secs="$1"
  [[ "$secs" -lt 0 ]] && secs=0
  [[ "$secs" -lt 3600 ]] && { printf '%dm' $((secs / 60)); return; }
  [[ "$secs" -lt 172800 ]] && { printf '%dh' $((secs / 3600)); return; }
  printf '%dd' $((secs / 86400))
}

# .what = seconds since an iso stamp this library wrote
grove_backup_age_of() {
  local then
  then="$(date -u -d "${1/Z/ UTC}" +%s 2>/dev/null)" || return 1
  printf '%d' $(( $(grove_backup_now) - then ))
}

######################################################################
# .what = the ONE line every surface prints — verify, `rhx git.tree.backup.get`,
#         and infra's `git.grove.stats` (which reads the same file)
#
#   ✓ 20m ago · 3 put · 9 skipped · 4.2 MB
#   ✗ FAILED · <cause> · 4m · last ok 5d ago      ✗ FAILED · <cause> · 4m · never ok
#   ✗ STALE · last ok 9h ago        ✗ STALE · never
#   ⏳ the first run is at work      ⏳ a pass is at work · last ok 9h ago
#   ✗ NOT ENROLLED
#
# usage: grove_backup_status_line [enrolled]   # enrolled = the timer is in place
# rc 0 on ✓, 1 on all else
######################################################################
# .what = is a backup run at work now? (a oneshot unit reads `activating` while it runs)
grove_backup_run_active() {
  [[ "$(systemctl show -p ActiveState --value grove-backup.service 2>/dev/null)" == activating ]]
}

grove_backup_status_line() {
  local enrolled="${1:-}" file verdict cause at last_ok put skipped bytes age ok_age ok_secs
  file="$(grove_backup_status_file)"

  # 🛑 a pass writes its status only at its end, and a box's first pass packs
  #   every tree. without this arm, every surface read `✗ STALE · never` over a
  #   healthy first pass
  if [[ ! -f "$file" ]] && grove_backup_run_active; then
    echo "⏳ the first run is at work"
    return 1
  fi

  if [[ ! -f "$file" ]]; then
    [[ "$enrolled" == enrolled ]] && { echo "✗ STALE · never"; return 1; }
    echo "✗ NOT ENROLLED"
    return 1
  fi

  verdict="$(jq -r '.verdict // "?"' "$file" 2>/dev/null)"
  cause="$(jq -r '.cause // "?"' "$file" 2>/dev/null)"
  at="$(jq -r '.at // empty' "$file" 2>/dev/null)"
  last_ok="$(jq -r '.last_ok // empty' "$file" 2>/dev/null)"
  put="$(jq -r '.put // 0' "$file" 2>/dev/null)"
  skipped="$(jq -r '.skipped // 0' "$file" 2>/dev/null)"
  bytes="$(jq -r '.bytes // empty' "$file" 2>/dev/null)"

  # a failed pass names when the backup last SUCCEEDED: the timer rewrites the failed
  #   pass's own end time every 3 hours, so that age alone says naught of what is safe
  if [[ "$verdict" != ok ]]; then
    age="$(grove_backup_age_of "$at")" && age=" · $(grove_backup_age "$age")" || age=""
    ok_age=" · never ok"
    if [[ -n "$last_ok" ]] && ok_secs="$(grove_backup_age_of "$last_ok")"; then
      ok_age=" · last ok $(grove_backup_age "$ok_secs") ago"
    fi
    echo "✗ FAILED · ${cause}${age}${ok_age}"
    return 1
  fi

  age="$(grove_backup_age_of "$last_ok")" || { echo "✗ FAILED · the status file is unreadable: $file"; return 1; }
  # a long pass at work is no stale backup, up to GROVE_BACKUP_PASS_BOUND_SECS: past it,
  #   even a pass at work has run too long to vouch for, and the line goes ✗
  if [[ "$age" -gt "$GROVE_BACKUP_STALE_SECS" && "$age" -le "$GROVE_BACKUP_PASS_BOUND_SECS" ]] && grove_backup_run_active; then
    echo "⏳ a pass is at work · last ok $(grove_backup_age "$age") ago"
    return 1
  fi
  if [[ "$age" -gt "$GROVE_BACKUP_STALE_SECS" ]]; then
    echo "✗ STALE · last ok $(grove_backup_age "$age") ago"
    return 1
  fi
  # the bytes ride last, so a reader that splits the line keeps each field it read before (a3)
  echo "✓ $(grove_backup_age "$age") ago · $put put · $skipped skipped${bytes:+ · $(grove_backup_bytes_human "$bytes")}"
}
