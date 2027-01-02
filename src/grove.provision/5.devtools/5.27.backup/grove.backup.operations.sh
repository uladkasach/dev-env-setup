#!/usr/bin/env bash
######################################################################
# .what = the grove backup's shared operations — one library, many callers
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

# .what = did the pack rules move since this box's last pass? rc 0 = yes. it records <digest>
#   in <dir> (the agent's own dir) as it reads, so a pass cut short and resumed names the
#   move once
# .why the first pass under new rules repacks every unit: hours, where a steady pass takes
#   minutes. a commander who reads the journal sees why at its top
# .note a box with no landed pass has no prior rules, so its first pass is no move. a box
#   whose agent landed passes before this record existed ran under other rules
grove_backup_pack_rules_moved() {
  local dir="$1" digest="$2" prior=""
  [[ -f "$dir/rules.digest" ]] && prior="$(cat -- "$dir/rules.digest")"
  printf '%s\n' "$digest" >"$dir/rules.digest.tmp" && mv -f -- "$dir/rules.digest.tmp" "$dir/rules.digest"
  [[ -n "$prior" ]] && { [[ "$prior" != "$digest" ]]; return; }
  [[ -n "$(jq -r '.last_ok // empty' "$dir/status.json" 2>/dev/null)" ]]
}

# .what = the suffix a restore writes beside a target it lays, until its last act lands
# .why declared here: the restore writes it, and the walk skips a target that bears it,
#   so a pass never backs up a half-laid tree as if it were whole
GROVE_BACKUP_RESTORE_UNFINISHED_SUFFIX=.grove-restore.unfinished
GROVE_BACKUP_RESTORE_UNFINISHED_MARK=grove-restore.unfinished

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

# .what = ask whether this box may put under its name, and claim it where it may: every act that puts asks
#   here first. rc 0 = it may · 2 = it may not, the cause and its fix named
grove_backup_prefix_ask() { # <agent dir> <index>
  if ! grove_backup_prefix_is_ours "$1" "$2"; then
    GROVE_BACKUP_CAUSE="grove=$GROVE_BACKUP_GROVE holds a backup this box never wrote"
    GROVE_BACKUP_FIX="if this box replaced $GROVE_BACKUP_GROVE, as camper: restore first, cd ~/git/more/dev-env-setup && rhx git.tree.backup.restore --from $GROVE_BACKUP_GROVE --all; then adopt the prefix, /usr/local/lib/grove-backup/grove-backup --adopt"
    return 2
  fi
  grove_backup_prefix_claim "$1"
}

######################################################################
# .what = open one act of the engine: every counter at zero, and a scratch dir of its own
#   sets GROVE_BACKUP_RUN_TMP. `grove_backup_run_end` clears it
# usage: grove_backup_run_begin [pass]     rc 0 · 1 = the scratch could not be made
#
# .why one home for the counters: the pass and each verb run the same step, and a counter the step adds
#   to and no one set is a fault only that verb would meet
# 🛑 .why a dir per act, never one shared: a verb on one crew runs beside a pass, and two acts in one
#   scratch would wipe each other's staged pack
# .why a lock file inside it: an act cut short leaves its scratch, maybe gigabytes. the next act takes the
#   lock of each dir it finds: taken = no one is at work there, so it is cleared; busy = left alone. a dir
#   with no such file is an older engine's, whose own pass may be at work in it, so the pass alone, which
#   has the box's run lock, clears it
######################################################################
grove_backup_run_begin() {
  local base door
  GROVE_BACKUP_RULES_DIGEST="$(grove_backup_pack_rules_digest)"
  GROVE_BACKUP_ORIGIN_UNCHECKED=0
  GROVE_BACKUP_TAG_DECLINED=0 GROVE_BACKUP_TAG_FAULT=0 GROVE_BACKUP_TAG_LANDED=0 GROVE_BACKUP_CLOCK_OFF=0
  GROVE_BACKUP_RET_LABELED=0 GROVE_BACKUP_RET_CORRECTED=0 GROVE_BACKUP_RET_ADOPTED=0 GROVE_BACKUP_RET_RETIRED=0 GROVE_BACKUP_RULES_ON=null
  GROVE_BACKUP_RUN_TMP="" GROVE_BACKUP_RUN_FD=""
  base="$(grove_backup_state_dir)/tmp"
  mkdir -p "$base" && chmod 700 "$base" || return 1

  # one act at a time clears and makes, so none clears a dir that was made and not yet locked
  exec {door}>>"$base.lock" && flock -w 60 "$door" || return 1
  grove_backup_run_clear_dead "$base" "${1:-}"
  GROVE_BACKUP_RUN_TMP="$(mktemp -d "$base/run.XXXXXX")" \
    && exec {GROVE_BACKUP_RUN_FD}>"$GROVE_BACKUP_RUN_TMP/live" \
    && flock -n "$GROVE_BACKUP_RUN_FD"
  local rc=$?
  exec {door}>&-
  [[ "$rc" -eq 0 ]] || return 1

  GROVE_BACKUP_PASS_BYTES=0
  GROVE_BACKUP_PASS_PUTS="$GROVE_BACKUP_RUN_TMP/puts.tsv"
  : >"$GROVE_BACKUP_PASS_PUTS" && : >"$GROVE_BACKUP_RUN_TMP/failures.json"
}

