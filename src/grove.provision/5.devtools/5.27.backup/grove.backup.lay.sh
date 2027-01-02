#!/usr/bin/env bash
######################################################################
# .what = the lay: how a file of a backup becomes a clone, a worktree, or a dir again
#
# .who lays: the restore of a dead grove, the proof ahead of a removal, and a rethaw. each sets
#   the facts below, calls a lay, and reads back its rc and its lines. a lay prints naught itself
#
# the facts a caller sets
#   LAY_WORK    a scratch dir of its own
#   LAY_FROM    the grove the backup is of, as the lines name it
#   LAY_INTO    the dir to lay aside at, or empty: in the place it had under the seat's home
#   LAY_ALL     1 = a tree already here is kept, not refused
# and those a freeze or a rethaw alone sets, by `local`, so no other caller sees them
#   LAY_BASE       a repo of what origin has: a tree laid aside is built on it, never on a clone of origin
#   LAY_DEFUSE     no = lay it as it is: a pack read back to be compared, and deleted at once
#   LAY_GIT_MORE   yes = each file a tool left in its git dir comes back too
#   LAY_LEAVE      yes = the clone beside it stays as its neighbors have it, and a branch in use is refused
#   LAY_KEEP_MARK  yes = the mark of a lay in part stays on: the caller has more to lay
#
# what a lay leaves for its caller
#   LAY_LINES   what it did, one line each; the caller prints them, through a sink that strips
#               control bytes. a line that opens with three spaces is a child of the one above it
#
# .why it is SOURCED, never run: it declares, and acts on naught until a caller asks
######################################################################
LAY_WORK="" LAY_FROM="" LAY_INTO="" LAY_ALL=0
LAY_LINES=()
grove_backup_lay_say() { LAY_LINES+=("$1"); }

######################################################################
# a lay's outcome — the rc each step returns, named in one place
######################################################################
UNIT_LANDED=0 UNIT_REFUSED=2 UNIT_THAWS=3 UNIT_KEPT=4

# git, as the restore runs it: a unit from another box or seat may carry another owner
# .why no hook runs on the restore's own acts: a checkout fires post-checkout, a merge
#   post-merge, an update-ref reference-transaction, and a present clone's `core.hooksPath`
#   may name a dir the subject's own commit just laid. the defuse guards the NEXT git act; this
#   guards the acts of the restore itself. a present clone's `core.fsmonitor` runs a command too
grove_backup_lay_git() { local path="$1"; shift; git -c safe.directory='*' -c core.hooksPath=/dev/null -c core.fsmonitor=false -C "$path" "$@"; }

######################################################################
# .what = fetch one object into a file, or ask s3 to thaw it
# rc: UNIT_LANDED the file is here · UNIT_THAWS a thaw is requested or awaited (named) · 1 failed
######################################################################
# .what = a grant the bucket refused for one unit: the caller's owner to fix, so a ✋ with that
#   owner named — the same cause and fix `git.tree.backup.get` prints, never a fixless 💥
grove_backup_lay_fetch_denied() {
  grove_backup_cause_denied
  grove_backup_lay_say "✋ ConstraintError: $GROVE_BACKUP_CAUSE"
  grove_backup_lay_say "   └─ fix: $GROVE_BACKUP_FIX"
  return "$UNIT_REFUSED"
}

# .what = an archived object whose thaw the grant refused: past the 90-day reach, the admin
#   tier alone thaws it (S8), so the ✋ names the admin's command, never a retry by this box
grove_backup_lay_fetch_locked() {
  local key="$1" class="$2" grove="${1#grove=}"
  grove="${grove%%/*}"
  grove_backup_lay_say "✋ ConstraintError: sits in $class, past this box's 90-day reach"
  grove_backup_lay_say "   ├─ why: the grant locks a grove out of an archived object; the admin tier alone thaws it"
  grove_backup_lay_say "   └─ fix: at the admin tier, thaw it; then this same command lays it, once it reads"
  grove_backup_lay_say "      └─ rhx git.grove.backup.thaw --grove $grove --key '$key'"
  return "$UNIT_REFUSED"
}

# .what = may one object be read now?
# usage: grove_backup_object_readable_of <key> <class> <scratch file>
# rc: 0 yes · 1 the ask failed, GROVE_BACKUP_AWS_ERR says why · 3 denied · 4 its thaw is under way · 5 it needs one
# .why the head is asked past the class: a thaw does not change a file's class, so a list alone cannot say
grove_backup_object_readable_of() {
  local rc
  grove_backup_class_needs_thaw "$2" || return 0
  grove_backup_s3_head "$1" "$3"
  rc=$?
  [[ "$rc" -eq 0 || "$rc" -eq 3 ]] || return 1
  [[ "$rc" -eq 0 ]] || return 3
  case "$(grove_backup_s3_head_restore "$3")" in
    *'request="true"'*) return 4 ;;
    *'request="false"'*) return 0 ;;
  esac
  return 5
}

# .what = where this seat noted that it asked for a thaw of one object
grove_backup_lay_thaw_record() { printf '%s/.cache/grove-backup/thaw/%s' "$HOME" "$(printf '%s' "$1" | tr '/=' '__')"; }

grove_backup_lay_fetch() {
  local key="$1" class="$2" out="$3" rc stamp record since
  # a file on this disk, by its path: what a freeze just packed, or a rethaw just fetched
  if [[ "$class" == here ]]; then
    ln -sfT -- "$key" "$out" || { grove_backup_lay_say "💥 MalfunctionError: $key could not be read"; return 1; }
    grove_backup_lay_object_fits "$out" || return "$UNIT_REFUSED"
    return 0
  fi
  record="$(grove_backup_lay_thaw_record "$key")"

  grove_backup_object_readable_of "$key" "$class" "$LAY_WORK/head"
  rc=$?
  [[ "$rc" -eq 3 ]] && { grove_backup_lay_fetch_denied; return; }
  [[ "$rc" -eq 1 ]] && { grove_backup_lay_say "💥 MalfunctionError: its object could not be read: $GROVE_BACKUP_AWS_ERR"; return 1; }
  if [[ "$rc" -eq 4 ]]; then
    since="$(cat "$record" 2>/dev/null)"
    grove_backup_lay_say "🌙 sits in $class; its thaw is in progress"
    [[ -n "$since" ]] && grove_backup_lay_say "   ├─ asked $(grove_backup_age $(( $(grove_backup_now) - since ))) ago; eta 12–48h from the ask"
    grove_backup_lay_say "   └─ resume with the same command, once it reads"
    return "$UNIT_THAWS"
  fi
  if [[ "$rc" -eq 5 ]]; then
    grove_backup_s3_thaw "$key"
    rc=$?
    [[ "$rc" -eq 3 ]] && { grove_backup_lay_fetch_locked "$key" "$class"; return; }
    [[ "$rc" -ne 0 ]] && { grove_backup_lay_say "💥 MalfunctionError: the thaw could not be asked: $GROVE_BACKUP_AWS_ERR"; return 1; }
    stamp="$(grove_backup_now)"
    mkdir -p "$(dirname "$record")" && printf '%s\n' "$stamp" >"$record"
    grove_backup_lay_say "🌙 sits in $class"
    grove_backup_lay_say "   ├─ thaw requested"
    grove_backup_lay_say "   ├─ eta: 12–48h"
    grove_backup_lay_say "   └─ resume with the same command"
    return "$UNIT_THAWS"
  fi

  grove_backup_s3_get "$key" "$out"
  rc=$?
  if [[ "$rc" -eq 0 ]]; then
    rm -f "$record"
    grove_backup_lay_object_fits "$out" || return "$UNIT_REFUSED"
    return 0
  fi
  [[ "$rc" -eq 3 ]] && { grove_backup_lay_fetch_denied; return; }
  grove_backup_lay_say "💥 MalfunctionError: its object could not be read: $GROVE_BACKUP_AWS_ERR"
  return 1
}

# .what = may this object be laid: its bytes twice (the unpack, then the lay) leave the floor free?
# .why asked per unit, of its own size: a small unit lays on a near-full disk, and a huge
#   one is refused before it fills the disk the live clones sit on
grove_backup_lay_object_fits() {
  local file="$1" bytes
  # a full read, never `gzip -l`: its size is the true size modulo 2^32, so a 5 GiB unit
  #   or a gzip bomb would read as near naught. the read costs cpu, and no disk
  bytes="$(gzip -dc "$file" 2>"$file.gzerr" | wc -c; exit "${PIPESTATUS[0]}")" || {
    grove_backup_lay_say "💥 MalfunctionError: the fetched object is not a readable gzip: $(head -n 1 "$file.gzerr" 2>/dev/null)"
    grove_backup_lay_say "   └─ rerun the same command; if it returns, the object is torn in the bucket"
    return 1
  }
  grove_backup_disk_fits "$HOME" $(( 2 * ${bytes:-0} / 1024 )) && return 0
  grove_backup_lay_say "✋ ConstraintError: no room to lay this subject: $GROVE_BACKUP_DISK_WHY"
  grove_backup_lay_say "   └─ free space on the disk that holds $HOME, then rerun the same command"
  return 1
}

# .what = this box's grove name, as a fix-text names it; `<this grove>` where none is declared
grove_backup_lay_this_grove() {
  local name
  name="$(head -n 1 "$(grove_backup_name_file)" 2>/dev/null)"
  [[ "$name" =~ $GROVE_BACKUP_SLUG_PATTERN ]] && { printf '%s' "$name"; return 0; }
  printf '<this grove>'
}

# .what = name each path the pack cut as a credential: by shape or by content, it never left the dead grove
grove_backup_lay_report_cuts() {
  local u="$1"
  local -a cuts=()
  # a files unit an older agent wrote holds no manifest: no cut is known, and naught is named
  [[ -f "$u/.grove-backup/meta.json" ]] || return 0
  mapfile -t cuts < <(jq -r '(.cut // [])[] | strings' "$u/.grove-backup/meta.json" 2>/dev/null | tr -c '[:print:]\n' '?')
  # a rethaw names all that was let go from the crew's own record
  [[ "${#cuts[@]}" -gt 0 && "${LAY_LEAVE:-}" != yes ]] || return 0
  grove_backup_lay_say "🌙 $(grove_backup_plural "${#cuts[@]}" file) cut as a credential never left $LAY_FROM; re-derive $(grove_backup_lay_each_or_it "${#cuts[@]}") here"
  grove_backup_lay_say_each "${cuts[@]}"
}

# .what = a child line each, under the line said last: the first eight, and how many more
grove_backup_lay_say_each() {
  local n=0 line
  for line in "$@"; do
    n=$((n + 1))
    [[ "$n" -gt 8 ]] && { grove_backup_lay_say "   └─ … and $(( $# - 8 )) more"; return 0; }
    [[ "$n" -eq "$#" ]] && { grove_backup_lay_say "   └─ $line"; return 0; }
    grove_backup_lay_say "   ├─ $line"
  done
}

# .what = unpack one object into a fresh dir under the work dir; prints the dir
grove_backup_lay_unpack() {
  local file="$1" dir
  dir="$(mktemp -d "$LAY_WORK/unit.XXXXXX")"
  tar -xzf "$file" -C "$dir" || { grove_backup_scratch_clear "$dir"; return 1; }
  printf '%s\n' "$dir"
}

######################################################################
# the defuse — git-run code a unit carries, laid inert
#
# 🛑 .why a unit is untrusted, and git runs code it finds on disk: a hook, a config key
#   (`core.fsmonitor`, `core.sshCommand`, `filter.*`, `alias.*`), and a rebase todo's
#   `exec` line. the top tree's own config and hooks are cut on their own lane; this lane
#   is every OTHER git dir a unit holds — a nested repo, a bare-shaped dir, a worktree's
#   admin dir — and the tree's mid-rebase state. none is refused: a cut repo is a broken
#   repo (F16). each is laid inert, and named, with the act that arms it
######################################################################

# .what = may a nested git dir's config keep <key> with <value>? rc 0 = yes
# .why the format keys a repo needs to open, as their one plain value; then the remote and
#   upstream facts the top tree's lane already allows, held to that repo's own origin
grove_backup_lay_gitdir_key_is_kept() {
  local key="${1,,}" value="$2" origin="$3"
  case "$key" in
    core.repositoryformatversion) [[ "$value" =~ ^[01]$ ]] ;;
    core.bare|core.filemode|core.logallrefupdates|core.ignorecase|core.precomposeunicode|core.symlinks)
      [[ "${value,,}" =~ ^(true|false)$ ]] ;;
    extensions.objectformat) [[ "${value,,}" =~ ^(sha1|sha256)$ ]] ;;
    extensions.refstorage) [[ "${value,,}" =~ ^(files|reftable)$ ]] ;;
    *) grove_backup_config_entry_is_carried "$key" "$value" "$origin" ;;
  esac
}