# .what = clear the scratch of each act that died: its lock is free. the caller has the door
# .why its lock file is opened to read: `flock <file>` makes one that is not there, so as an act took its own scratch
#   away, a file would land in it again, and that act would say its scratch could not be removed
grove_backup_run_clear_dead() { # <base> [pass]
  local entry
  for entry in "$1"/* "$1"/.[!.]*; do
    [[ -e "$entry" || -L "$entry" ]] || continue
    [[ -f "$entry/live" || "${2:-}" == pass ]] || continue
    if [[ -f "$entry/live" ]]; then (exec 9<"$entry/live" && flock -n 9) 2>/dev/null || continue; fi
    grove_backup_scratch_clear "$entry"
  done
}

# .what = close it: the scratch goes, and its lock with it
# .why it clears the dead again: a child of a killed act keeps that act's lock until it ends, so at the
#   begin its scratch still read as in use. a busy door means another act is at the same work: pass it by
grove_backup_run_end() {
  local base door
  [[ -n "${GROVE_BACKUP_RUN_TMP:-}" ]] || return 0
  base="${GROVE_BACKUP_RUN_TMP%/*}"
  grove_backup_scratch_clear "$GROVE_BACKUP_RUN_TMP"
  [[ -n "${GROVE_BACKUP_RUN_FD:-}" ]] && exec {GROVE_BACKUP_RUN_FD}>&-
  GROVE_BACKUP_RUN_TMP="" GROVE_BACKUP_RUN_FD=""
  exec {door}>>"$base.lock" || return 0
  flock -n "$door" && grove_backup_run_clear_dead "$base"
  exec {door}>&-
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
  # .why the identity gets three tries of 5s: aws gives it one try of 1s, and a grove's signer asks a
  #   remote service for it. one slow answer then reads as "no aws credential", and a whole pass is lost
  AWS_METADATA_SERVICE_TIMEOUT=5 AWS_METADATA_SERVICE_NUM_ATTEMPTS=3 \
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

# every key under a prefix → "key<TAB>last-modified<TAB>class<TAB>size in bytes" lines in $2
# .why read as json, never text: s3 allows a tab or a newline inside a key, and a text read
#   splits on both, so a key could forge the last-modified column latest is chosen by
grove_backup_s3_list() {
  local prefix="$1" out="$2" raw rc
  raw="$(mktemp)"
  grove_backup_aws s3:ListBucket "$raw" s3api list-objects-v2 \
    --bucket "$GROVE_BACKUP_BUCKET" --prefix "$prefix" \
    --query 'Contents[].[Key,LastModified,StorageClass,Size]' --output json
  rc=$?
  [[ "$rc" -eq 0 ]] && { grove_backup_s3_list_rows "$raw" "$out" || rc=1; }
  rm -f "$raw"
  return "$rc"
}

# .what = a list call's json → its rows, each admitted by its grammar, in <out>; each row
#   dropped is counted and named on stderr, as json, any byte outside print shown as `?`
# .why the ONE seam every lister reads through (the agent's latest, `get`, the restore): a key
#   with a control byte, a last-modified, a class, or a size outside its shape, is no row a put wrote
# usage: grove_backup_s3_list_rows <json file> <out>
GROVE_BACKUP_S3_ROW_ADMIT='type == "array" and length == 4
  and (.[0] | type == "string" and (test("[\u0001-\u001f\u007f-\u009f]") | not))
  and (.[1] | type == "string" and test("^[0-9]{4}-[0-9]{2}-[0-9]{2}T[0-9]{2}:[0-9]{2}:[0-9]{2}(\\.[0-9]+)?(Z|[+-][0-9]{2}:[0-9]{2})$"))
  and (.[2] | type == "string" and test("^[A-Z_]{1,32}$"))
  and (.[3] | type == "number" and . >= 0)'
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
  GROVE_BACKUP_AWS_ERR="✋ ConstraintError: a write names '$1', outside grove=$GROVE_BACKUP_GROVE/$GROVE_BACKUP_BOUND_INSIDE/; build each written key with grove_backup_key"
  return 7
}

# .what = the largest file one put call may carry; past it, the cli sends the file in parts
GROVE_BACKUP_S3_PUT_MAX_BYTES=5368709120

# .what = put one file at a key, its bytes checked by s3 as they land
# usage: grove_backup_s3_put <file> <key> <sha256 of its tar>
# 🛑 .why s3 checks them: a put that answers 200 over bytes a wire flipped would read as a backup, and
#   only a restore would find out. s3 refuses a body whose sha256 is not the one the call names
# .why the metadata names the hash of the TAR, never of the file: the skip compares content, and a
#   gzip upgrade changes every byte of the file and none of the content
grove_backup_s3_put() {
  local file="$1" key="$2" sha="$3" sum
  grove_backup_assert_in_bound "$key" || return
  if [[ "$(stat -c %s "$file" 2>/dev/null || echo 0)" -gt "$GROVE_BACKUP_S3_PUT_MAX_BYTES" ]]; then
    grove_backup_aws s3:PutObject /dev/null s3 cp "$file" "s3://$GROVE_BACKUP_BUCKET/$key" \
      --checksum-algorithm SHA256 --metadata "sha256=$sha" --only-show-errors --no-progress
    return
  fi
  sum="$(printf '%b' "$(sha256sum <"$file" | cut -c1-64 | sed 's/../\\x&/g')" | base64 -w 0)"
  grove_backup_aws s3:PutObject /dev/null s3api put-object \
    --bucket "$GROVE_BACKUP_BUCKET" --key "$key" --body "$file" \
    --metadata "sha256=$sha" --checksum-algorithm SHA256 --checksum-sha256 "$sum"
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
      GROVE_BACKUP_FIX="owed by ahbode/infrastructure: the grove name, declared at $file"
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
    GROVE_BACKUP_FIX="owed by ahbode/infrastructure: the bucket name, declared on the box at $file"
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
    GROVE_BACKUP_FIX="owed by ahbode/infrastructure: this grove's aws identity — the instance profile on ec2, roles anywhere on hetzner"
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
  GROVE_BACKUP_FIX="ask ahbode/infrastructure for this grove's own grant. it lets a box write under grove=<its slug>/$GROVE_BACKUP_BOUND_INSIDE/, and read its own grove and its declared predecessor; any other grove is the admin tier's alone"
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
#   grove=<slug>/bound=inside/user=<seat>/org=<org>/repo=<repo>/tree=<dir>/actors/date=<YYYY-MM-DD>.tar.gz
#   grove=<slug>/bound=inside/user=<seat>/home=<.claude|.rhachet>/date=<YYYY-MM-DD>.tar.gz
#
# .why `date=` marks the day a unit last CHANGED, never the day of the run: an
#   untouched clone is put once per refresh age (F8, S8)
# .why a clone's `tree=` is its repo name: the clone is the tree its repo contains
# .why `bound=inside/` [i008, g001]: a grove writes only its own bound. the bucket policy
#   refuses a put outside the allowed shapes, so this builder is the one place a write's
#   address is made. the old lane, `grove=<slug>/user=…`, is read until infra's purge, and
#   written by naught but the move's copy into the bound
######################################################################
GROVE_BACKUP_BOUND_INSIDE='bound=inside'
grove_backup_key() { printf 'grove=%s/%s/%s/date=%s.tar.gz' "$1" "$GROVE_BACKUP_BOUND_INSIDE" "$2" "$3"; }

######################################################################
# .what = what each key names: the ONE read of a key's shape, for every reader of a list
# usage: grove_backup_key_parse      (lines on stdin, the key first, any columns after it)
#   out: "kind<TAB>lane<TAB>grove<TAB>subject<TAB>when<TAB><the line as it came>", `-` for a part it lacks
#     kind    daily  = a day's snapshot of a subject, `when` its day
#             freeze = one file of a frozen tree, `when` its freeze stamp
#             other  = no snapshot: a record beside them (a dot path), an intake, a stray key
#     lane    in = the grove's own bound · old = the address before the bound · else = neither
#
# 🛑 .why one parse: a reader that matched a key by its own pattern would take a frozen file, an
#   intake, or a record for a day's snapshot, and each new kind of key would owe an edit in every
#   reader. a reader asks this for the kind, and names the one it reads (clamp:
#   prove.grove-backup-one-key-parse)
# .why each digit is spelled out: mawk reads no `{4}`
######################################################################
grove_backup_key_parse() {
  awk -v bound="$GROVE_BACKUP_BOUND_INSIDE/" '{
    k = $0; sub(/\t.*/, "", k)
    kind = "other"; lane = "else"; g = "-"; s = "-"; w = "-"
    if (match(k, /^grove=[^\/]+\//)) {
      g = substr(k, 7, RLENGTH - 7); r = substr(k, RLENGTH + 1)
      if (index(r, bound) == 1) { lane = "in"; r = substr(r, length(bound) + 1) }
      else if (r ~ /^user=/) lane = "old"
      if (lane != "else" && r !~ /(^|\/)\./) {
        if (match(r, /\/date=[0-9][0-9][0-9][0-9]-[0-9][0-9]-[0-9][0-9]\.tar\.gz$/) && RSTART > 1) {
          kind = "daily"; s = substr(r, 1, RSTART - 1); w = substr(r, RSTART + 6, 10) }
        else if (match(r, /\/freeze=[^\/]+\/[^\/]+$/) && RSTART > 1) {
          kind = "freeze"; s = substr(r, 1, RSTART - 1); w = substr(r, RSTART + 8); sub(/\/.*/, "", w) }
      }
    }
    print kind "\t" lane "\t" g "\t" s "\t" w "\t" $0 }'
}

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
# .what = one grove's objects, both lanes, merged: "key<TAB>lastmod<TAB>class<TAB>size" in <out>,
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