# .what = the pronoun for a defuse count: `it` for one, `each` for more
grove_backup_lay_each_or_it() { [[ "$1" -eq 1 ]] && printf 'it' || printf 'each'; }

# .what = comment out each `exec` / `x` line of a rebase todo; prints how many
# .why `git rebase --continue` runs each such line as a shell command
grove_backup_lay_todo_defuse() {
  local todo="$1" n
  # a linked todo is read through its link, at a file this check never sees: dropped
  [[ -L "$todo" ]] && { rm -f "$todo"; printf '1'; return 0; }
  [[ -f "$todo" ]] || { printf '0'; return 0; }
  n="$(grep -cE '^[[:space:]]*(x|exec)([[:space:]]|$)' "$todo")"
  [[ "$n" -gt 0 ]] && sed -E -i 's/^([[:space:]]*(x|exec)([[:space:]]|$).*)$/# held by git.tree.backup.restore: \1/' "$todo"
  printf '%s' "${n:-0}"
}

# .what = a name a unit supplied, as a line prints it: each odd byte as `?`, cut at 200
grove_backup_lay_plain() { printf '%s' "${1:0:200}" | LC_ALL=C tr -c '\040-\176' '?'; }

######################################################################
# .what = one config of a nested git dir, made inert where a key of it may run a command, else left as it is
# usage: grove_backup_lay_config_defuse <config file> <its path from the tree's own dir> all|safe
#   `safe` = the keys a repo needs to open stay in force · `all` = none does
# .why each line becomes a comment, and none is deleted: it is the work of whoever set it, and a human who reads
#   it there puts it back by hand
######################################################################
grove_backup_lay_config_defuse() {
  local file="$1" rel="$2" keep="$3" key value origin kept="$LAY_WORK/gitdir.config" unsafe=0
  origin="$(git config -f "$file" --get remote.origin.url 2>/dev/null)"
  grove_backup_url_is_plain "$origin" || origin=""
  rm -f "$kept" && touch "$kept"
  # `-f` reads the file alone: no include is followed, and no key of it runs
  git config -f "$file" --list -z >"$kept.list" 2>/dev/null || { unsafe=1; DEFUSE_KEYS+=("$rel: git does not read it"); : >"$kept.list"; }
  while IFS= read -r -d '' key; do
    # a key with no `=` lists with no value of its own
    value=""
    [[ "$key" == *$'\n'* ]] && value="${key#*$'\n'}"
    key="${key%%$'\n'*}"
    if [[ "$keep" == safe ]] && grove_backup_lay_gitdir_key_is_kept "$key" "$value" "$origin"; then
      git config -f "$kept" --add "$key" "$value" || return 1
      continue
    fi
    unsafe=1
    DEFUSE_KEYS+=("$rel: $(grove_backup_lay_plain "$key")")
  done <"$kept.list"
  [[ "$unsafe" -eq 1 ]] || return 0
  { printf '# as it was, each line a comment since a key of it can run a command:\n'; sed 's/^/# /' "$file"; printf '\n'; } >>"$kept" && mv -f -- "$kept" "$file"
}

# .what = one git dir, made inert: each config with a key that can run a command turned to comments, each hook
#   laid NOT executable, each rebase `exec` turned to a comment
# .why its finds land in DEFUSE_KEYS DEFUSE_HOOKS DEFUSE_EXECS, read by grove_backup_lay_unit_defuse
grove_backup_lay_gitdir_defuse() { # <git dir> <its path from the tree's own dir>
  local gd="$1" rel="$2" hook todo
  # a linked config is read through its link: it may point at any file the unit has
  for todo in config config.worktree; do
    [[ -L "$gd/$todo" || ( -e "$gd/$todo" && ! -f "$gd/$todo" ) ]] && { grove_backup_scratch_clear "$gd/$todo" || return 1; DEFUSE_KEYS+=("$rel/$todo: it was a link, and is deleted"); }
  done
  [[ -f "$gd/config" ]] && { grove_backup_lay_config_defuse "$gd/config" "$rel/config" safe || return 1; }
  [[ -f "$gd/config.worktree" ]] && { grove_backup_lay_config_defuse "$gd/config.worktree" "$rel/config.worktree" all || return 1; }
  if [[ -L "$gd/hooks" ]]; then rm -f "$gd/hooks"; DEFUSE_HOOKS+=("$rel/hooks was a link, and is deleted"); fi
  for hook in "$gd/hooks"/*; do
    [[ -L "$hook" ]] && { rm -f "$hook"; DEFUSE_HOOKS+=("$rel/hooks/$(grove_backup_lay_plain "${hook##*/}") was a link, and is deleted"); continue; }
    # git runs a hook by its exact name, so a `.sample` it put there itself never runs
    [[ -f "$hook" && -x "$hook" && "$hook" != *.sample ]] || continue
    chmod 0644 "$hook" || return 1
    DEFUSE_HOOKS+=("chmod +x $(printf '%q' "$rel/hooks/$(grove_backup_lay_plain "${hook##*/}")")")
  done
  for todo in "$gd"/rebase-merge/git-rebase-todo "$gd"/rebase-merge/git-rebase-todo.backup; do
    DEFUSE_EXECS=$((DEFUSE_EXECS + $(grove_backup_lay_todo_defuse "$todo")))
  done
  return 0
}