# .what = this grove's own index into <file>, for an act that puts. rc 0 · 2 = not read, the cause and its
#   fix named
grove_backup_index_set() { # <file>
  local rc
  grove_backup_s3_list_grove "$GROVE_BACKUP_GROVE" "$1"
  rc=$?
  [[ "$rc" -eq 0 ]] && return 0
  [[ "$rc" -eq 3 ]] && { grove_backup_cause_denied; return 2; }
  GROVE_BACKUP_CAUSE="the bucket could not be listed"
  GROVE_BACKUP_FIX="$GROVE_BACKUP_AWS_ERR"
  return 2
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
      if (lane == "in") { ik[id] = $1; il[id] = $2; ic[id] = $3 "\t" $4 }
      else { ok[id] = $1; ol[id] = $2; oc[id] = $3 "\t" $4 }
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
    # its subject, and the snapshot's own name within it
    subj="$(grove_backup_key_unit "$key")"
    jq -nc --arg unit "$subj" --arg key "$key" --arg leaf "${key##*"$subj"/}" \
      --arg why "$(grove_backup_move_fail_why_get "$rc")" \
      '{ unit: $unit, kind: "move", key: $key, leaf: $leaf, why: $why }' >>"$failures"
  done < <(grove_backup_move_todo "$raw")
  [[ $((GROVE_BACKUP_MOVE_REFUSED + GROVE_BACKUP_MOVE_LEFT)) -eq 0 ]]
}

# .what = the old-lane snapshots the move copies, in lastmod order: "key<TAB>class"
# .why latest only [i016]: the newest day of each subject; older history is redundant, and a copy
#   of it would double the bytes the move exists to cut. a subject the bound already contains is
#   left: the bound is newer
grove_backup_move_todo() {
  grove_backup_key_parse <"$1" | awk -F'\t' '
    $1 != "daily" { next }
    { id = $3 "\t" $4 }
    $2 == "in" { inbound[id] = 1; next }
    # ranked by its lastmod, the stamp the bucket put on it, never by the text of its key
    $2 == "old" { rank = $7 "\t" $6; if (!(id in top) || rank > top[id]) { top[id] = rank; class[id] = $8 } }
    END { for (id in top) if (!(id in inbound)) print top[id] "\t" class[id] }' \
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
#   pack again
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
  local day epoch
  day="$(grove_backup_key_day "$1")"
  [[ "$day" =~ ^[0-9]{4}-[0-9]{2}-[0-9]{2}$ ]] || return 1
  epoch="$(date -u -d "$day" +%s 2>/dev/null)" || return 1
  (( $(grove_backup_now) - epoch >= GROVE_BACKUP_REFRESH_DAYS * 86400 ))
}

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

# the subject a key names; a key that names no snapshot of one prints naught, rc 1 [i009]
grove_backup_key_unit() {
  local kind subject
  IFS=$'\t' read -r kind _ _ subject _ < <(printf '%s\n' "$1" | grove_backup_key_parse)
  [[ "$kind" != other ]] && printf '%s' "$subject"
}