# .what = every git dir under <root>, at any depth, made inert, then named
# usage: grove_backup_lay_unit_defuse <root> [<path to pass over>, default <root>/.grove-backup]
# .why shape, never name: a dir git would open (a HEAD, as a file OR a link — git reads a
#   link that names `refs/…` — beside a refs dir or a commondir file) is a git dir whatever
#   it is called, and a `.git` file may point at one the unit put under another name.
#   `.grove-backup` is the subject's own manifest, which no lay step reads as a repo, so it is
#   passed — but for the tree's own rebase state
# 🛑 .why it runs twice for a tree: on the unpacked unit, and on the laid tree after its last
#   lay (grove_backup_lay_tree_checkout). git opens the FINAL tree, and HEAD's checkout lays files no
#   unpacked unit holds: a planted pack can commit a git dir under any name. the second pass
#   passes over the tree's own `.git`, whose config and hooks have their own lane
# 🛑 .why the set is closed over git's own pointer: a `commondir` file names the dir git reads
#   config and hooks from, and that dir needs no HEAD (objects and refs suffice), so no HEAD
#   search lists it. each pointer is followed as git follows it, against its own dir, through
#   any link; one that lands inside <root> is made inert with the rest, one that leaves <root>
#   is dropped and named (git writes it relative, `../..`). a pointer into <prune> is passed:
#   that dir has its own lane. shape alone (objects + refs) is never the test: a store of
#   another tool holds both, and its config is no git config
grove_backup_lay_unit_defuse() {
  local u="$1" prune="${2:-$1/.grove-backup}" gd cf text common root_real prune_real rebase="$1/.grove-backup/checkout/rebase-merge"
  local -A gitdirs=()
  DEFUSE_KEYS=() DEFUSE_HOOKS=() DEFUSE_EXECS=0 DEFUSE_POINTERS=0
  # a freeze reads its own pack back, to compare it by every byte: it came from this disk a moment ago, no
  #   clone works in it, and it is deleted once it was compared
  [[ "${LAY_DEFUSE:-yes}" == no ]] && return 0
  root_real="$(realpath -- "$u")" || { grove_backup_lay_say "💥 MalfunctionError: could not read the real path of ${u}"; return 1; }
  prune_real="$(realpath -m -- "$prune")"
  while IFS= read -r -d '' gd; do
    [[ -d "$gd/refs" || -f "$gd/commondir" ]] || continue
    gitdirs["$(realpath -m -- "$gd")"]=1
  done < <(find "$u" -path "$prune" -prune -o -name HEAD \( -type f -o -type l \) -printf '%h\0' | sort -zu)
  while IFS= read -r -d '' cf; do
    gd="${cf%/commondir}"
    text=""
    [[ -f "$cf" && ! -L "$cf" ]] && IFS= read -r text <"$cf"
    common=""
    [[ -n "$text" && "$text" == /* ]] && common="$(realpath -m -- "$text")"
    [[ -n "$text" && "$text" != /* ]] && common="$(realpath -m -- "$gd/$text")"
    if [[ -z "$common" || "$common" != "$root_real"/* ]]; then
      rm -f "$cf" || return 1
      DEFUSE_POINTERS=$((DEFUSE_POINTERS + 1))
      continue
    fi
    [[ "$common" == "$prune_real" || "$common" == "$prune_real"/* ]] && continue
    gitdirs["$common"]=1
  done < <(find "$u" -path "$prune" -prune -o -name commondir -print0)
  while IFS= read -r -d '' gd; do
    grove_backup_lay_gitdir_defuse "$gd" "$(grove_backup_lay_plain "${gd#"$root_real"/}")" || { grove_backup_lay_say "💥 MalfunctionError: could not make the git dir ${gd#"$root_real"/} inert"; return 1; }
  done < <(printf '%s\0' "${!gitdirs[@]}" | LC_ALL=C sort -zu | grep -zv '^$')
  [[ "$DEFUSE_POINTERS" -gt 0 ]] \
    && grove_backup_lay_say "🌙 $(grove_backup_plural "$DEFUSE_POINTERS" "commondir pointer") dropped: $(grove_backup_lay_each_or_it "$DEFUSE_POINTERS") named a dir outside the tree, where git would read config and hooks"
  [[ -L "$rebase" ]] && { rm -f "$rebase"; DEFUSE_EXECS=$((DEFUSE_EXECS + 1)); }
  DEFUSE_EXECS=$((DEFUSE_EXECS + $(grove_backup_lay_todo_defuse "$rebase/git-rebase-todo") + $(grove_backup_lay_todo_defuse "$rebase/git-rebase-todo.backup")))
  if [[ "${#DEFUSE_KEYS[@]}" -gt 0 ]]; then
    grove_backup_lay_say "🌙 $(grove_backup_plural "${#DEFUSE_KEYS[@]}" "key") of a nested git config left as a comment there, since a key can run a command on the next git act"
    grove_backup_lay_say_each "${DEFUSE_KEYS[@]}"
  fi
  if [[ "${#DEFUSE_HOOKS[@]}" -gt 0 ]]; then
    grove_backup_lay_say "🌙 $(grove_backup_plural "${#DEFUSE_HOOKS[@]}" "hook") of a nested git dir laid NOT executable: read $(grove_backup_lay_each_or_it "${#DEFUSE_HOOKS[@]}"), then arm $(grove_backup_lay_each_or_it "${#DEFUSE_HOOKS[@]}")"
    grove_backup_lay_say_each "${DEFUSE_HOOKS[@]}"
  fi
  [[ "$DEFUSE_EXECS" -gt 0 ]] \
    && grove_backup_lay_say "🌙 $(grove_backup_plural "$DEFUSE_EXECS" "exec line") of a rebase left as a comment, since --continue runs $(grove_backup_lay_each_or_it "$DEFUSE_EXECS"): read the todo, then restore what you trust: git rebase --edit-todo"
  return 0
}

# .what = does this restore read the version <unit dir>'s manifest names? a refusal is named
grove_backup_lay_unit_version_is_read() {
  local version reads="${GROVE_BACKUP_UNIT_VERSIONS_READ[*]}"
  version="$(jq -r '.version' "$1/.grove-backup/meta.json" 2>/dev/null)"
  grove_backup_unit_version_is_read "$version" && return 0
  grove_backup_lay_say "✋ ConstraintError: this subject's manifest is version '${version//[^0-9a-z]/?}'; this restore reads versions ${reads// /, }"
  grove_backup_lay_say "   └─ a newer agent wrote it: pull this repo, then rerun"
  return 1
}

# 🛑 .what = the ONE door every unit opens through: fetch, unpack, and check it by its kind;
#   sets UNIT_DIR. <kind> is `tree` (a clone or a worktree) or `files` (home, orphan, set-aside)
# .why a unit is untrusted (see grove.backup.pack.sh), and a check on one door is no
#   check where a neighbour door opens the same bucket. a tree unit's manifest and every
#   path it lays are checked; a files unit's every path is checked. a top-level `.git` in a
#   files unit is refused: an orphan lands where the walk reads `.git` as a repo, so a
#   planted config would run on the next pass
# .why each member a lay step reads is admitted here, once: the manifest and refs.txt by
#   their grammar (a ref is an argument to git), and every git dir at any depth laid inert
#   (grove_backup_lay_unit_defuse). a member no step names is never read
# .why no `$(…)`: the lines it adds would die with the subshell
grove_backup_lay_unit_open() {
  local key="$1" class="$2" kind="$3" version rel
  UNIT_DIR=""
  grove_backup_lay_fetch "$key" "$class" "$LAY_WORK/obj.tar.gz" || return $?
  UNIT_DIR="$(grove_backup_lay_unpack "$LAY_WORK/obj.tar.gz")" || { grove_backup_lay_say "💥 MalfunctionError: the object did not unpack"; return 1; }
  # a files unit's manifest is asked its version too, where it has one: a unit written before
  #   the files manifest existed holds none, and lays as it always did
  if [[ "$kind" == files && -f "$UNIT_DIR/.grove-backup/meta.json" ]]; then
    grove_backup_lay_unit_version_is_read "$UNIT_DIR" || return "$UNIT_REFUSED"
  fi
  # the one admit the writer also asked of this unit before its put (grove_backup_unit_admit)
  if [[ "$kind" == files ]]; then
    grove_backup_unit_admit "$UNIT_DIR" files || { grove_backup_lay_unit_refuse_foreign "$GROVE_BACKUP_UNIT_WHY"; return; }
    grove_backup_lay_unit_defuse "$UNIT_DIR"
    return
  fi
  if [[ ! -f "$UNIT_DIR/.grove-backup/meta.json" ]]; then
    grove_backup_lay_say "✋ ConstraintError: this object holds no tree manifest (.grove-backup/meta.json); it is no tree subject"
    grove_backup_lay_say "   └─ the grove's next pass writes one: rhx git.tree.backup.get --from $LAY_FROM --list"
    return "$UNIT_REFUSED"
  fi
  grove_backup_lay_unit_version_is_read "$UNIT_DIR" || return "$UNIT_REFUSED"
  grove_backup_unit_admit "$UNIT_DIR" tree || { grove_backup_lay_unit_refuse_foreign "$GROVE_BACKUP_UNIT_WHY"; return; }
  grove_backup_lay_unit_defuse "$UNIT_DIR"
}

# .what = refuse a unit that names what no backup writes: one wording, one pointer, for every such cause
# .why no pass of this repo writes such a unit, so the list of what the grove did write is the next read
grove_backup_lay_unit_refuse_foreign() {
  grove_backup_lay_say "✋ ConstraintError: this subject names what no backup writes ($1); naught of it is laid"
  grove_backup_lay_say "   └─ no pass writes such a subject; read who did: rhx git.tree.backup.get --from $LAY_FROM --list"
  return "$UNIT_REFUSED"
}

# .why `== null`, never `// empty`: jq's `//` reads `false` as absent, so `point_in_time: false`
#   would read back as no answer, and its warn would never print
grove_backup_lay_meta() { jq -r --arg f "$2" 'if .[$f] == null then empty else .[$f] end' "$1/.grove-backup/meta.json"; }

######################################################################
# the graft — a unit's refs into a live clone, fast-forward only
######################################################################

# .what = the worktree that has <branch> checked out in the live clone, if any
grove_backup_lay_live_checkout_of() {
  local live="$1" branch="$2"
  grove_backup_lay_git "$live" worktree list --porcelain \
    | awk -v want="branch refs/heads/$branch" '/^worktree / { wt = substr($0, 10) } $0 == want { print wt }'
}

# .what = land a sha as a new ref beside the live one; never move a present one
# rc 0 landed or already there · 1 the name holds another sha · 2 the write failed (named)
grove_backup_lay_land_aside() {
  local live="$1" name="$2" sha="$3" have
  have="$(grove_backup_lay_git "$live" rev-parse -q --verify "refs/heads/$name")"
  if [[ -z "$have" ]]; then
    grove_backup_lay_graft_ref_write "$live" "$name" "$sha" "" && return 0
    return 2
  fi
  [[ "$have" == "$sha" ]] && return 0
  return 1
}

# .what = set refs/heads/<name> to <sha>, only from <old> (empty: only if absent); a failure is named
grove_backup_lay_graft_ref_write() {
  local live="$1" name="$2" sha="$3" old="$4"
  grove_backup_lay_git "$live" update-ref "refs/heads/$name" "$sha" "$old" 2>"$LAY_WORK/ref.err" && return 0
  grove_backup_lay_say "💥 MalfunctionError: could not set refs/heads/$name: $(head -n 1 "$LAY_WORK/ref.err")"
  return 1
}

# .what = graft one ref into the live clone, fast-forward only, and say what moved
# usage: grove_backup_lay_graft_ref <live> <grove> <name> <sha> <label> branch|aside
# sets GRAFT_NAME to the branch name the sha now lives at, if any
grove_backup_lay_graft_ref() {
  local live="$1" grove="$2" name="$3" sha="$4" label="$5" role="$6"
  local have count wt pad
  pad="$(printf '%-28s' "$name")"
  have="$(grove_backup_lay_git "$live" rev-parse -q --verify "refs/heads/$name")"
  GRAFT_NAME="$name"

  if [[ -z "$have" ]]; then
    count="$(grove_backup_lay_git "$live" rev-list --count "$sha" --not --exclude="refs/heads/$name" --all 2>/dev/null)"
    grove_backup_lay_graft_ref_write "$live" "$name" "$sha" "" || return 1
    [[ "$role" == aside ]] && { grove_backup_lay_say "$pad + $label, kept aside"; return 0; }
    grove_backup_lay_say "$pad + new branch · $(grove_backup_plural "${count:-0}" commit) this clone lacked"
    return 0
  fi
  [[ "$have" == "$sha" ]] && { grove_backup_lay_say "$pad = (already equal)"; return 0; }

  if grove_backup_lay_git "$live" merge-base --is-ancestor "$sha" "$have"; then
    grove_backup_lay_say "$pad = (live is ahead; kept)"
    return 0
  fi

  if [[ "$role" == aside ]]; then
    grove_backup_lay_say "$pad ≠ differs from the live ref; left as it stands"
    GRAFT_NAME=""
    return 0
  fi

  # diverged — never forced, never skipped silently
  if ! grove_backup_lay_git "$live" merge-base --is-ancestor "$have" "$sha"; then
    GRAFT_NAME="$grove/$name"
    grove_backup_lay_land_aside "$live" "$grove/$name" "$sha"
    case $? in
      0) grove_backup_lay_say "$pad ≠ diverged (live ${have:0:8}, $grove ${sha:0:8}); landed as $grove/$name" ;;
      1) grove_backup_lay_say "$pad ≠ diverged (live ${have:0:8}, $grove ${sha:0:8}); $grove/$name holds another sha, so neither moved"
         GRAFT_NAME="" ;;
      *) return 1 ;;
    esac
    return 0
  fi

  # ahead — fast-forward, unless it is checked out on a dirty tree
  count="$(grove_backup_lay_git "$live" rev-list --count "$have..$sha")"
  wt="$(grove_backup_lay_live_checkout_of "$live" "$name")"
  if [[ -z "$wt" ]]; then
    grove_backup_lay_graft_ref_write "$live" "$name" "$sha" "$have" || return 1
    grove_backup_lay_say "$pad + fast-forward · $(grove_backup_plural "$count" commit)"
    return 0
  fi
  # an untracked file never blocks it: `merge --ff-only` refuses on its own where it would overwrite one
  if [[ -z "$(grove_backup_lay_git "$wt" status --porcelain --untracked-files=no)" ]]; then
    grove_backup_lay_git "$wt" merge --ff-only --quiet "$sha" \
      && { grove_backup_lay_say "$pad + fast-forward · $(grove_backup_plural "$count" commit) · checked out, its tree clean"; return 0; }
  fi
  GRAFT_NAME="$grove/$name"
  grove_backup_lay_land_aside "$live" "$grove/$name" "$sha"
  [[ $? -ge 2 ]] && return 1
  grove_backup_lay_say "$pad ≠ $(grove_backup_plural "$count" commit) ahead, and checked out on a dirty tree; landed as $grove/$name"
  grove_backup_lay_say "   └─ once the tree is clean: git -C $wt merge --ff-only $grove/$name"
  return 0
}

######################################################################
# the tree steps — each a plain git act on a unit dir <u>
######################################################################

# .what = a repo at <dir> that holds what origin holds: a clone of origin, or an
#         empty repo where the unit names no origin (its pack then holds all)
# .why `--template`: the half-lay mark's twin lands inside the git dir at git's first act,
#   so a cut clone holds it, and a clone made by any other hand never does
# .why a failed clone clears its mark with its dir: a mark left beside naught would read, to
#   a later rerun, as license to wipe whatever a human put there next
grove_backup_lay_tree_base() {
  local u="$1" dir="$2" origin tpl
  origin="$(grove_backup_lay_meta "$u" origin)"
  mkdir -p "$(dirname "$dir")" || return 1
  tpl="$(grove_backup_lay_unfinished_template "$dir")" || { grove_backup_lay_say "💥 MalfunctionError: could not make a git template"; return 1; }
  # a freeze lays its pack aside from what origin has and naught else, so a commit the pack lacks shows
  if [[ -n "${LAY_BASE:-}" ]]; then
    git init -q --template="$tpl" "$dir" && mkdir -p "$dir/.git/objects/info" && printf '%s/objects\n' "$LAY_BASE" >"$dir/.git/objects/info/alternates" \
      && { [[ ! -f "$LAY_BASE/packed-refs" ]] || cp -- "$LAY_BASE/packed-refs" "$dir/.git/packed-refs"; } && return 0
    grove_backup_lay_say "💥 MalfunctionError: could not make a repo at $dir"
    return 1
  fi
  if [[ -z "$origin" ]]; then
    git init -q --template="$tpl" "$dir" && return 0
    grove_backup_lay_say "💥 MalfunctionError: could not make a repo at $dir"
    grove_backup_lay_unfinished_clear "$dir"
    return 1
  fi
  # bounded, with -k: a stalled origin must end in a verdict, never hold the lock
  if ! timeout -k 10 600 env GIT_TERMINAL_PROMPT=0 git -c core.hooksPath=/dev/null clone -q --no-checkout --template="$tpl" -- "$origin" "$dir" 2>"$LAY_WORK/clone.err" </dev/null; then
    grove_backup_lay_say "💥 MalfunctionError: origin could not be cloned: $origin"
    # a fresh grove's likeliest cause is its git credential, which a rerun alone never fixes
    grep -qiE 'authentication|could not read username|permission denied|terminal prompts disabled|403|401' "$LAY_WORK/clone.err" \
      && grove_backup_lay_say "   └─ $(head -n 1 "$LAY_WORK/clone.err"); this grove's git credential did not answer: from the laptop, rhx git.grove.ready.verify $(grove_backup_lay_this_grove) --from 5, then rerun"
    grep -qiE 'authentication|could not read username|permission denied|terminal prompts disabled|403|401' "$LAY_WORK/clone.err" \
      || grove_backup_lay_say "   └─ $(head -n 1 "$LAY_WORK/clone.err"); rerun once origin answers"
    rm -rf "$dir"
    grove_backup_lay_unfinished_clear "$dir"
    return 1
  fi
}

# .what = the subject's commits into the repo at <dir>, then a check that each kept ref is whole
grove_backup_lay_tree_objects() {
  local u="$1" dir="$2" sha ref want lacks
  if ! grove_backup_lay_git "$dir" index-pack --stdin <"$u/.grove-backup/objects.pack" >/dev/null 2>"$LAY_WORK/pack.err"; then
    grove_backup_lay_say "💥 MalfunctionError: the subject's commits did not index: $(head -n 1 "$LAY_WORK/pack.err")"
    return 1
  fi
  # the walk stops at each ref this repo already holds, so it reads only the subject's own commits.
  #   a unit leans on origin's default branch and tags; where that moved (a force-push), origin
  #   may still hold the sha under no ref this clone fetched, so it is asked by name: first the tip,
  #   then the commit beneath it that git could not read, which a human may have pushed since
  while read -r sha ref; do
    grove_backup_lay_git "$dir" rev-list --objects --quiet "$sha" --not --all >/dev/null 2>"$LAY_WORK/whole.err" && continue
    lacks="$(grep -oE '[0-9a-f]{40,64}' "$LAY_WORK/whole.err" | head -n 1)"
    for want in "$sha" ${lacks:+"$lacks"}; do
      [[ -n "$(grove_backup_lay_meta "$u" origin)" ]] \
        && timeout -k 10 300 env GIT_TERMINAL_PROMPT=0 git -c safe.directory='*' -c core.hooksPath=/dev/null -C "$dir" fetch -q --no-write-fetch-head --end-of-options origin "$want" </dev/null >/dev/null 2>&1 \
        && grove_backup_lay_git "$dir" rev-list --objects --quiet "$sha" >/dev/null 2>&1 && continue 2
    done
    # a human knows a branch by its name, and HEAD is most often one
    [[ "$ref" != HEAD ]] || ref="$(awk -v sha="$sha" '$1 == sha && $2 ~ /^refs\/heads\// { print substr($2, 12); exit }' "$u/.grove-backup/refs.txt")"
    grove_backup_lay_say "💥 MalfunctionError: ${ref:-HEAD}, at ${sha:0:12}, is not whole here, and origin does not have the rest: git says $(head -n 1 "$LAY_WORK/whole.err")"
    [[ -z "$lacks" ]] || grove_backup_lay_say "   └─ from any clone that has it: git push origin $lacks:refs/heads/kept-${lacks:0:12}, then run this again"
    return 1
  done <"$u/.grove-backup/refs.txt"
}

# .what = one write to a repo's config; where another git has it locked, wait for that one and try again, up to 10s
# usage: grove_backup_lay_config_write <dir> <err file> <git config args>…     rc: as git config
# .why a clone's config is shared by each tree of it, and git gives up at once on a lock another git has for a
#   moment: a neighbor at work, or a second call-back. so no lock of ours would be enough
grove_backup_lay_config_write() {
  local dir="$1" err="$2" tries=100 rc; shift 2
  while true; do
    LC_ALL=C grove_backup_lay_git "$dir" config "$@" 2>"$err"; rc=$?
    [[ "$rc" -ne 0 && "$tries" -gt 0 ]] && grep -q 'could not lock config file .*File exists' "$err" || return "$rc"
    tries=$((tries - 1)); sleep 0.1
  done
}

# .what = the subject's branch and remote config, exclude list, and hooks, into <common dir>
#
# 🛑 .why a unit is untrusted here (see grove.backup.pack.sh, `a unit is UNTRUSTED input`)
#   - only a key AND value grove_backup_config_entry_is_carried allows is set; each other
#     key is named and dropped, so no unit sets a git key that runs a command, nor points
#     origin, a remote, or an upstream anywhere the subject's own origin does not
#   - <mode> `fresh` (the default) is a clone this restore just made: the subject's set
#     replaces each carried key, and its exclude is laid whole. `present` is a clone the
#     human already holds: no key of theirs is cleared or changed, only a key absent here
#     is added, and only an exclude line absent here is appended. `leave` is that clone too, for a
#     rethaw: what its neighbors share is theirs, so only the keys of <branch> are added
#   - a hook is code the next git act would run, so each lands NOT executable, named,
#     with the one command that arms it once a human has read it. a hook this clone
#     already holds is kept as it stands
grove_backup_lay_tree_repo_state() { # <u> <dir> <common dir> [fresh|present|leave] [<branch>]
  local u="$1" dir="$2" cd="$3" mode="${4:-fresh}" own="branch.${5:-}." key value hook name origin line
  local rs="$u/.grove-backup/repo" carried="$LAY_WORK/config.carried"
  local -a dropped=()
  origin="$(grove_backup_lay_meta "$u" origin)"
  if [[ -s "$rs/config.list" ]]; then
    : >"$carried"
    while read -r key value; do
      # a key of `a.b` begins as one of `a` does
      [[ "$mode" != leave || ( "$key" == "$own"* && "${key#"$own"}" != *.* ) ]] || continue
      grove_backup_config_entry_is_carried "$key" "$value" "$origin" && { printf '%s %s\n' "$key" "$value" >>"$carried"; continue; }
      # printed, so a byte outside a plain key's charset prints as `?`, never raw
      dropped+=("${key//[^A-Za-z0-9._-]/?}")
    done <"$rs/config.list"
    # a live clone: a key it already holds is the human's, kept as it stands
    if [[ "$mode" != fresh ]]; then
      while read -r key value; do
        [[ -n "$(grove_backup_lay_git "$dir" config --get-all "$key" 2>/dev/null)" ]] && continue
        printf '%s %s\n' "$key" "$value"
      done <"$carried" >"$carried.absent"
      mv "$carried.absent" "$carried"
    fi
    # git exits 5 on an unset of a key that is absent: that is the one silence allowed
    [[ "$mode" == fresh ]] && while read -r key; do
      grove_backup_lay_config_write "$dir" "$LAY_WORK/unset.err" --unset-all "$key"
      case $? in 0|5) ;; *) grove_backup_lay_say "💥 MalfunctionError: could not clear $key: $(head -n 1 "$LAY_WORK/unset.err")"; return 1 ;; esac
    done < <(cut -d' ' -f1 "$carried" | sort -u)
    while read -r key value; do
      grove_backup_lay_config_write "$dir" "$LAY_WORK/add.err" --add "$key" "$value" && continue
      grove_backup_lay_say "💥 MalfunctionError: could not set $key: $(head -n 1 "$LAY_WORK/add.err")"
      return 1
    done <"$carried"
  fi
  [[ "${#dropped[@]}" -gt 0 ]] \
    && grove_backup_lay_say "⚠️ $(grove_backup_plural "${#dropped[@]}" "config key") dropped, since no backup keeps it: ${dropped[*]}"
  [[ "$mode" == leave ]] && return 0
  if [[ -f "$rs/exclude" && "$mode" == fresh ]]; then
    grove_backup_lay_git_state "$rs" exclude "$cd" info/exclude \
      || { grove_backup_lay_say "💥 MalfunctionError: info/exclude could not be laid"; return 1; }
  fi
  if [[ -f "$rs/exclude" && "$mode" != fresh ]]; then
    { mkdir -p "$cd/info" && touch "$cd/info/exclude"; } \
      || { grove_backup_lay_say "💥 MalfunctionError: info/exclude could not be made"; return 1; }
    while IFS= read -r line || [[ -n "$line" ]]; do
      grep -qxF -- "$line" "$cd/info/exclude" && continue
      printf '%s\n' "$line" >>"$cd/info/exclude" \
        || { grove_backup_lay_say "💥 MalfunctionError: info/exclude could not take a line"; return 1; }
    done <"$rs/exclude"
  fi
  for hook in "$rs/hooks"/*; do
    [[ -f "$hook" ]] || continue
    name="${hook##*/}"
    [[ -e "$cd/hooks/$name" ]] && continue
    mkdir -p "$cd/hooks" && install -m 0644 "$hook" "$cd/hooks/$name" \
      || { grove_backup_lay_say "💥 MalfunctionError: could not lay hook $name"; return 1; }
    grove_backup_lay_say "🌙 hook $name laid, NOT executable: read it, then arm it: chmod +x $cd/hooks/$name"
  done
  return 0
}

# .what = how many entries the stash of <dir> holds
grove_backup_lay_stash_entry_count() { grove_backup_lay_git "$1" stash list 2>/dev/null | wc -l | tr -d ' '; }

# .what = the branch name a full ref names: refs/heads/feat-x → feat-x
grove_backup_lay_branch_of_ref() { printf '%s\n' "${1#refs/heads/}"; }

# .what = the stash, with every entry its reflog held
grove_backup_lay_tree_stash() {
  local u="$1" dir="$2" cd="$3" sha have
  sha="$(awk '$2 == "refs/stash" { print $1 }' "$u/.grove-backup/refs.txt")"
  [[ -n "$sha" ]] || return 0
  have="$(grove_backup_lay_git "$dir" rev-parse -q --verify refs/stash)"
  if [[ -z "$have" ]]; then
    grove_backup_lay_git "$dir" update-ref refs/stash "$sha" "" 2>"$LAY_WORK/ref.err" \
      || { grove_backup_lay_say "💥 MalfunctionError: could not set refs/stash: $(head -n 1 "$LAY_WORK/ref.err")"; return 1; }
    if [[ -f "$u/.grove-backup/checkout/logs/refs/stash" ]]; then
      grove_backup_lay_git_state "$u/.grove-backup/checkout" logs/refs/stash "$cd" logs/refs/stash \
        || { grove_backup_lay_say "💥 MalfunctionError: the stash's reflog could not be laid; its entries past the first are not here"; return 1; }
    fi
    grove_backup_lay_say "+ stash · $(grove_backup_plural "$(grove_backup_lay_stash_entry_count "$dir")" entry entries)"
    return 0
  fi
  [[ "$have" == "$sha" ]] && return 0
  grove_backup_lay_graft_ref "$dir" "$LAY_FROM" "$LAY_FROM/stash" "$sha" "stash entry, from refs/stash" aside
}

# .what = unstage each index entry whose blob never came; the pack cuts a staged secret
#   (GROVE_BACKUP_SECRET_SHAPES), and an index that names an absent blob breaks every git read
grove_backup_lay_index_drop_uncarried() {
  local wt="$1" entry sha path n=0 absent
  # `--batch-check` answers `<sha> missing` for each blob the store lacks
  absent="$(grove_backup_lay_git "$wt" ls-files -s | awk '{ print $2 }' | grove_backup_lay_git "$wt" cat-file --batch-check | awk '$2 == "missing" { print $1 }')"
  [[ -n "$absent" ]] || return 0
  while IFS= read -r -d '' entry; do
    sha="$(cut -d' ' -f2 <<<"${entry%%$'\t'*}")"
    path="${entry#*$'\t'}"
    grep -qxF -- "$sha" <<<"$absent" || continue
    grove_backup_lay_git "$wt" update-index --force-remove -- "$path" \
      || { grove_backup_lay_say "💥 MalfunctionError: could not unstage $path, whose staged copy was not carried"; return 1; }
    n=$((n + 1))
  done < <(grove_backup_lay_git "$wt" ls-files -s -z)
  grove_backup_lay_say "🌙 $(grove_backup_plural "$n" "staged path") of a secret shape left unstaged; its copy never left the dead grove"
}

# .what = does <rel> under <root> pass through a symlink on its way? then a write or a
#   delete at it would land wherever that link points, outside the tree it names
grove_backup_lay_path_crosses_a_link() {
  local root="$1" dir
  grove_backup_lay_dir_of dir "$2"
  while [[ "$dir" != . && "$dir" != / ]]; do
    [[ -L "$root/$dir" ]] && return 0
    grove_backup_lay_dir_of dir "$dir"
  done
  return 1
}

# .what = set <var> to the dir part of <path>, as `dirname` gives it for a path that ends on
#   its leaf, with no fork
# usage: grove_backup_lay_dir_of <var> <path>
# .why each file a restore lays asks this at every depth of its path: as a `$(dirname …)`
#   subshell, a home unit of ~40k files paid ~15 forks a file, and an 8 GiB `.claude` outran
#   the live proof's 600s bound on the ec2 grove
grove_backup_lay_dir_of() {
  local _path="$2"
  [[ "$_path" == */* ]] || { printf -v "$1" '%s' .; return 0; }
  _path="${_path%/*}"
  printf -v "$1" '%s' "${_path:-/}"
}

# 🛑 .what = the ONE step that writes a unit's file into place: <src root>/<rel> at <dst root>/<rel>
# usage: grove_backup_lay_path <src root> <dst root> <rel>
# rc: 0 laid · 3 refused, a dir on its way at <dst> is a link · 1 a fault
# .why a write through a link lands wherever it points: a link one unit laid (a planted commit,
#   a prior run) would carry the next unit's file out of the tree, into the seat's home. so
#   each lay asks, at the moment it writes, before `mkdir -p` (which follows a link) runs
# .why staged in the leaf's own dir, then renamed: a rename never follows a link at the leaf,
#   and a killed copy leaves a stage file, never a cut file under the final name a rerun keeps.
#   which leaf may be replaced is the caller's rule; this step writes, and guards
grove_backup_lay_path() {
  local src="$1" dst="$2" rel="$3" stage parent
  grove_backup_lay_path_crosses_a_link "$dst" "$rel" && return 3
  grove_backup_lay_dir_of parent "$dst/$rel"
  [[ -d "$parent" ]] || mkdir -p -- "$parent" || return 1
  stage="$parent/.grove-restore.stage.$$.$RANDOM"
  cp -a -- "$src/$rel" "$stage" || { rm -f -- "$stage"; return 1; }
  mv -fT -- "$stage" "$dst/$rel" || { rm -f -- "$stage"; return 1; }
  return 0
}

# 🛑 .what = the ONE step that writes a unit's git state into a git dir: <src root>/<src rel>
#   at <dst root>/<dst rel> — a file or a dir (rebase-merge, logs/refs)
# usage: grove_backup_lay_git_state <src root> <src rel> <dst root> <dst rel>
# rc: 0 laid · 1 a fault, with the prior entry still in place
# .why the copy is HELD before the prior entry goes: a copy that fails (an unreadable source,
#   a full disk) must leave the tree's own HEAD or index where it was, never a git dir with no
#   HEAD that git no longer reads while the line says it landed
grove_backup_lay_git_state() {
  local src="$1" srel="$2" dst="$3" drel="$4" stage aside="" parent
  LAY_WHY=""
  grove_backup_lay_path_crosses_a_link "$dst" "$drel" && return 1
  grove_backup_lay_dir_of parent "$dst/$drel"
  mkdir -p -- "$parent" || return 1
  stage="$parent/.grove-restore.stage.$$.$RANDOM"
  # cp's why rides in LAY_WHY, for the caller's line: raw stderr would break the tree a human reads.
  #   a fork per git-state entry, never per path, so a lay of many files pays it a few times only
  LAY_WHY="$(cp -a -- "$src/$srel" "$stage" 2>&1)" \
    || { LAY_WHY="${LAY_WHY##*: }"; grove_backup_scratch_clear "$stage" >/dev/null; return 1; }
  if [[ -d "$dst/$drel" && ! -L "$dst/$drel" ]]; then
    aside="$parent/.grove-restore.aside.$$.$RANDOM"
    mv -T -- "$dst/$drel" "$aside" || { grove_backup_scratch_clear "$stage" >/dev/null; return 1; }
  fi
  if ! mv -fT -- "$stage" "$dst/$drel"; then
    [[ -z "$aside" ]] || mv -T -- "$aside" "$dst/$drel"
    grove_backup_scratch_clear "$stage" >/dev/null
    return 1
  fi
  [[ -z "$aside" ]] || grove_backup_scratch_clear "$aside" || return 1
  return 0
}

# .what = does <rel> sit beneath any of the dirs that follow it?
grove_backup_lay_path_is_under_any() {
  local rel="$1" d
  shift
  for d in "$@"; do [[ "$rel" == "$d/"* ]] && return 0; done
  return 1
}

# .what = remove each dir above <rel> that a delete left empty, up to <root>
grove_backup_lay_dirs_prune_empty() {
  local root="$1" dir
  grove_backup_lay_dir_of dir "$2"
  while [[ "$dir" != . && "$dir" != / ]]; do
    rmdir -- "$root/$dir" 2>/dev/null || return 0
    grove_backup_lay_dir_of dir "$dir"
  done
}

# .what = the checkout: HEAD's files from git, then the subject's index, its own state,
#         its changed and untracked files, and its deletes
# usage: grove_backup_lay_tree_checkout <u> <worktree> <its git dir>
grove_backup_lay_tree_checkout() {
  local u="$1" wt="$2" gd="$3" co rel n=0
  local -a more=()
  co="$u/.grove-backup/checkout"

  # the staged copies, which no ref reaches — into the object store, before the index
  if [[ -d "$u/.grove-backup/staged" ]]; then
    ( cd "$u/.grove-backup/staged" && find . -type f -print0 ) \
      | while IFS= read -r -d '' rel; do
          grove_backup_lay_git "$wt" hash-object -w --no-filters "$u/.grove-backup/staged/${rel#./}" >/dev/null || exit 1
        done || { grove_backup_lay_say "💥 MalfunctionError: a staged copy could not be written to the object store"; return 1; }
  fi

  # HEAD's files, then the checkout state as the dead tree held it
  if [[ -n "$(grove_backup_lay_meta "$u" head_sha)" ]]; then
    grove_backup_lay_git "$wt" checkout -q -f "$(grove_backup_lay_meta "$u" head_sha)" 2>"$LAY_WORK/co.err" \
      || { grove_backup_lay_say "💥 MalfunctionError: HEAD could not be checked out: $(head -n 1 "$LAY_WORK/co.err")"; return 1; }
  fi
  # a frozen crew has each file a tool left in its git dir too. by the same rule that packed it, so a pack that
  #   was planted lays no config, no link, and no pointer to another dir there
  [[ "${LAY_GIT_MORE:-}" == yes ]] && mapfile -t more < <(grove_backup_frozen_git_rides "$co")
  for rel in "${GROVE_BACKUP_UNIT_GIT_STATE[@]}" "${more[@]}" logs/HEAD; do
    [[ -e "$co/$rel" ]] || continue
    grove_backup_lay_git_state "$co" "$rel" "$gd" "$rel" \
      || { grove_backup_lay_say "💥 MalfunctionError: the subject's $rel could not be laid into $gd${LAY_WHY:+ ($LAY_WHY)}; the tree stays marked laid in part"; return 1; }
    # a list of what git passes over, in this one worktree: git reads it by a key of its config
    [[ "$rel" == worktree.exclude ]] || continue
    grove_backup_lay_git "$wt" config extensions.worktreeConfig true && git config -f "$gd/config.worktree" core.excludesFile "$gd/worktree.exclude" \
      || { grove_backup_lay_say "💥 MalfunctionError: git could not be told of $gd/worktree.exclude; the tree stays marked laid in part"; return 1; }
  done
  grove_backup_lay_index_drop_uncarried "$wt" || return 1

  # the deletes FIRST, on HEAD's own checkout: a dead tree that swapped a tracked dir for a
  #   link holds a delete of each file under that dir, and its link lands only once the dir
  #   is gone. applied after the lay, a delete would reach through the new link
  while IFS= read -r rel; do
    [[ -n "$rel" ]] || continue
    grove_backup_lay_path_crosses_a_link "$wt" "$rel" && continue
    rm -f -- "$wt/$rel" || { grove_backup_lay_say "💥 MalfunctionError: $rel could not be deleted from the checkout; the tree stays marked laid in part"; return 1; }
    n=$((n + 1))
    grove_backup_lay_dirs_prune_empty "$wt" "$rel"
  done < <(jq -r '.deletes[]' "$u/.grove-backup/meta.json")

  # no file lays through a link HEAD's checkout put down: tar would follow it out of the tree
  while IFS= read -r -d '' rel; do
    grove_backup_lay_path_crosses_a_link "$wt" "${rel#./}" \
      && { grove_backup_lay_say "💥 MalfunctionError: ${rel#./} would lay through a link in this checkout; naught more of the subject is laid"; return 1; }
  done < <(cd "$u" && find . -mindepth 1 -path ./.grove-backup -prune -o -print0)

  # the subject's own files — every one differs from HEAD, is untracked, or is ignored and kept
  tar -C "$u" --exclude=./.grove-backup -cf - . | tar -C "$wt" -xf - \
    || { grove_backup_lay_say "💥 MalfunctionError: the subject's files could not be laid at $wt"; return 1; }

  # the laid tree, defused again: HEAD's checkout put down files no unpacked unit held
  grove_backup_lay_unit_defuse "$wt" "$wt/.git" || return 1

  RESTORED_FILES="$( (cd "$u" && find . -path ./.grove-backup -prune -o \( -type f -o -type l \) -print) | wc -l | tr -d ' ')"
  RESTORED_DELETES="$n"
  grove_backup_lay_report_cuts "$u"
  return 0
}

######################################################################
# .what = a unit's files into a PRESENT clone, where that lays over naught of its own
#
# .the rule, per path
#   - on another HEAD, a change has no base: only a path absent AND untracked here
#     lands (a transcript, a new file); each edit and delete is held, and counted
#   - a path absent here, or tracked and equal to this HEAD → the subject's copy lands
#   - a path this clone changed, or holds untracked → kept as it stands, and named
#   - a delete lands only where this clone's copy still equals HEAD
#   - the index is this clone's own; a staged copy is named, never staged here
######################################################################
# .what = does an unpacked tree unit hold aught to lay: a file of its own, a delete, or a staged copy?
grove_backup_lay_unit_has_layable_content() {
  local u="$1"
  [[ -n "$( (cd "$u" && find . -path ./.grove-backup -prune -o \( -type f -o -type l \) -print -quit) )" ]] && return 0
  [[ "$(jq '(.deletes | length) + (.staged | length)' "$u/.grove-backup/meta.json")" -gt 0 ]]
}

# .what = is <rel> tracked in the live clone and unchanged from its HEAD? only then may a unit's copy replace it
grove_backup_lay_path_is_clean_at_head() {
  local live="$1" rel="$2"
  grove_backup_lay_git "$live" ls-files --error-unmatch -- "$rel" >/dev/null 2>&1 && grove_backup_lay_git "$live" diff --quiet HEAD -- "$rel"
}

# .what = is <rel> absent from the live clone and untracked at its HEAD? then a lay clobbers naught
grove_backup_lay_path_is_absent_and_untracked() {
  local live="$1" rel="$2"
  [[ ! -e "$live/$rel" && ! -L "$live/$rel" ]] && ! grove_backup_lay_git "$live" ls-files --error-unmatch -- "$rel" >/dev/null 2>&1
}

# usage: grove_backup_lay_tree_over <unit dir> <live clone> <the command that lays this unit aside>
grove_backup_lay_tree_over() {
  local u="$1" live="$2" aside="$3" rel laid=0 n i held=0 same_head rc
  local -a kept=() dirs_kept=()
  grove_backup_lay_unit_has_layable_content "$u" || return 0

  # on another HEAD, a change has no base here; a file absent and untracked here has none to need
  same_head=1
  [[ "$(grove_backup_lay_git "$live" rev-parse -q --verify HEAD)" == "$(grove_backup_lay_meta "$u" head_sha)" ]] || same_head=0

  # each path, as the rule above says
  while IFS= read -r -d '' rel; do
    rel="${rel#./}"
    # already the same bytes → naught to do, naught to name (a rerun lands here)
    [[ -f "$live/$rel" && ! -L "$live/$rel" ]] && cmp -s "$u/$rel" "$live/$rel" && continue
    # a path whose place here is a dir, or that passes through a link here, lays over
    #   naught: the clone's own dir is never removed, and no write lands through a link
    if [[ -d "$live/$rel" && ! -L "$live/$rel" ]]; then
      dirs_kept+=("$rel")
      [[ -L "$u/$rel" ]] && kept+=("$rel (kept: a dir here, the dead tree held a link)")
      [[ ! -L "$u/$rel" ]] && kept+=("$rel (kept: a dir here, the dead tree held a file)")
      continue
    fi
    grove_backup_lay_path_crosses_a_link "$live" "$rel" && { kept+=("$rel (kept: its dir here is a link)"); continue; }
    if [[ "$same_head" -eq 0 ]] && ! grove_backup_lay_path_is_absent_and_untracked "$live" "$rel"; then held=$((held + 1)); continue; fi
    if [[ ( -e "$live/$rel" || -L "$live/$rel" ) ]] && ! grove_backup_lay_path_is_clean_at_head "$live" "$rel"; then kept+=("$rel (kept: this clone changed it)"); continue; fi
    grove_backup_lay_path "$u" "$live" "$rel"; rc=$?
    [[ "$rc" -eq 3 ]] && { kept+=("$rel (kept: its dir here is a link)"); continue; }
    [[ "$rc" -eq 0 ]] || { grove_backup_lay_say "💥 MalfunctionError: could not lay $live/$rel"; return 1; }
    laid=$((laid + 1))
  done < <(cd "$u" && find . -path ./.grove-backup -prune -o \( -type f -o -type l \) -print0 | sort -z)
  n=0
  while IFS= read -r rel; do
    [[ -n "$rel" ]] || continue
    [[ "$same_head" -eq 0 ]] && { held=$((held + 1)); continue; }
    grove_backup_lay_path_crosses_a_link "$live" "$rel" && continue
    # a delete under a dir kept above is the other half of that swap: the dir stays whole
    grove_backup_lay_path_is_under_any "$rel" "${dirs_kept[@]}" && continue
    if [[ -e "$live/$rel" ]] && grove_backup_lay_path_is_clean_at_head "$live" "$rel"; then rm -f -- "$live/$rel" && n=$((n + 1)); continue; fi
    [[ -e "$live/$rel" ]] && kept+=("$rel (a delete) (kept: this clone changed it)")
  done < <(jq -r '.deletes[]' "$u/.grove-backup/meta.json")

  # `+` says a file landed; with none laid and none deleted the clone stays as it was, so `=`
  local mark="+"; [[ $((laid + n)) -eq 0 ]] && mark="="
  grove_backup_lay_say "$mark $(grove_backup_plural "$laid" file) of the dead checkout laid · $(grove_backup_plural "$n" delete) applied"
  [[ "$held" -gt 0 ]] \
    && grove_backup_lay_say "   ├─ $held held: the dead checkout sat on another HEAD, so its edits and deletes have no base here"
  for i in "${!kept[@]}"; do
    [[ "$i" -ge 8 ]] && { grove_backup_lay_say "   ├─ … and $(( ${#kept[@]} - 8 )) more, each kept as this clone has it"; break; }
    grove_backup_lay_say "   ├─ = ${kept[$i]}"
  done
  [[ "$(jq '.staged | length' "$u/.grove-backup/meta.json")" -gt 0 ]] \
    && grove_backup_lay_say "   ├─ its staged copies are not staged here; this clone's index is its own"
  grove_backup_lay_say "   └─ to read the dead checkout whole, lay it aside: $aside"
  grove_backup_lay_report_cuts "$u"
}

# .what = one summary line for a tree that landed
grove_backup_lay_tree_report() {
  local u="$1" wt="$2" head ahead pit
  head="$(grove_backup_lay_git "$wt" symbolic-ref -q --short HEAD 2>/dev/null)"
  [[ -n "$head" ]] || head="detached at $(grove_backup_lay_git "$wt" rev-parse --short=8 HEAD 2>/dev/null)"
  ahead="$(grove_backup_lay_git "$wt" rev-list --count '@{u}..HEAD' 2>/dev/null)"
  pit="$(grove_backup_lay_meta "$u" point_in_time)"
  [[ -n "$ahead" ]] && grove_backup_lay_say "   ├─ HEAD $head · $(grove_backup_plural "$ahead" commit) not on its upstream" \
                    || grove_backup_lay_say "   ├─ HEAD $head"
  [[ "$pit" == false ]] && grove_backup_lay_say "   ├─ ⚠️ it moved through each pack of its last pass; files may span a few seconds"
  grove_backup_lay_say "   └─ $(grove_backup_plural "${RESTORED_FILES:-0}" file) laid · $(grove_backup_plural "${RESTORED_DELETES:-0}" delete) applied"
}

######################################################################
# the lay sentinel — a tree laid at an absent target is whole, or it is laid again
#
# .why a lay is many git acts (clone, index, refs, checkout). a cut between any two
#   — ENOSPC, ctrl-c, a stalled origin — leaves a target that LOOKS present: a rerun
#   would graft into a clone with no checkout, or keep a worktree with no files, and
#   call either landed. so `<target>.grove-restore.unfinished` is written before the
#   first act and removed after the last; a rerun that finds it wipes the target
#   and lays it again. only this skill writes the sentinel, so only its own half-lay
#   is ever wiped
######################################################################
grove_backup_lay_unfinished_path()  { printf '%s%s\n' "$1" "$GROVE_BACKUP_RESTORE_UNFINISHED_SUFFIX"; }
# the mark carries a nonce, so a twin inside a target matches this one restore and no other
grove_backup_lay_unfinished_set() {
  mkdir -p "$(dirname "$1")" \
    && printf '%s %s\n' "$2" "$(od -An -N8 -tx8 /dev/urandom | tr -d ' ')" >"$(grove_backup_lay_unfinished_path "$1")"
}
# .what = the twin, inside <target>'s git dir, once that dir exists (a worktree's link)
grove_backup_lay_unfinished_mark_inside() {
  local beside inner
  beside="$(grove_backup_lay_unfinished_path "$1")"
  [[ -f "$beside" ]] || return 0
  inner="$(grove_backup_restore_inner_mark_path "$1")" && cp -- "$beside" "$inner"
}
# .what = a git template that lays the twin at git's first act, for a clone or an init
#   at <target>; prints the template dir
grove_backup_lay_unfinished_template() {
  local tpl
  tpl="$(mktemp -d "$LAY_WORK/template.XXXXXX")" || return 1
  [[ -f "$(grove_backup_lay_unfinished_path "$1")" ]] && cp -- "$(grove_backup_lay_unfinished_path "$1")" "$tpl/$GROVE_BACKUP_RESTORE_UNFINISHED_MARK"
  printf '%s\n' "$tpl"
}
grove_backup_lay_unfinished_clear() {
  local inner
  inner="$(grove_backup_restore_inner_mark_path "$1" 2>/dev/null)" && rm -f -- "$inner"
  rm -f -- "$(grove_backup_lay_unfinished_path "$1")"
}

# .what = wipe a target a prior restore left half-laid; rc 0 = naught to wipe, or wiped
# 🛑 .why only a target that holds the twin of the mark beside it is wiped: a mark whose
#   target is gone, or replaced by a clone a human made, is cleared, and that tree is kept
# usage: grove_backup_lay_unfinished_wipe <target> [<live clone it links into>]
grove_backup_lay_unfinished_wipe() {
  local target="$1" live="${2:-}"
  if grove_backup_restore_mark_is_stale "$target"; then
    rm -f -- "$(grove_backup_lay_unfinished_path "$target")"
    grove_backup_lay_say "⚠️ a cut restore's mark sat beside $target, which that restore did not lay; the mark is cleared, and $target is kept as it stands"
    return 0
  fi
  grove_backup_restore_is_unfinished "$target" || return 0
  # git locks a worktree while it adds one, and prunes none that is locked
  [[ -n "$live" && -d "$live/.git" ]] && grove_backup_lay_git "$live" worktree unlock "$target" >/dev/null 2>&1
  [[ -n "$live" && -d "$live/.git" ]] && grove_backup_lay_git "$live" worktree remove --force "$target" >/dev/null 2>&1
  rm -rf -- "$target" || { grove_backup_lay_say "💥 MalfunctionError: could not wipe the half-laid $target"; return 1; }
  [[ -n "$live" && -d "$live/.git" ]] && grove_backup_lay_git "$live" worktree prune
  grove_backup_lay_unfinished_clear "$target"
  grove_backup_lay_say "↻ a prior restore was cut as it laid $target; laid again from the start"
}

######################################################################
# one unit, by kind
######################################################################

# .what = a clone — whole at an absent target; grafted into a present one
grove_backup_lay_clone() {
  local unit="$1" key="$2" class="$3" target u sha ref rc org repo
  org="$(grove_backup_unit_field "$unit" org)"
  repo="$(grove_backup_unit_field "$unit" repo)"
  target="${LAY_INTO:-$HOME/git/$org/$repo}"
  grove_backup_lay_unfinished_wipe "$target" || return 1

  if [[ -n "$LAY_INTO" && -e "$target" ]]; then
    grove_backup_lay_say "✋ ConstraintError: $target is present; --into lays a subject only where naught is"
    grove_backup_lay_say "   └─ name a dir that is not there yet: --into $target.2"
    return "$UNIT_REFUSED"
  fi
  if [[ -e "$target" && ! -d "$target/.git" ]]; then
    grove_backup_lay_say "✋ ConstraintError: $target is present and is no clone; it is left as it stands"
    grove_backup_lay_say "   └─ lay the subject aside instead: --into <dir>"
    return "$UNIT_REFUSED"
  fi

  grove_backup_lay_unit_open "$key" "$class" tree; rc=$?
  [[ "$rc" -eq 0 ]] || return "$rc"
  u="$UNIT_DIR"

  # present — a graft of refs, never a file touched
  if [[ -e "$target" ]]; then
    grove_backup_lay_say "⇄ graft into $target (each file it changed is kept)"
    grove_backup_lay_tree_objects "$u" "$target" || return 1
    while read -r sha ref; do
      [[ "$ref" == refs/heads/* ]] || continue
      grove_backup_lay_graft_ref "$target" "$LAY_FROM" "$(grove_backup_lay_branch_of_ref "$ref")" "$sha" "" branch || return 1
    done <"$u/.grove-backup/refs.txt"
    grove_backup_lay_tree_stash "$u" "$target" "$target/.git" || return 1
    grove_backup_lay_tree_over "$u" "$target" "rhx git.tree.backup.restore --from $LAY_FROM --of $org/$repo --tree $repo --into <dir>" || return 1
    return "$UNIT_LANDED"
  fi

  # absent — origin, plus the unit; unfinished until its last act lands
  grove_backup_lay_unfinished_set "$target" "$key" || { grove_backup_lay_say "💥 MalfunctionError: could not mark $target as laid in part"; return 1; }
  grove_backup_lay_tree_base "$u" "$target" || return 1
  grove_backup_lay_tree_objects "$u" "$target" || return 1
  while read -r sha ref; do
    [[ "$ref" == refs/heads/* || "$ref" == refs/tags/* ]] || continue
    grove_backup_lay_git "$target" update-ref "$ref" "$sha" || { grove_backup_lay_say "💥 MalfunctionError: could not set $ref here"; return 1; }
  done <"$u/.grove-backup/refs.txt"
  if [[ -d "$u/.grove-backup/checkout/logs/refs" ]]; then
    grove_backup_lay_git_state "$u/.grove-backup/checkout" logs/refs "$target/.git" logs/refs \
      || { grove_backup_lay_say "💥 MalfunctionError: the reflogs could not be laid into $target/.git"; return 1; }
  fi
  grove_backup_lay_tree_repo_state "$u" "$target" "$target/.git" || return 1
  grove_backup_lay_tree_stash "$u" "$target" "$target/.git" || return 1
  grove_backup_lay_tree_checkout "$u" "$target" "$target/.git" || return 1
  grove_backup_lay_unfinished_clear "$target"
  [[ -n "$(grove_backup_lay_meta "$u" origin)" ]] && grove_backup_lay_say "+ laid at $target, from origin and its own snapshot" \
                                 || grove_backup_lay_say "+ laid at $target, whole from its own snapshot (it has no origin)"
  grove_backup_lay_tree_report "$u" "$target"
  return 0
}

# .what = link the worktree dir into its live clone, on its branch — grafted, so a
#   diverged live branch is never moved — or detached at its HEAD when it had no branch
grove_backup_lay_worktree_link() {
  local u="$1" live="$2" cd="$3" target="$4" head_branch="$5" head_sha="$6" branch have name
  local -A logged=()

  # detached — no branch to graft; the tree sits at its own HEAD
  if [[ -z "$head_branch" ]]; then
    grove_backup_lay_git "$live" worktree add -q --no-checkout --detach -- "$target" "$head_sha" 2>"$LAY_WORK/wt.err" \
      || { grove_backup_lay_say "💥 MalfunctionError: git worktree add refused $target: $(head -n 1 "$LAY_WORK/wt.err")"; return 1; }
    grove_backup_lay_unfinished_mark_inside "$target" || { grove_backup_lay_say "💥 MalfunctionError: could not mark $target as laid in part"; return 1; }
    return 0
  fi

  # a rethaw never picks another name: its clones would commit to a branch they never had
  if [[ "${LAY_LEAVE:-}" == yes ]]; then
    have="$(grove_backup_lay_git "$live" rev-parse -q --verify "refs/heads/$head_branch")"
    [[ -z "$have" || "$have" == "$head_sha" ]] || { grove_backup_lay_say "✋ ConstraintError: its branch $head_branch is at ${have:0:12} here, and was at ${head_sha:0:12}"; return "$UNIT_REFUSED"; }
    have="$(grove_backup_lay_live_checkout_of "$live" "$head_branch" | head -n 1)"
    [[ -z "$have" ]] || { grove_backup_lay_say "✋ ConstraintError: its branch $head_branch is checked out in another tree: $have"; return "$UNIT_REFUSED"; }
  fi

  # git begins a log of one line for each branch it makes; one with more was here before, and is the human's.
  #   one line alone may be a cut lay's own, and it tells no more than where the branch began
  for name in "$head_branch" "$LAY_FROM/$head_branch"; do [[ -e "$cd/logs/refs/heads/$name" && "$(wc -l <"$cd/logs/refs/heads/$name")" -gt 1 ]] && logged[$name]=1; done
  grove_backup_lay_graft_ref "$live" "$LAY_FROM" "$head_branch" "$head_sha" "" branch || return 1
  branch="$GRAFT_NAME"
  # the worktree takes a branch that sits at its own HEAD and is checked out nowhere else
  if ! grove_backup_lay_branch_is_free_at "$live" "$branch" "$head_sha"; then
    # name the one cause that holds: a branch already equal is busy, never different
    local busy_why="differs from this tree's HEAD"
    [[ "$(grove_backup_lay_git "$live" rev-parse -q --verify "refs/heads/$branch")" == "$head_sha" ]] \
      && busy_why="is checked out in another worktree"
    branch="$LAY_FROM/$head_branch"
    grove_backup_lay_land_aside "$live" "$branch" "$head_sha" \
      || { grove_backup_lay_say "💥 MalfunctionError: neither $head_branch nor $branch is free to check out here"; return 1; }
    grove_backup_lay_say "⇄ the live $head_branch $busy_why; this worktree takes $branch"
  fi
  grove_backup_lay_git "$live" worktree add -q --no-checkout -- "$target" "$branch" 2>"$LAY_WORK/wt.err" \
    || { grove_backup_lay_say "💥 MalfunctionError: git worktree add refused $target: $(head -n 1 "$LAY_WORK/wt.err")"; return 1; }
  grove_backup_lay_unfinished_mark_inside "$target" || { grove_backup_lay_say "💥 MalfunctionError: could not mark $target as laid in part"; return 1; }
  if [[ -f "$u/.grove-backup/checkout/HEAD" ]]; then
    printf 'ref: refs/heads/%s\n' "$branch" >"$u/.grove-backup/checkout/HEAD" \
      || { grove_backup_lay_say "💥 MalfunctionError: the subject's HEAD could not be pointed at $branch"; return 1; }
  fi
  if [[ -f "$u/.grove-backup/checkout/logs/refs/heads/$head_branch" && -z "${logged[$branch]:-}" ]]; then
    grove_backup_lay_git_state "$u/.grove-backup/checkout" "logs/refs/heads/$head_branch" "$cd" "logs/refs/heads/$branch" \
      || { grove_backup_lay_say "💥 MalfunctionError: the reflog of $branch could not be laid"; return 1; }
  fi
  return 0
}

# .what = the clone a worktree links into: the one here, or one laid from origin where this box has none
# usage: grove_backup_lay_clone_base <unit dir> <clone path> <the tree's unit> <its key>
#   sets LAY_CLONE_MODE: present · fresh
# 🛑 .why under the clone's own lock: two trees of one repo may come back at the same moment, and the second
#   would find the first's half-laid clone, read it as one a dead restore left, and wipe it. so the ask
#   whether it is here, the wipe, and the lay are one act. a clone that is here whole needs no lock: the
#   marks beside it are read first, and a lay under way has set its own before the dir is made
grove_backup_lay_clone_base() {
  local u="$1" live="$2" unit="$3" key="$4" clone rc lock
  LAY_CLONE_MODE=present
  [[ -d "$live/.git" && ! -e "$(grove_backup_lay_unfinished_path "$live")" ]] && return 0

  clone="$(grove_backup_unit_clone "$unit")"
  grove_backup_crew_lock_set "$clone" "the lay of $(basename -- "$live")" "$GROVE_BACKUP_CREW_LOCK_WAIT_SECS"
  case $? in
    1) grove_backup_lay_say "✋ ConstraintError: its clone $live is under another act: $GROVE_BACKUP_CREW_LOCK_WHO"
       grove_backup_lay_say "   └─ let that act end, then run this again"
       return "$UNIT_REFUSED" ;;
    2) grove_backup_lay_say "💥 MalfunctionError: its clone $live · $GROVE_BACKUP_CREW_LOCK_WHY"; return 1 ;;
  esac
  lock="$GROVE_BACKUP_CREW_LOCK_FD"
  grove_backup_lay_clone_base_locked "$u" "$live" "$key"
  rc=$?
  grove_backup_crew_lock_del "$lock"
  return "$rc"
}

# .what = the same, once the clone's lock is ours: asked again, since another act may have just laid it
grove_backup_lay_clone_base_locked() { # <unit dir> <clone path> <key>
  local u="$1" live="$2" key="$3"
  grove_backup_lay_unfinished_wipe "$live" || return 1
  [[ -d "$live/.git" ]] && return 0
  if [[ -e "$live" ]]; then
    grove_backup_lay_say "✋ ConstraintError: $live is present and is no clone; its worktree cannot link into it"
    return "$UNIT_REFUSED"
  fi
  LAY_CLONE_MODE=fresh
  grove_backup_lay_unfinished_set "$live" "$key" || { grove_backup_lay_say "💥 MalfunctionError: could not mark $live as laid in part"; return 1; }
  grove_backup_lay_tree_base "$u" "$live" || return 1
  if [[ -n "$(grove_backup_lay_meta "$u" origin)" ]]; then
    grove_backup_lay_git "$live" checkout -q 2>"$LAY_WORK/live.err" \
      || { grove_backup_lay_say "💥 MalfunctionError: its clone $live could not check out origin's HEAD: $(head -n 1 "$LAY_WORK/live.err")"; return 1; }
  fi
  grove_backup_lay_unfinished_clear "$live"
  grove_backup_lay_say "+ its clone $live, from origin"
}

# .what = a worktree — linked into its clone, which comes from origin if absent
grove_backup_lay_worktree() {
  local unit="$1" key="$2" class="$3" org repo tree target live u rc head_ref head_sha head_branch branch gd cd live_mode
  org="$(grove_backup_unit_field "$unit" org)"
  repo="$(grove_backup_unit_field "$unit" repo)"
  tree="$(grove_backup_unit_field "$unit" tree)"
  live="$HOME/git/$org/$repo"
  target="${LAY_INTO:-$HOME/git/$org/_worktrees/$tree}"
  grove_backup_lay_unfinished_wipe "$target" "$live" || return 1

  # the tombstone of a frozen crew is no tree: it gives way to one, right before the dir is made
  if grove_backup_frozen_path_is_taken "$target" || [[ -n "$LAY_INTO" && -e "$target" ]]; then
    [[ "$LAY_ALL" -eq 1 ]] && { grove_backup_lay_say "= already here; kept as it stands"; return "$UNIT_KEPT"; }
    grove_backup_lay_say "✋ ConstraintError: $target is present; a restore never lays over it"
    grove_backup_lay_say "   └─ lay it aside instead: rhx git.tree.backup.restore --from $LAY_FROM --of $org/$repo --tree $tree --into <dir>"
    return "$UNIT_REFUSED"
  fi

  grove_backup_lay_unit_open "$key" "$class" tree; rc=$?
  [[ "$rc" -eq 0 ]] || return "$rc"
  u="$UNIT_DIR"
  head_ref="$(grove_backup_lay_meta "$u" head_ref)"
  head_sha="$(grove_backup_lay_meta "$u" head_sha)"
  head_branch="$(grove_backup_lay_branch_of_ref "$head_ref")"

  # --into: the worktree lands as a clone of its own, whole
  if [[ -n "$LAY_INTO" ]]; then
    grove_backup_lay_unfinished_set "$target" "$key" || { grove_backup_lay_say "💥 MalfunctionError: could not mark $target as laid in part"; return 1; }
    grove_backup_lay_tree_base "$u" "$target" || return 1
    grove_backup_lay_tree_objects "$u" "$target" || return 1
    if [[ -n "$head_ref" && -n "$head_sha" ]]; then
      grove_backup_lay_git "$target" update-ref "$head_ref" "$head_sha" || { grove_backup_lay_say "💥 MalfunctionError: could not set $head_ref here"; return 1; }
      # the branch's own log goes over the one line git just began
      if [[ -f "$u/.grove-backup/checkout/logs/$head_ref" ]]; then
        grove_backup_lay_git_state "$u/.grove-backup/checkout" "logs/$head_ref" "$target/.git" "logs/$head_ref" \
          || { grove_backup_lay_say "💥 MalfunctionError: the reflog of $head_branch could not be laid"; return 1; }
      fi
    fi
    grove_backup_lay_tree_repo_state "$u" "$target" "$target/.git" || return 1
    grove_backup_lay_tree_stash "$u" "$target" "$target/.git" || return 1
    grove_backup_lay_tree_checkout "$u" "$target" "$target/.git" || return 1
    grove_backup_lay_unfinished_clear "$target"
    grove_backup_lay_say "+ laid aside at $target, a clone of its own"
    grove_backup_lay_tree_report "$u" "$target"
    return 0
  fi

  # the clone it links into — from origin, when this box has none. a clone already here is
  #   the human's own: its config and exclude are kept, and only an absent key is added
  grove_backup_lay_clone_base "$u" "$live" "$unit" "$key" || return
  live_mode="$LAY_CLONE_MODE"
  [[ "$live_mode" == present && "${LAY_LEAVE:-}" == yes ]] && live_mode=leave
  cd="$live/.git"
  grove_backup_lay_tree_objects "$u" "$live" || return 1
  grove_backup_lay_tree_repo_state "$u" "$live" "$cd" "$live_mode" "$head_branch" || return 1
  [[ "$live_mode" == leave ]] || grove_backup_lay_tree_stash "$u" "$live" "$cd" || return 1

  grove_backup_frozen_tombstone_is "$target" && rm -f -- "$target"
  grove_backup_lay_unfinished_set "$target" "$key" || { grove_backup_lay_say "💥 MalfunctionError: could not mark $target as laid in part"; return 1; }
  grove_backup_lay_worktree_link "$u" "$live" "$cd" "$target" "$head_branch" "$head_sha"
  rc=$?
  # one never begun leaves no mark: the mark says a dir is there to wipe
  [[ "$rc" -eq 0 || -e "$target" ]] || grove_backup_lay_unfinished_clear "$target"
  [[ "$rc" -eq 0 ]] || return "$rc"
  gd="$(grove_backup_lay_git "$target" rev-parse --absolute-git-dir)"
  grove_backup_lay_tree_checkout "$u" "$target" "$gd" || return 1
  [[ "${LAY_KEEP_MARK:-}" == yes ]] || grove_backup_lay_unfinished_clear "$target"
  grove_backup_lay_say "+ laid at $target, linked into $live"
  grove_backup_lay_tree_report "$u" "$target"
  return 0
}

######################################################################
# .what = can a new worktree in <clone> check out <branch> at <sha>?
#   it must be named, sit at that sha, and be checked out in no other worktree
######################################################################
grove_backup_lay_branch_is_free_at() {
  local live="$1" branch="$2" sha="$3"
  [[ -n "$branch" ]] || return 1
  [[ "$(grove_backup_lay_git "$live" rev-parse -q --verify "refs/heads/$branch")" == "$sha" ]] || return 1
  [[ -z "$(grove_backup_lay_live_checkout_of "$live" "$branch")" ]]
}

# .what = the group a laid path is counted under: its first dir as `<dir>/…`, or itself
# usage: grove_backup_lay_top_group <var> <rel> — set into <var>, so a lay of ~40k files forks none
grove_backup_lay_top_group() {
  local _rel="$2" _top="${2%%/*}"
  [[ "$_top" == "$_rel" ]] && { printf -v "$1" '%s' "$_rel"; return 0; }
  printf -v "$1" '%s/…' "$_top"
}

# .what = where a clone or a worktree sits on this box: the path grove_backup_lay_clone and
#   grove_backup_lay_worktree lay it at, with no `--into`
grove_backup_lay_tree_target() {
  local unit="$1" org repo
  org="$(grove_backup_unit_field "$unit" org)"
  repo="$(grove_backup_unit_field "$unit" repo)"
  [[ "$(grove_backup_unit_kind "$unit")" == clone ]] && { printf '%s/git/%s/%s' "$HOME" "$org" "$repo"; return 0; }
  printf '%s/git/%s/_worktrees/%s' "$HOME" "$org" "$(grove_backup_unit_field "$unit" tree)"
}

######################################################################
# .what = where a unit of plain files lands on this box
#   home      ~/<dir>
#   orphan    ~/git/<org>/_worktrees/<dir>   (where it sat)
#   setaside  ~/git/<org>/_setaside/<repo>/<name>
#   conversation  <its tree>/.agent/.actors
#
# .why a set-aside lands OUTSIDE its clone's `.git`: on a fresh box the clone may
#   be absent, and a `<repo>/.git/` made just to hold it would read as a clone
######################################################################
grove_backup_lay_files_target() {
  local unit="$1" org
  org="$(grove_backup_unit_field "$unit" org)"
  case "$(grove_backup_unit_kind "$unit")" in
    conversation) printf '%s/%s' "$(grove_backup_lay_tree_target "${unit%/actors}")" "$GROVE_BACKUP_CONVERSATION_DIR_REL" ;;
    home)     printf '%s/%s' "$HOME" "$(grove_backup_unit_field "$unit" home)" ;;
    orphan)   printf '%s/git/%s/_worktrees/%s' "$HOME" "$org" "$(grove_backup_unit_field "$unit" orphan)" ;;
    setaside) printf '%s/git/%s/_setaside/%s/%s' "$HOME" "$org" "$(grove_backup_unit_field "$unit" repo)" \
                "$(grove_backup_unit_field "$unit" setaside)" ;;
  esac
}

######################################################################
# .what = lay a unit of plain files (a home dir, an orphan, a set-aside, a tree's conversation): each
#   absent file lands, each present one is kept, and none lays through a link (grove_backup_lay_path)
# .why the scope excludes and each name of a credential's shape are skipped and named on the way
#   in, by the ONE list the pack cuts by: a planted unit's `.credentials.json` would land where none
#   sits before a login, and the first brain to start would send its prompts to that account
######################################################################
grove_backup_lay_files() {
  local unit="$1" key="$2" class="$3" hd target src rel top laid=0 keyrack=0 i rc ex
  local -a kept=() scoped=() scoped_hit=()
  local -A groups=()
  hd="$(grove_backup_unit_field "$unit" home)"
  target="$(grove_backup_lay_files_target "$unit")"
  # laid aside, a conversation keeps its place inside its tree
  [[ -n "$LAY_INTO" ]] && target="$LAY_INTO"
  if [[ "$(grove_backup_unit_kind "$unit")" == conversation ]]; then
    [[ -n "$LAY_INTO" ]] && target="$LAY_INTO/$GROVE_BACKUP_CONVERSATION_DIR_REL"
    # its dir may be a link a commit of the tree put down: a lay would land outside the tree. no pass
    #   packs a conversation from behind a link, so a true one never meets this
    if grove_backup_lay_path_crosses_a_link "${target%/"$GROVE_BACKUP_CONVERSATION_DIR_REL"}" "$GROVE_BACKUP_CONVERSATION_DIR_REL/."; then
      grove_backup_lay_say "✋ ConstraintError: $GROVE_BACKUP_CONVERSATION_DIR_REL is a link in this tree, so its conversation would lay outside the tree; naught of it is laid"
      grove_backup_lay_say "   └─ move that link aside, then rerun"
      return "$UNIT_REFUSED"
    fi
  fi
  mapfile -t scoped < <(grove_backup_scope_excludes_in "$HOME" "$(grove_backup_lay_files_target "$unit")")

  grove_backup_lay_unit_open "$key" "$class" files; rc=$?
  [[ "$rc" -eq 0 ]] || return "$rc"
  src="$UNIT_DIR"

  while IFS= read -r -d '' rel; do
    rel="${rel#./}"
    # the subject's own manifest, never a file of the home
    [[ "$rel" == .grove-backup/* ]] && continue
    if [[ "$hd" == .rhachet && "$rel" == keyrack/* ]]; then keyrack=1; continue; fi
    for ex in "${scoped[@]}"; do [[ "$rel" == "$ex" || "$rel" == "$ex"/* ]] && { scoped_hit+=("$rel"); continue 2; }; done
    grove_backup_name_is_secret_shaped "$rel" && { scoped_hit+=("$rel"); continue; }
    if [[ -e "$target/$rel" || -L "$target/$rel" ]]; then kept+=("$rel (kept: this box's copy)"); continue; fi
    grove_backup_lay_path "$src" "$target" "$rel"; rc=$?
    [[ "$rc" -eq 3 ]] && { kept+=("$rel (kept: its dir here is a link)"); continue; }
    [[ "$rc" -eq 0 ]] || { grove_backup_lay_say "💥 MalfunctionError: could not lay $target/$rel"; return 1; }
    laid=$((laid + 1))
    grove_backup_lay_top_group top "$rel"
    groups[$top]=$(( ${groups[$top]:-0} + 1 ))
  done < <(cd "$src" && find . -mindepth 1 \( -type f -o -type l \) -print0 | sort -z)

  [[ "$laid" -gt 0 ]] && grove_backup_lay_say "into $target"
  for top in $(printf '%s\n' "${!groups[@]}" | sort); do
    # a lone file names itself; a dir group always carries its count, one file or many
    [[ "$top" != */… ]] && { grove_backup_lay_say "+ $top"; continue; }
    grove_backup_lay_say "+ $top ($(grove_backup_plural "${groups[$top]}" file))"
  done
  for i in "${!kept[@]}"; do
    [[ "$i" -ge 8 ]] && { grove_backup_lay_say "= … and $(( ${#kept[@]} - 8 )) more, each kept as this box has it"; break; }
    grove_backup_lay_say "= ${kept[$i]}"
  done
  for rel in "${scoped_hit[@]}"; do
    grove_backup_lay_say "🌙 $rel not laid: a backup never carries it, so this subject's copy is no backup's; place this box's own"
  done
  [[ "$laid" -eq 0 && "${#kept[@]}" -eq 0 ]] && grove_backup_lay_say "= the backup held no file to lay"
  grove_backup_lay_report_cuts "$src"

  [[ "$hd" == .claude ]] \
    && grove_backup_lay_say "🌙 the brain login never left $LAY_FROM; log in here: rhx brains.auth.set"
  # the line names no death: a rebuild may keep the dead grove's name, and a walk may restore
  #   a live grove's own backup aside, so only "the box that wrote it" holds in every case
  [[ "$keyrack" -eq 1 ]] \
    && grove_backup_lay_say "🌙 keyrack/ not laid: it is sealed to the host key of the box that wrote it; to place this grove's own, from the laptop: rhx git.grove.auth.keys.set $(grove_backup_lay_this_grove) --mode apply"
  # a resume that finds each file already here lays naught, and says so in the tally
  [[ "$laid" -eq 0 ]] && return "$UNIT_KEPT"
  return "$UNIT_LANDED"
}