# clone | worktree | orphan | setaside | home | conversation, from a unit id
grove_backup_unit_kind() {
  local unit="$1" repo tree
  [[ "$unit" == */tree=*/actors ]] && { printf 'conversation'; return; }
  [[ "$unit" == */home=* ]] && { printf 'home'; return; }
  [[ "$unit" == */orphan=* ]] && { printf 'orphan'; return; }
  [[ "$unit" == */setaside=* ]] && { printf 'setaside'; return; }
  repo="${unit#*/repo=}"; repo="${repo%%/*}"
  tree="${unit##*/tree=}"
  [[ "$repo" == "$tree" ]] && { printf 'clone'; return; }
  printf 'worktree'
}

# .what = the unit of the clone a tree belongs to, from the tree's own
grove_backup_unit_clone() {
  local repo
  repo="$(grove_backup_unit_field "$1" repo)"
  printf 'user=%s/org=%s/repo=%s/tree=%s' "$(grove_backup_unit_field "$1" user)" "$(grove_backup_unit_field "$1" org)" "$repo" "$repo"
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
  case "${GROVE_BACKUP_CAUSE:-}" in "aws unreachable"|"the list failed"|"the bucket could not be listed") return 0 ;; esac
  return 1
}

# the day a key's snapshot is of; a key that names no snapshot prints naught, rc 1
grove_backup_key_day() {
  local kind when
  IFS=$'\t' read -r kind _ _ _ when _ < <(printf '%s\n' "$1" | grove_backup_key_parse)
  [[ "$kind" != other ]] && printf '%s' "$when"
}

# a unit id with its seat (`user=<seat>/`) dropped, for display under that seat
grove_backup_unit_without_seat() { printf '%s' "${1#user=*/}"; }

# .what = the order a unit lays in: 1 clone · 2 worktree · 3 orphan, set-aside, or a conversation whose
#   tree never landed (one whose tree did lays right after it) · 4 home
# .why a worktree needs its clone laid first; plain files come last. the list reads the
#   same order, so what a human sees is what `--all` will do
grove_backup_unit_rank() {
  case "$(grove_backup_unit_kind "$1")" in
    clone) printf 1 ;; worktree) printf 2 ;; orphan|setaside|conversation) printf 3 ;; *) printf 4 ;;
  esac
}

# (the newest rules, `units_latest` · `units_less_beside` · `units_latest_field`, live in grove.backup.snapshots.sh)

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
# .why the days' snapshots alone: a record beside them (the migration receipt, `.proof/`) is put after the
#   last backup, and a frozen tree is put by a human's hand. neither says a pass landed
grove_backup_latest_object_time() {
  local lm
  lm="$(grove_backup_key_parse <"$1" | awk -F'\t' '$1 == "daily" { print $7 }' | sort | tail -n 1)"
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
# .why a hollow target counts too: git takes no template for a worktree, so a cut between its
#   `worktree add` and the twin leaves a tree with no file in it, and no twin
grove_backup_restore_is_unfinished() {
  local beside="$1$GROVE_BACKUP_RESTORE_UNFINISHED_SUFFIX" inner
  [[ -f "$beside" && ! -L "$beside" ]] || return 1
  [[ -e "$1" || -L "$1" ]] || return 0
  grove_backup_restore_is_hollow "$1" && return 0
  inner="$(grove_backup_restore_inner_mark_path "$1")" || return 1
  [[ -f "$inner" ]] && cmp -s -- "$beside" "$inner"
}

# .what = is <target> a dir no one has put a file in: empty, or a worktree git never checked out? so there is
#   naught in it to lose. rc 0 = yes
# .why no index: git writes one at the first checkout or add, so a tree a human ever used has it
grove_backup_restore_is_hollow() {
  local gd
  [[ -d "$1" && ! -L "$1" && ! -d "$1/.git" ]] || return 1
  [[ -z "$(find "$1" -mindepth 1 -maxdepth 1 ! -name .git -print -quit 2>/dev/null)" ]] || return 1
  [[ -e "$1/.git" ]] || return 0
  gd="$(sed -n 's/^gitdir: //p' "$1/.git" 2>/dev/null)"
  [[ -n "$gd" && ! -e "$gd/index" ]]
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

  # a crew at cold has no tree here, and is still work of this grove
  grove_backup_frozen_cold_walk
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

# .what = a byte count as a human reads it: 512 B · 640 KB · 1.2 MB · 11.2 GB
grove_backup_bytes_human() {
  awk -v b="${1:-0}" 'BEGIN {
    if (b < 1024) { printf "%d B", b; exit }
    if (b < 1048576) { printf "%d KB", b / 1024; exit }
    if (b < 1073741824) { printf "%.1f MB", b / 1048576; exit }
    printf "%.1f GB", b / 1073741824 }'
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