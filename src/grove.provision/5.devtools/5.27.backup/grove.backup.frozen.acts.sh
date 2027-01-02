#!/usr/bin/env bash
######################################################################
# .what = the acts on a frozen crew: ask what no pack carries, pack it and prove the pack, put it in the
#   bucket, and take what is left of it off the grove
#
# .why apart from grove.backup.frozen.sh: the pass and the restore read a frozen crew and never move one, so
#   neither loads this file. a verb does
#
# 🛑 the one order of a removal (blueprint, "prove, rename, look again, then delete")
#   pack → lay aside, and compare → `packed/` is whole → the dir is renamed to `gone/` → look again → delete
#   no copy goes before the next one was checked, so a run cut anywhere leaves a whole crew
#
# .why SOURCED, never run: it declares, and acts on naught until a verb asks. each act takes the crew's lock
#   as given: its caller has it
#
# each act: rc 0 · 1 = a fault · 2 = a constraint, and GROVE_BACKUP_FROZEN_WHY says what, GROVE_BACKUP_FROZEN_FIX
#   the way out, a line each
######################################################################

# .what = the secret shapes that can be fetched again: a login, an install, or keyrack gives each back
# .why a list of its own, never "all the pack cuts": a `*.tfstate` is cut by the same rule, and no login has it
GROVE_BACKUP_FROZEN_FETCHED_AGAIN=(.env '.env.*' .envrc '*.pem' '*.key' '*.p12' '*.pfx' .npmrc .pypirc .netrc .pgpass
                                   .git-credentials .dockercfg .credentials.json credentials 'id_rsa*' 'id_ed25519*' 'id_ecdsa*')
# .what = a shape above that is a hand's own work all the same: a template
GROVE_BACKUP_FROZEN_TEMPLATES=('*.example' '*.sample' '*.template')

# .what = stop an act: its exit, its cause, and each line of the way out, for the verb to say. a line that starts with
#   a tab is one of the line above it
grove_backup_frozen_stop() { # <rc> <what> [<fix>…]
  local rc="$1"
  GROVE_BACKUP_FROZEN_WHY="$2"
  shift 2
  GROVE_BACKUP_FROZEN_FIX=("$@")
  return "$rc"
}

# .what = what kind of token a file has in it, never the token: each prefix is its issuer's, or a key's own header
grove_backup_frozen_token_kind() { # <file>
  local kind
  kind="$(LC_ALL=C grep -aoE -m 1 -e "$GROVE_BACKUP_SECRET_CONTENT" -- "$1" 2>/dev/null \
    | sed -nE -e '1s/^-----BEGIN.*/a private key/p' -e '1s/^(gh[a-z]_|github_pat_).*/a github token/p' -e '1s/^AKIA.*/an aws key/p' -e '1s/^sk-ant-.*/an anthropic key/p' -e '1s/^xox.*/a slack token/p')"
  printf '%s' "${kind:-a token}"
}

# .what = is a packed file of a crew the one its record names? rc 1 = it is not, or cannot be read
grove_backup_frozen_half_fits() { # <dir of both files> <half> <record>
  [[ "$(sha256sum <"$1/$2.tar.gz" | cut -c1-64)" == "$(jq -r --arg h "$2" '.files[$h].sha256' "$3")" ]]
}

# .what = a packed file that is not the one its record names: no freeze puts it, and no rethaw lays it
# .why the way back is its daily copy, in three lines: the torn one is set aside whole, for no pass has its `.temp`
GROVE_BACKUP_FROZEN_TORN=0
grove_backup_frozen_half_stop() { # <dir of both files> <half> <unit> <grove>
  local tree
  tree="$(grove_backup_unit_field "$3" tree)"
  GROVE_BACKUP_FROZEN_TORN=1
  grove_backup_frozen_stop 1 "its packed $2 is not the file its record names: $1/$2.tar.gz" "naught was laid or deleted. its last daily copy is in the backup, less its .temp. to go on from that one:" \
    $'\t'"mkdir -p ~/aside && mv -T $(grove_backup_frozen_dir_of "$3") ~/aside/$tree.torn" \
    $'\t'"$(grove_backup_frozen_daily_line "$3" "$4")" \
    $'\t'"$GROVE_BACKUP_FROZEN_AT rhx git.tree.rethaw --name $tree --mode apply"
}

# .what = what goes ahead of a verb in a line to copy, so it runs from any dir
GROVE_BACKUP_FROZEN_AT="cd ~/git/more/dev-env-setup &&"
# .what = the line that lays a crew from its last daily copy
grove_backup_frozen_daily_line() { # <unit> <grove>
  printf '%s rhx git.tree.backup.restore --from %s --of %s/%s --tree %s' "$GROVE_BACKUP_FROZEN_AT" "$2" "$(grove_backup_unit_field "$1" org)" "$(grove_backup_unit_field "$1" repo)" "$(grove_backup_unit_field "$1" tree)"
}

# .what = a path as a line prints it: each odd byte as `?`, cut at 200
grove_backup_frozen_plain() { printf '%s' "${1:0:200}" | LC_ALL=C tr -c '\040-\176' '?'; }

# .what = a crew's dir under grove-freeze/, from its unit
grove_backup_frozen_dir_of() { grove_backup_frozen_dir "$(grove_backup_unit_field "$1" org)" "$(grove_backup_unit_field "$1" repo)" "$(grove_backup_unit_field "$1" tree)"; }

# .what = drop that dir where it is empty, and each empty one above it, as far as grove-freeze/ itself
grove_backup_frozen_dir_prune() { # <unit>
  local share
  share="$(grove_backup_seat_home)/.local/share"
  (cd "$share" 2>/dev/null && rmdir -p --ignore-fail-on-non-empty -- "$(grove_backup_frozen_dir_of "$1" | sed "s#^$share/##")" 2>/dev/null)
  return 0
}

######################################################################
# .what = run one step of the pack, or of the lay, by a frozen crew's rules
# usage: grove_backup_frozen_by_rules <crew path> <function> [<arg>…]
# .why three rules differ from a daily pack's. `.temp` rides: a crew's scratch is its own work until it is called
#   back. so does each file a tool left in its git dir (grove_backup_frozen_git_rides). `sessions/` stays out:
#   the record says what it says, and an old crash note that came back would seat a clone that was closed since
# .why by scope: a rule set here is seen by the step it calls, and by no other pack
######################################################################
grove_backup_frozen_by_rules() {
  local _path="$1" _step="$2" _home _dir
  local -a _dirs=() _scope=("${GROVE_BACKUP_SCOPE_EXCLUDE[@]}")
  shift 2
  for _dir in "${GROVE_BACKUP_REBUILT_DIRS[@]}"; do [[ "$_dir" == .temp ]] || _dirs+=("$_dir"); done
  _home="$(grove_backup_seat_home)"
  for _dir in "$_path/$GROVE_BACKUP_CONVERSATION_DIR_REL"/*/; do
    [[ -d "$_dir" && "$_path" == "$_home"/* ]] && _scope+=("~/${_dir#"$_home"/}brain/.claude/sessions")
  done
  local -a GROVE_BACKUP_REBUILT_DIRS=("${_dirs[@]}")
  local -a GROVE_BACKUP_SCOPE_EXCLUDE=("${_scope[@]}")
  local -a GROVE_BACKUP_UNIT_GIT_STATE_MORE=()
  mapfile -t GROVE_BACKUP_UNIT_GIT_STATE_MORE < <(grove_backup_frozen_git_rides "$(grove_backup_git "$_path" rev-parse --absolute-git-dir 2>/dev/null)")
  local LAY_GIT_MORE=yes
  "$_step" "$@"
}

######################################################################
# what refuses: all that no pack carries, asked before a clone ends
######################################################################

######################################################################
# .what = all of a crew that would be lost, and all that is let go
# usage: grove_backup_frozen_carries <path> <unit> <refusals out> <let go out>
#   refusals: a json list of { "what", "fix": [] }, the one that costs least to cure first
#   let go:   a line each, as a human reads it: `.env` · `.log, 38 files, 12.0 MB`
#   rc 0 · 1 = a read failed
######################################################################
grove_backup_frozen_carries() {
  local path="$1" unit="$2" out="$3" let_go="$4" tmp gd
  tmp="$(mktemp -d "$GROVE_BACKUP_RUN_TMP/carries.XXXXXX")" || { grove_backup_frozen_stop 1 "no scratch dir could be made under $GROVE_BACKUP_RUN_TMP"; return; }
  gd="$(grove_backup_git "$path" rev-parse --absolute-git-dir 2>/dev/null)" || { grove_backup_frozen_stop 1 "git does not read $path"; return; }
  : >"$tmp/refusals"
  : >"$let_go"
  grove_backup_frozen_carries_git "$path" "$gd" >>"$tmp/refusals"
  # a file this seat cannot read says naught to the reads after it, so that is asked ahead of them
  grove_backup_frozen_carries_reach "$path" "$unit" >"$tmp/reach"
  cat "$tmp/reach" >>"$tmp/refusals"
  if [[ ! -s "$tmp/reach" ]]; then
    grove_backup_frozen_by_rules "$path" grove_backup_frozen_carries_files "$path" "$tmp" "$let_go" >>"$tmp/refusals" \
      || { grove_backup_frozen_stop 1 "the files of $path could not be read"; return; }
  fi
  jq -Rn '[inputs | split("\t") | { what: .[0], fix: [.[1]] }]' <"$tmp/refusals" >"$out" || { grove_backup_frozen_stop 1 "what no pack carries could not be listed"; return; }
  grove_backup_scratch_clear "$tmp"
}

# .what = one refusal, as a line
grove_backup_frozen_refuse_line() { printf '%s\t%s\n' "$(grove_backup_frozen_plain "$1")" "$2"; }

# .what = an act of git in hand, and any entry of the git dir that can neither ride nor be made again
grove_backup_frozen_carries_git() { # <path> <git dir>
  local path="$1" gd="$2" entry name known rel rides
  rides=$'\n'"$(grove_backup_frozen_git_rides "$gd")"$'\n'
  local -A hands=([MERGE_HEAD]=merge [rebase-merge]=rebase [rebase-apply]=rebase [CHERRY_PICK_HEAD]=cherry-pick [REVERT_HEAD]=revert [BISECT_LOG]=bisect [sequencer]="cherry-pick or a revert")
  for name in MERGE_HEAD rebase-merge rebase-apply CHERRY_PICK_HEAD REVERT_HEAD BISECT_LOG sequencer; do
    [[ -e "$gd/$name" ]] && { grove_backup_frozen_refuse_line "a ${hands[$name]} is in hand" "finish it or abort it"; break; }
  done
  for entry in "$gd"/* "$gd"/.[!.]*; do
    [[ -e "$entry" || -L "$entry" ]] || continue
    name="${entry##*/}"
    for known in "${GROVE_BACKUP_UNIT_GIT_STATE[@]}" "${GROVE_BACKUP_FROZEN_GIT_LEFT[@]}"; do [[ "$name" == "$known" ]] && continue 2; done
    if [[ "$rides" == *$'\n'"$name"$'\n'* ]]; then
      known="$(LC_ALL=C grep -rlIE -m 1 -e "$GROVE_BACKUP_SECRET_CONTENT" -- "$entry" 2>/dev/null | head -n 1)"
      [[ -z "$known" ]] || grove_backup_frozen_refuse_line "no pack carries $known: $(grove_backup_frozen_token_kind "$known") is in it" "take the token out, or move the file out of there"
      continue
    fi
    [[ -d "$entry" && ! -L "$entry" && -z "$(find "$entry" ! -type d -print -quit 2>/dev/null)" ]] && continue
    grove_backup_frozen_refuse_line "no pack carries $entry: it is a link, or has one in it, or its name is odd" "read it, then move it out of there"
  done
  # a config of this one worktree: a list of what git passes over is laid again, and any other key is git's to run
  if [[ -e "$gd/config.worktree" ]] && ! grove_backup_frozen_config_is_plain "$gd"; then
    grove_backup_frozen_refuse_line "this one worktree has a git config of its own, and no pack carries it: $gd/config.worktree" "read it, then unset each key: git -C $path config --worktree --unset <key>"
  fi
  # a ref or a log of its own, past HEAD's: `refs/worktree/*`, a bisect's
  find "$gd/refs" "$gd/logs" -type f ! -path "$gd/logs/HEAD" -print 2>/dev/null | head -n 1 \
    | while IFS= read -r entry; do grove_backup_frozen_refuse_line "no pack carries $entry, a ref of this one worktree" "give its commit a branch, then delete it"; done
  grove_backup_git "$path" ls-files -z --stage 2>/dev/null | sed -z -n 's#^160000 [^\t]*\t\(.*\)$#\1#p' | while IFS= read -r -d '' rel; do
    [[ -e "$path/$rel/.git" ]] && grove_backup_frozen_refuse_line "a submodule sits in it: $rel" "git -C $path submodule deinit $(printf '%q' "$rel")"
  done
  return 0
}

# .what = does the config of this one worktree say no more than "pass over what my own list names"? rc 0 = yes
#   the list rides, and its lay sets that one key again (grove_backup_lay_tree_checkout)
grove_backup_frozen_config_is_plain() { # <git dir>
  local said
  [[ -f "$1/config.worktree" && ! -L "$1/config.worktree" ]] || return 1
  said="$(git config -f "$1/config.worktree" --list 2>/dev/null)"
  [[ -z "$said" || ( "$said" == "core.excludesfile=$1/worktree.exclude" && -f "$1/worktree.exclude" ) ]]
}

# .what = the files: those no pack carries and no one can fetch again, and those let go
grove_backup_frozen_carries_files() { # <path> <scratch> <let go>
  local path="$1" tmp="$2" let_go="$3" rel name n bytes
  local -a prune=()
  grove_backup_tree_rebuilt_paths "$path" >"$tmp/rebuilt"
  mapfile -d '' -t prune < <(printf '%s\0' -path ./.git; grove_backup_find_terms_of_rebuilt . "$tmp/rebuilt")
  (cd "$path" && find . -mindepth 1 \( "${prune[@]}" \) -prune -o -name .git \( -type f -o -type l \) -printf '%h\0' 2>/dev/null) | while IFS= read -r -d '' rel; do
    grove_backup_git "$path" ls-files --error-unmatch -- "${rel#./}" >/dev/null 2>&1 && continue
    grove_backup_frozen_refuse_line "a worktree of some repo sits inside it: ${rel#./}" "move it out: git worktree move, or git worktree remove"
  done
  grove_backup_unlayable_cuts "$path" "${path##*/}" "$tmp/rebuilt" 2>/dev/null | while IFS= read -r -d '' rel; do
    grove_backup_frozen_refuse_line "no pack can lay the name of $rel" "rename it"
  done

  # each file the pack cuts, from the disk or from the index
  grove_backup_tree_files "$path" "$tmp/files" "$(grove_backup_git "$path" rev-parse -q --verify HEAD >/dev/null 2>&1 && echo yes || echo no)"
  grove_backup_tree_secret_cuts "$path" "$tmp/files" "$tmp/cuts" "$tmp/rebuilt" || return 1
  grove_backup_git "$path" ls-files -z --cached | LC_ALL=C sort -zu >"$tmp/tracked"
  grove_backup_git "$path" diff -z --cached --name-only --no-renames --diff-filter=d 2>/dev/null | LC_ALL=C sort -zu >"$tmp/staged"
  {
    while IFS= read -r -d '' rel; do grove_backup_name_is_secret_shaped "$rel" && printf '%s\0' "$rel"; done <"$tmp/staged"
    [[ -s "$tmp/staged" ]] && grove_backup_git "$path" grep --cached -lIzE -e "$GROVE_BACKUP_SECRET_CONTENT" 2>/dev/null | LC_ALL=C sort -zu | LC_ALL=C comm -z -12 - "$tmp/staged"
  } | LC_ALL=C sort -zu >"$tmp/staged.cuts"
  while IFS= read -r -d '' rel; do
    grove_backup_frozen_refuse_line "no pack carries $rel, and it is staged" "commit it, or unstage it and move it out of the tree"
  done <"$tmp/staged.cuts"

  LC_ALL=C sort -zu "$tmp/cuts" >"$tmp/cuts.sorted"
  LC_ALL=C comm -z -12 "$tmp/cuts.sorted" "$tmp/tracked" | LC_ALL=C comm -z -23 - "$tmp/staged.cuts" | while IFS= read -r -d '' rel; do
    grove_backup_frozen_refuse_line "no pack carries $rel, and it has an edit no commit has" "commit the edit, or drop it"
  done
  LC_ALL=C comm -z -23 "$tmp/cuts.sorted" "$tmp/tracked" | while IFS= read -r -d '' rel; do
    grove_backup_name_is_secret_shaped "$rel" || { grove_backup_frozen_refuse_line "no pack carries $rel: $(grove_backup_frozen_token_kind "$path/$rel") is in it" "take the token out, or move the file out of the tree"; continue; }
    grove_backup_frozen_is_fetched_again "$rel" || { grove_backup_frozen_refuse_line "no pack carries $rel, and it cannot be fetched again" "move it out of the tree"; continue; }
    printf '%s\n' "$(grove_backup_frozen_plain "$rel")" >>"$let_go"
  done

  # what a build or an install makes again, one line per name; node_modules is the tier's own part
  while IFS= read -r -d '' rel; do
    [[ "$rel" == node_modules/ || "$rel" == */node_modules/ ]] && continue
    name="${rel%/}"; name="${name##*/}"
    [[ "$rel" == */ ]] || name="*.${name##*.}"
    (cd "$path" && find "./$rel" -type f -printf '%s\n' 2>/dev/null) | awk -v name="$(grove_backup_frozen_plain "$name")" -v OFS='\t' '{ b += $1; c++ } END { print name, c + 0, b + 0 }'
  done <"$tmp/rebuilt" | awk -F'\t' -v OFS='\t' '$2 > 0 { c[$1] += $2; b[$1] += $3 } END { for (n in c) print n, c[n], b[n] }' | LC_ALL=C sort \
    | while IFS=$'\t' read -r name n bytes; do printf '%s, %s, %s\n' "$name" "$(grove_backup_plural "$n" file)" "$(grove_backup_bytes_human "$bytes")"; done >>"$let_go"

  # of its conversation, naught refuses: a clone resumes from its `.jsonl` alone, and none is ever cut
  if grove_backup_tree_has_conversation "$path"; then
    grove_backup_files_secret_cuts "$(grove_backup_seat_home)" "$path/$GROVE_BACKUP_CONVERSATION_DIR_REL" "$tmp/said.cuts" || return 1
    while IFS= read -r -d '' rel; do printf '%s\0' "$GROVE_BACKUP_CONVERSATION_DIR_REL/$rel"; done <"$tmp/said.cuts" | LC_ALL=C sort -zu | LC_ALL=C comm -z -23 - "$tmp/tracked" \
      | while IFS= read -r -d '' rel; do printf '%s\n' "$(grove_backup_frozen_plain "${rel#"$GROVE_BACKUP_CONVERSATION_DIR_REL"/}")"; done >>"$let_go"
  fi

  # a key of the branch's own config that no pack carries
  rel="$(grove_backup_git "$path" symbolic-ref -q --short HEAD 2>/dev/null)"
  [[ -n "$rel" ]] && grove_backup_git "$path" config --name-only --get-regexp '^branch\.' 2>/dev/null | sort -u | while IFS= read -r name; do
    [[ "$name" == "branch.$rel."* && "${name#"branch.$rel."}" != *.* ]] || continue
    grove_backup_config_key_is_carried "$name" || printf 'git config %s\n' "$(grove_backup_frozen_plain "$name")"
  done >>"$let_go"
  return 0
}

# .what = is a file of this name one a login, an install, or keyrack gives back? rc 0 = yes
grove_backup_frozen_is_fetched_again() {
  local base="${1##*/}" shape
  # shellcheck disable=SC2053 # each shape is a glob, matched on purpose
  for shape in "${GROVE_BACKUP_FROZEN_TEMPLATES[@]}"; do [[ "$base" == $shape ]] && return 1; done
  # shellcheck disable=SC2053
  for shape in "${GROVE_BACKUP_FROZEN_FETCHED_AGAIN[@]}"; do [[ "$base" == $shape ]] && return 0; done
  return 1
}

# .what = what this seat cannot read or delete, and two dirs on two disks
# .why a dir of our own with no write bit is no cause: its owner may give the bit back, and the delete does
grove_backup_frozen_carries_reach() { # <path> <unit>
  local path="$1" unit="$2" found dir
  found="$(find "$path" -xdev \( -name node_modules -prune \) -o \( ! -type l ! -readable -o -type d \( ! -executable -o ! -user "$(id -u)" \) \) -print -quit 2>/dev/null)"
  [[ -n "$found" ]] && grove_backup_frozen_refuse_line "this seat cannot read or delete $found" "make it this seat's own, or move it out of the tree"
  dir="$(grove_backup_frozen_dir_of "$unit")"
  while [[ ! -d "$dir" ]]; do dir="${dir%/*}"; done
  [[ "$(stat -c %d -- "$dir")" == "$(stat -c %d -- "$path")" ]] \
    || grove_backup_frozen_refuse_line "$path and $dir sit on two disks, so the one cannot be renamed into the other" "a frozen crew is made by a rename, so both must be on one disk"
  return 0
}

######################################################################
# origin's part: what a pack leans on, and what it is proven against
######################################################################

# .what = the repo of origin's part alone, for the repo of this tree; it is there once base_ask made it
grove_backup_frozen_base_dir() { # <path>
  printf '%s/base/%s' "$GROVE_BACKUP_RUN_TMP" "$(grove_backup_git "$1" rev-parse --path-format=absolute --git-common-dir | sha256sum | cut -c1-16)"
}

######################################################################
# .what = ask origin once per repo and run; apply → fetch its default branch and its tags into a repo of
#   their own, and list their commits for the pack
# usage: grove_backup_frozen_base_ask <path> plan|apply     rc 0 · 1 = origin does not answer
# .why a repo of its own, never the clone: in the clone, a commit origin lacks sits beside those it has, and a
#   gap in the pack would not show
# .why an origin the pack takes for none is none here too: each commit then rides, and the base is empty
######################################################################
grove_backup_frozen_base_ask() {
  local path="$1" mode="$2" base url
  local -a refs=()
  base="$(grove_backup_frozen_base_dir "$path")"
  [[ -f "$base.shas" || ( "$mode" == plan && -f "$base.asked" ) ]] && return 0
  # an origin that was silent once in this run is not waited for again, crew by crew
  [[ -f "$base.silent" ]] && { grove_backup_frozen_stop 1 "$(<"$base.silent")"; return; }
  url="$(grove_backup_git "$path" remote get-url origin 2>/dev/null)"
  grove_backup_url_is_plain "$(grove_backup_url_clean "$url")" || url=""
  mkdir -p "$GROVE_BACKUP_RUN_TMP/base" || { grove_backup_frozen_stop 1 "no scratch dir could be made"; return; }
  : >"$base.asked.new"
  if [[ -n "$url" ]]; then
    timeout -k 5 60 env GIT_TERMINAL_PROMPT=0 git -c safe.directory='*' ls-remote --end-of-options "$url" HEAD 'refs/tags/*' >"$base.asked.new" 2>"$base.err" </dev/null \
      || { grove_backup_frozen_plain "$(grep -m 1 . "$base.err" || echo "no answer in 60s")" >"$base.silent"; grove_backup_frozen_stop 1 "$(<"$base.silent")"; return; }
  fi
  mv -f -- "$base.asked.new" "$base.asked"
  [[ "$mode" == plan ]] && return 0
  grove_backup_scratch_clear "$base"
  git init -q --bare "$base" 2>"$base.err" || { grove_backup_frozen_stop 1 "no scratch repo could be made: $(head -n 1 "$base.err")"; return; }
  grep -qE $'\tHEAD$' "$base.asked" && refs+=('+HEAD:refs/origin/HEAD')
  grep -qF $'\trefs/tags/' "$base.asked" && refs+=('+refs/tags/*:refs/tags/*')
  if [[ "${#refs[@]}" -gt 0 ]]; then
    timeout -k 10 1800 env GIT_TERMINAL_PROMPT=0 git -c safe.directory='*' -c gc.auto=0 -c maintenance.auto=false -C "$base" \
      fetch -q --no-tags --no-write-fetch-head --end-of-options "$url" "${refs[@]}" 2>"$base.err" </dev/null \
      || { grove_backup_frozen_plain "$(grep -m 1 . "$base.err" || echo "its fetch did not end")" >"$base.silent"; grove_backup_frozen_stop 1 "$(<"$base.silent")"; return; }
    git -C "$base" pack-refs --all
  fi
  git -C "$base" for-each-ref --format='%(objecttype) %(objectname)' | awk '$1 == "commit" || $1 == "tag" { print $2 }' | sort -u >"$base.shas.new" \
    && mv -f "$base.shas.new" "$base.shas" || { grove_backup_frozen_stop 1 "the commits of origin could not be listed"; return; }
}

######################################################################
# the proof
######################################################################

# .what = what git says of one tree, of itself alone: into <dir>, a file each
# .why no path of the disk is in it: it reads the same under a new name. and the clone's stash and its other
#   branches are left out, so a neighbor that commits in the meantime stops no one
grove_backup_frozen_says() { # <tree> <dir> [<what the crew said of its git dir's own files>]
  local tree="$1" dir="$2" like="${3:-}" gd cd ref entry
  grove_backup_scratch_clear "$dir" && mkdir -p "$dir" || return 1
  gd="$(grove_backup_git "$tree" rev-parse --absolute-git-dir 2>/dev/null)" || return 1
  cd="$(grove_backup_git "$tree" rev-parse --path-format=absolute --git-common-dir)" || return 1
  ref="$(grove_backup_git "$tree" symbolic-ref -q HEAD)"
  grove_backup_git "$tree" rev-parse -q --verify HEAD >"$dir/commit"
  printf '%s\n' "$ref" >"$dir/branch"
  grove_backup_git "$tree" ls-files -v -s -z >"$dir/index" || return 1
  # a laid copy is a repo of its own, so it is asked for the files the crew has there, and for no other
  if [[ -n "$like" ]]; then
    (cd "$gd" && sed -z 's/^[0-9a-f]*  //' "$like" | xargs -0 -r sha256sum -z --) >"$dir/more" 2>/dev/null
  fi
  if [[ -z "$like" ]]; then
    grove_backup_frozen_git_rides "$gd" | (cd "$gd" && while IFS= read -r entry; do find "$entry" -type f -print0; done | LC_ALL=C sort -z | xargs -0 -r sha256sum -z --) >"$dir/more" || return 1
  fi
  [[ -f "$gd/logs/HEAD" ]] && { cat -- "$gd/logs/HEAD" >"$dir/log.HEAD" || return 1; }
  [[ -n "$ref" && -f "$cd/logs/$ref" ]] && { cat -- "$cd/logs/$ref" >"$dir/log.branch" || return 1; }
  return 0
}

# .what = the first of what git says that is not the same in both, by name; naught where all is
grove_backup_frozen_says_differ() { # <dir> <other dir>
  local name
  local -A words=([commit]="the commit it is at" [branch]="its branch" [index]="its index" [more]="a file in its git dir" [log.HEAD]="its reflog" [log.branch]="the reflog of its branch")
  for name in commit branch index more log.HEAD log.branch; do
    [[ -f "$1/$name" ]] || continue
    cmp -s -- "$1/$name" "$2/$name" && continue
    printf '%s' "${words[$name]}"
    [[ "$name" == index ]] && printf ', at %s' "$(LC_ALL=C comm -z -3 <(LC_ALL=C sort -z "$1/index") <(LC_ALL=C sort -z "$2/index" 2>/dev/null) | head -z -n 1 | tr -d '\0' | sed 's/^.*\t//' | LC_ALL=C tr -c '\040-\176' '?')"
    return 0
  done
}

# .what = does a laid copy have each commit the crew's own reflogs named as its pack began, whole? prints the
#   first cause where not
# .why its own two logs, and never the stash's: that is the clone's, and a neighbor may add to it at any moment
grove_backup_frozen_commits_differ() { # <crew path> <laid copy> <scratch>
  local path="$1" laid="$2" tmp="$3" log
  { cat -- "$tmp/says/commit"; for log in "$tmp"/says/log.*; do [[ -f "$log" ]] && awk '{ print $1; print $2 }' "$log"; done; } | grep -vE '^0*$' | sort -u \
    | grove_backup_git "$path" cat-file --batch-check='%(objectname) %(objecttype)' | awk '$2 == "commit" { print $1 }' >"$tmp/commits"
  grove_backup_git "$laid" rev-list --objects --quiet --stdin <"$tmp/commits" 2>"$tmp/commits.err" && return 0
  printf 'a commit it has: %s' "$(grove_backup_frozen_plain "$(grep -m 1 . "$tmp/commits.err")")"
}

######################################################################
# .what = each file, link, and owner's run bit under a dir, as one sorted NUL list
# usage: grove_backup_frozen_disk_walk <root> <leave> <out>     rc 1 = one could not be read
#   <leave> = a NUL list of paths to pass over, a dir's with a `/` at its end
# .why no empty dir: it has no work in it, and git passes over it too
######################################################################
grove_backup_frozen_disk_walk() {
  local root="$1" leave="$2" out="$3" kind
  local -a prune=() want=()
  mapfile -d '' -t prune < <(printf '%s\0' -path ./.git; grove_backup_find_terms_of_rebuilt . "$leave")
  for kind in f x l; do
    want=(-type f)
    [[ "$kind" == x ]] && want=(-type f -perm -u+x)
    [[ "$kind" == l ]] && want=(-type l)
    (cd "$root" && find . -mindepth 1 \( "${prune[@]}" \) -prune -o "${want[@]}" -print0) 2>"$out.err" >"$out.all" || return 1
    grove_backup_less_rebuilt_files . "$leave" <"$out.all" >"$out.$kind"
  done
  (cd "$root" && xargs -0 -r sha256sum -z --) <"$out.f" >"$out.sums" 2>"$out.err" || return 1
  (cd "$root" && QUOTING_STYLE=literal xargs -0 -r stat --printf '%N\0' --) <"$out.l" >"$out.links" 2>"$out.err" || return 1
  { sed -z 's/^/f /' "$out.sums"; sed -z 's/^/x /' "$out.x"; sed -z 's/^/l /' "$out.links"; } | LC_ALL=C sort -z >"$out"
}

# .what = the first path of a crew that its laid copy has not the same; naught where every one is
# rc 1 = a read failed
grove_backup_frozen_disk_differ() { # <crew path> <laid copy> <leave> <scratch>
  local first
  grove_backup_frozen_disk_walk "$1" "$3" "$4/disk.crew" && grove_backup_frozen_disk_walk "$2" "$3" "$4/disk.laid" || return 1
  first="$(LC_ALL=C comm -z -3 "$4/disk.crew" "$4/disk.laid" | head -z -n 1 | tr -d '\0' | LC_ALL=C tr -c '\040-\176' '?')"
  [[ -z "$first" ]] || printf '%s' "$first" | sed -E 's/^\??([fxl]) //; s/^[0-9a-f]{64}  //; s#^\./##'
}

# .what = the pids that work in a dir: its cwd, its program, or an open file sits there; a tmux server aside
# .why the server is passed over: it serves every crew, and its cwd is wherever it was started
grove_backup_frozen_pids_in() { # <dir>
  local want pid
  want="$(sed 's/[][*?\\]/\\&/g' <<<"$1")"
  find /proc/[0-9]*/cwd /proc/[0-9]*/exe /proc/[0-9]*/fd -maxdepth 1 \( -lname "$want" -o -lname "$want/*" \) -print 2>/dev/null | cut -d/ -f3 | sort -un \
    | while read -r pid; do [[ "$(cat "/proc/$pid/comm" 2>/dev/null)" == "tmux: server"* ]] || printf '%s\n' "$pid"; done
}

######################################################################
# .what = what moved in a crew's dir since it was packed, now that no path leads to it; naught where naught did
# usage: grove_backup_frozen_moved_since <gone> <stamp> <what git said> <the entries it had> <scratch>
# .why by a file's inode time: no tool can set it back. the dir itself is judged by its entries, since the
#   rename moves its own time
######################################################################
grove_backup_frozen_moved_since() {
  local gone="$1" stamp="$2" said="$3" entries="$4" tmp="$5" found talk
  talk="$gone/$GROVE_BACKUP_CONVERSATION_DIR_REL"
  found="$(grove_backup_frozen_pids_in "$gone" | paste -sd' ')"
  [[ -z "$found" ]] || { printf 'a process came to work in it: pid %s' "$found"; return 0; }
  grove_backup_frozen_entries "$gone" >"$tmp/entries.now"
  found="$(LC_ALL=C comm -z -3 "$entries" "$tmp/entries.now" | head -z -n 1 | tr -d '\0' | sed 's/^\t//')"
  [[ -z "$found" ]] && found="$(grove_backup_unit_moved_path "$gone" "$stamp" tree -mindepth 1)"
  [[ -z "$found" && -d "$talk" ]] && found="$(grove_backup_unit_moved_path "$talk" "$stamp" files)"
  [[ -z "$found" ]] || { printf 'a file moved as it was packed: %s' "$(grove_backup_frozen_plain "${found#"$gone"/}")"; return 0; }
  grove_backup_frozen_says "$gone" "$tmp/says.now" || { printf 'git does not read it any more'; return 0; }
  found="$(grove_backup_frozen_says_differ "$said" "$tmp/says.now")"
  [[ -z "$found" ]] || printf 'git moved as it was packed: %s' "$found"
}

# .what = the names at the top of a dir, sorted, each ended by a NUL
grove_backup_frozen_entries() { find "$1" -mindepth 1 -maxdepth 1 -printf '%f\0' | LC_ALL=C sort -z; }

######################################################################
# to cold
######################################################################

# .what = the record of a tree, laid into its own git dir, whole or not at all
grove_backup_frozen_record_set() { # <record file> <git dir>
  cp -- "$1" "$2/$GROVE_BACKUP_FROZEN_RECORD_NAME.new" && mv -f -- "$2/$GROVE_BACKUP_FROZEN_RECORD_NAME.new" "$2/$GROVE_BACKUP_FROZEN_RECORD_NAME"
}

# .what = the name of a freeze that begins now; never the last one's of this crew, nor an older one
grove_backup_frozen_name_new() { # <the last one, or empty>
  local name last="$1"
  name="$(date -u -d "@$(grove_backup_now)" +%Y-%m-%dT%H%M%SZ)"
  grove_backup_freeze_is_valid "$last" && [[ ! "$name" > "$last" ]] && name="$(date -u -d "${last:0:13}:${last:13:2}:${last:15:2}Z + 1 second" +%Y-%m-%dT%H%M%SZ)"
  printf '%s' "$name"
}

# .what = is there room for the pack of a crew and for its proof? both are gone once it is cold
# .why three times its size: the pack's own three copies at its worst, and later the pack beside a whole laid copy
# .why GROVE_BACKUP_FROZEN_NO_ROOM: a crew no smaller would meet the same, so a sweep passes it over
GROVE_BACKUP_FROZEN_NO_ROOM=0
GROVE_BACKUP_FROZEN_ROOM_FIX="a crew that goes to deep gives its disk back. which, the largest first: $GROVE_BACKUP_FROZEN_AT rhx git.tree.freeze get"
grove_backup_frozen_room_ask() { # <path>
  local dir need avail short
  need=$(( 3 * $(du -sk --exclude=node_modules -- "$1" 2>/dev/null | cut -f1) ))
  for dir in "$(grove_backup_state_dir)" "$(grove_backup_seat_home)"; do
    grove_backup_disk_fits "$dir" "$need" && continue
    avail="$(df -Pk "$dir" 2>/dev/null | awk 'NR == 2 { print $4 }')"
    short=$(( need + GROVE_BACKUP_DISK_FLOOR_KB - ${avail:-0} ))
    GROVE_BACKUP_FROZEN_NO_ROOM=1
    grove_backup_frozen_stop 2 "too little room for its pack, by $(grove_backup_bytes_human $(( short * 1024 )))" "free that much on the disk of $dir, then run this again" "$GROVE_BACKUP_FROZEN_ROOM_FIX"
    return
  done
  return 0
}

######################################################################
# .what = a crew at cool, down to cold: its dir becomes `packed/`, two files and a record, on this grove
# usage: grove_backup_frozen_cold <path> <unit> <record file>
#   the record is the one its tree has; the one in `packed/` names the freeze and both files too
# .why it is proven against origin's part alone (base_ask, called first): beside the clone, a commit the pack
#   lacks would not show
######################################################################
grove_backup_frozen_cold() {
  local path="$1" unit="$2" record="$3" tmp="$GROVE_BACKUP_RUN_TMP/cold" dir gd freeze moved
  dir="$(grove_backup_frozen_dir_of "$unit")"
  gd="$(grove_backup_git "$path" rev-parse --absolute-git-dir 2>/dev/null)" || { grove_backup_frozen_stop 1 "git does not read $path"; return; }
  grove_backup_frozen_room_ask "$path" || return
  grove_backup_scratch_clear "$tmp" && mkdir -p "$tmp/pack" && (umask 077; mkdir -p -- "$dir") || { grove_backup_frozen_stop 1 "no dir could be made at $dir"; return; }

  # 1. a `packed/` here is an older run's own, of this very crew: its dir is whole, and wins. where the bucket may
  #   have that freeze too, it is called back there first, so none is left open behind the one that begins now
  if [[ -e "$dir/put-begun" ]]; then
    grove_backup_frozen_called_back "$unit" || return
    (umask 077; mkdir -p -- "$dir") || { grove_backup_frozen_stop 1 "no dir could be made at $dir"; return; }
  fi
  grove_backup_scratch_clear "$dir/trash" "$dir/packed.new" \
    && { [[ ! -e "$dir/packed" ]] || mv -T -- "$dir/packed" "$dir/trash"; } \
    && grove_backup_scratch_clear "$dir/trash" || { grove_backup_frozen_stop 1 "what a cut run left could not be deleted, under $dir"; return; }
  freeze="$(grove_backup_frozen_name_new "$(jq -r '.freeze // "" | strings' "$gd/$GROVE_BACKUP_FROZEN_RECORD_NAME" 2>/dev/null)")"
  jq -c --arg f "$freeze" '.freeze = $f' "$record" >"$tmp/record" && grove_backup_frozen_record_set "$tmp/record" "$gd" || { grove_backup_frozen_stop 1 "its record could not be written into $gd"; return; }
  (umask 077; mkdir "$dir/packed.new") || { grove_backup_frozen_stop 1 "no dir could be made at $dir/packed.new"; return; }
  if ! grove_backup_frozen_pack "$path" "$unit" "$tmp" "$dir/packed.new"; then
    grove_backup_scratch_clear "$dir/packed.new"
    grove_backup_frozen_dir_prune "$unit"
    return "$GROVE_BACKUP_FROZEN_RC"
  fi

  # 2. both files and the record, whole, by one rename
  mv -T -- "$dir/packed.new" "$dir/packed" || { grove_backup_frozen_stop 1 "the pack could not be renamed into $dir/packed"; return; }
  # 3. the crew's dir, out of every path that leads to it
  [[ -e "$gd/locked" ]] || printf 'grove-freeze %s\n' "$freeze" >"$gd/locked"
  mv -T -- "$path" "$dir/gone" 2>"$tmp/err" || { grove_backup_frozen_unlock "$gd"; grove_backup_frozen_stop 1 "its dir could not be renamed: $(head -n 1 "$tmp/err")"; return; }
  # 4. look again, where no one can reach it
  moved="$(grove_backup_frozen_by_rules "$dir/gone" grove_backup_frozen_moved_since "$dir/gone" "$tmp/stamp" "$tmp/says" "$tmp/entries" "$tmp")"
  if [[ -n "$moved" ]]; then
    grove_backup_frozen_gone_back "$path" "$unit" || return
    mv -T -- "$dir/packed" "$dir/trash" && grove_backup_scratch_clear "$dir/trash"
    grove_backup_frozen_dir_prune "$unit"
    grove_backup_frozen_stop 2 "$moved" "it is whole, as it was before the pack. run this again"
    return
  fi
  mv -T -- "$dir/gone" "$dir/trash" || { grove_backup_frozen_stop 1 "its dir could not be moved out of $dir/gone"; return; }
  # 5. what is left of the dir
  grove_backup_scratch_clear "$tmp"
  grove_backup_frozen_cold_finish "$unit"
}

# .what = both files of a crew, packed, laid aside, and equal; then its record beside them
# .note a cause leaves its rc in GROVE_BACKUP_FROZEN_RC: the caller has more to put right before it returns
grove_backup_frozen_pack() { # <path> <unit> <scratch> <out dir>
  local path="$1" unit="$2" tmp="$3" out="$4" base said=0 rc rel laid="$3/laid" talk
  base="$(grove_backup_frozen_base_dir "$path")"
  talk="$path/$GROVE_BACKUP_CONVERSATION_DIR_REL"
  GROVE_BACKUP_FROZEN_RC=1
  : >"$tmp/stamp"
  # a file's time is that of the clock's last tick, so a change in the tick of the stamp itself would not read
  #   as newer. all that follows is later than that tick
  sleep 0.05
  grove_backup_frozen_says "$path" "$tmp/says" || { grove_backup_frozen_stop 1 "git does not read $path"; return; }
  grove_backup_frozen_entries "$path" >"$tmp/entries"

  GIT_ALTERNATE_OBJECT_DIRECTORIES="$base/objects" GROVE_BACKUP_ORIGIN_SHAS="$base.shas" \
    grove_backup_frozen_by_rules "$path" grove_backup_pack_tree worktree "$path" "$out/contribution.tar.gz" "$tmp/pack" true 2>"$tmp/pack.said"
  rc=$?
  [[ "$rc" -eq 4 ]] && { GROVE_BACKUP_FROZEN_RC=2 GROVE_BACKUP_FROZEN_NO_ROOM=1; grove_backup_frozen_stop 2 "too little room for its pack: ${GROVE_BACKUP_PACK_WHY#disk · }" "free some, then run this again" "$GROVE_BACKUP_FROZEN_ROOM_FIX"; return; }
  [[ "$rc" -eq 0 ]] || { grove_backup_frozen_stop 1 "its files could not be packed: $GROVE_BACKUP_PACK_WHY"; return; }
  if grove_backup_tree_has_conversation "$path"; then
    said=1
    grove_backup_frozen_by_rules "$path" grove_backup_pack_home "$(grove_backup_seat_home)" "$talk" "$out/conversation.tar.gz" conversation 2>"$tmp/pack.said"
    rc=$?
    [[ "$rc" -eq 1 ]] && { GROVE_BACKUP_FROZEN_RC=2; grove_backup_frozen_stop 2 "its conversation moved as it was packed: $GROVE_BACKUP_PACK_WHY" "run this again"; return; }
    [[ "$rc" -eq 0 ]] || { grove_backup_frozen_stop 1 "its conversation could not be packed: $GROVE_BACKUP_PACK_WHY"; return; }
  fi

  # each credential the pack cut must be one that is let go: the crew was asked a while ago, and may have a new one
  while IFS= read -r -d '' rel; do
    grove_backup_name_is_secret_shaped "$rel" && grove_backup_frozen_is_fetched_again "$rel" && ! grove_backup_git "$path" ls-files --error-unmatch -- "$rel" >/dev/null 2>&1 && continue
    GROVE_BACKUP_FROZEN_RC=2
    grove_backup_frozen_stop 2 "no pack carries $(grove_backup_frozen_plain "$rel"), and it was written as the crew was put down" "it is whole, as it was. run this again, and it says what to do with it"
    return
  done <"$tmp/pack/cuts"

  # what neither file has on purpose. what a build makes is asked of the rules again, and never of the pack: a
  #   pack that left a part out by mistake would name that part here too, and no one would look for it
  {
    grove_backup_frozen_by_rules "$path" grove_backup_tree_rebuilt_paths "$path"
    cat -- "$tmp/pack/cuts"
    if [[ "$said" -eq 1 ]]; then
      tar -xzOf "$out/conversation.tar.gz" .grove-backup/meta.json | jq -j --arg d "$GROVE_BACKUP_CONVERSATION_DIR_REL" '.cut[] | "\($d)/\(.)\u0000"'
      (cd "$path" && find "$GROVE_BACKUP_CONVERSATION_DIR_REL" \( -name node_modules -o -path "$GROVE_BACKUP_CONVERSATION_DIR_REL/*/brain/.claude/sessions" \) -prune -printf '%p/\0')
    fi
  } >"$tmp/leave" || { grove_backup_frozen_stop 1 "what its pack leaves out could not be listed"; return; }

  grove_backup_frozen_lay_aside "$path" "$unit" "$out" "$tmp" "$laid" "$base" "$said" || return
  grove_backup_frozen_says "$laid" "$tmp/says.laid" "$tmp/says/more" || { grove_backup_frozen_stop 1 "its pack does not read back: git does not read the laid copy"; return; }
  rel="$(grove_backup_frozen_says_differ "$tmp/says" "$tmp/says.laid")"
  [[ -n "$rel" ]] || rel="$(grove_backup_frozen_commits_differ "$path" "$laid" "$tmp")"
  [[ -n "$rel" ]] || rel="$(grove_backup_frozen_disk_differ "$path" "$laid" "$tmp/leave" "$tmp")" || { grove_backup_frozen_stop 1 "its files could not be compared: $(cat "$tmp"/disk.*.err 2>/dev/null | head -n 1)"; return; }
  if [[ -n "$rel" ]]; then
    # a crew that moved as it was packed is unlike its pack too, and that is no fault of the pack
    said="$(grove_backup_frozen_by_rules "$path" grove_backup_frozen_moved_since "$path" "$tmp/stamp" "$tmp/says" "$tmp/entries" "$tmp")"
    [[ -z "$said" ]] || { GROVE_BACKUP_FROZEN_RC=2; grove_backup_frozen_stop 2 "$said" "it is whole, as it was before the pack. run this again"; return; }
    grove_backup_frozen_stop 1 "its pack does not read back equal: $rel" "naught of it was deleted, and it is whole. run this again; if it says so twice, suspect the disk"
    return
  fi
  grove_backup_scratch_clear "$laid" "$tmp/lay"

  rm -f -- "$out"/*.sha "$out"/*.tarerr "$out"/*.gzerr
  jq -c --argjson contribution "$(grove_backup_frozen_file_facts "$out/contribution.tar.gz")" --argjson conversation "$([[ "$said" -eq 1 ]] && grove_backup_frozen_file_facts "$out/conversation.tar.gz" || echo null)" \
    '.files = { contribution: $contribution, conversation: $conversation }' "$tmp/record" >"$out/crew.json" \
    && sync -- "$out"/* "$out" || { grove_backup_frozen_stop 1 "the record of its pack could not be written"; return; }
}

# .what = the sha256 and the bytes of one packed file, as its record keeps them
grove_backup_frozen_file_facts() { jq -nc --arg sha "$(sha256sum <"$1" | cut -c1-64)" --argjson bytes "$(stat -c %s -- "$1")" '{ sha256: $sha, bytes: $bytes }'; }

# .what = both files, laid at a scratch dir as a rethaw would lay them, from origin's part alone
grove_backup_frozen_lay_aside() { # <path> <unit> <packed files> <scratch> <into> <base> <has a conversation: 0|1>
  local path="$1" unit="$2" files="$3" said="$7" rc
  local LAY_WORK="$4/lay" LAY_FROM="$GROVE_BACKUP_GROVE" LAY_INTO="$5" LAY_BASE="$6" LAY_ALL=0 LAY_DEFUSE=no LAY_GIT_MORE=yes UNIT_DIR=""
  local -a LAY_LINES=()
  grove_backup_scratch_clear "$LAY_WORK" "$LAY_INTO" && mkdir -p "$LAY_WORK" || { grove_backup_frozen_stop 1 "no scratch dir could be made at $LAY_WORK"; return; }
  grove_backup_lay_worktree "$unit" "$files/contribution.tar.gz" here
  rc=$?
  if [[ "$rc" -eq 0 && "$said" -eq 1 ]]; then
    grove_backup_scratch_clear "$UNIT_DIR"
    grove_backup_frozen_by_rules "$path" grove_backup_lay_files "$unit/actors" "$files/conversation.tar.gz" here
    rc=$?
    # each file of it is a kind the pack cuts, so there was none to lay
    [[ "$rc" -eq "$UNIT_KEPT" ]] && rc=0
  fi
  [[ "$rc" -eq 0 ]] && return 0
  grove_backup_frozen_stop 1 "its pack does not read back: $(printf '%s\n' "${LAY_LINES[@]}" | grep -m 1 -e '^💥' -e '^✋' || printf '%s' "${LAY_LINES[-1]:-no cause was given}")" "naught of it was deleted, and it is whole. run this again; if it says so twice, suspect the disk"
}

######################################################################
# .what = a dir renamed to `gone/`, put back where it was: a run was cut there, or it moved as it was packed
######################################################################
grove_backup_frozen_gone_back() { # <path> <unit>
  local path="$1" unit="$2" dir clone gd
  dir="$(grove_backup_frozen_dir_of "$unit")"
  [[ -d "$dir/gone" ]] || { grove_backup_frozen_stop 1 "$dir/gone is not there"; return; }
  [[ ! -e "$path" && ! -L "$path" ]] || { grove_backup_frozen_stop 2 "its dir waits at $dir/gone, and another one sits at $path" "move the one that is there, then run this again"; return; }
  mkdir -p -- "${path%/*}" && mv -T -- "$dir/gone" "$path" || { grove_backup_frozen_stop 1 "$dir/gone could not be renamed back to $path"; return; }
  clone="$(grove_backup_seat_home)/git/$(grove_backup_unit_field "$unit" org)/$(grove_backup_unit_field "$unit" repo)"
  grove_backup_lay_git "$clone" worktree repair "$path" >/dev/null 2>&1
  gd="$(grove_backup_git "$path" rev-parse --absolute-git-dir 2>/dev/null)" || { grove_backup_frozen_stop 1 "its dir is back at $path, and git does not read it"; return; }
  grove_backup_frozen_unlock "$gd"
}

# .what = let go of the lock a freeze put on a worktree entry. one of any other reason is a human's, and stays
grove_backup_frozen_unlock() { [[ "$(cat "$1/locked" 2>/dev/null)" == "grove-freeze "* ]] && rm -f -- "$1/locked"; return 0; }

######################################################################
# .what = clear what a freeze to cold leaves behind it: the worktree's entry in its clone, then the old dir
# usage: grove_backup_frozen_cold_finish <unit>     of a crew that is at cold
# .why the entry goes only while it points at this crew's dir, by any name the freeze gave it, and no dir is
#   there: a new tree may wear the same entry's name
######################################################################
grove_backup_frozen_cold_finish() {
  local unit="$1" org repo tree dir home entry path to
  org="$(grove_backup_unit_field "$unit" org)" repo="$(grove_backup_unit_field "$unit" repo)" tree="$(grove_backup_unit_field "$unit" tree)"
  dir="$(grove_backup_frozen_dir_of "$unit")"
  home="$(grove_backup_seat_home)"
  path="$home/git/$org/_worktrees/$tree"
  entry="$(grove_backup_frozen_record_get "$dir/packed/crew.json" "$org" "$repo" "$tree" | jq -r '.git_entry // ""')"
  if [[ -n "$entry" ]] && ! grove_backup_frozen_path_is_taken "$path"; then
    entry="$home/git/$org/$repo/.git/worktrees/$entry"
    to="$(cat "$entry/gitdir" 2>/dev/null)"
    if [[ "$to" == "$path/.git" || "$to" == "$dir/gone/.git" || "$to" == "$dir/trash/.git" ]]; then
      # by one rename: an entry deleted in part no longer says whose it is, and would stay for good
      mkdir -p -- "$dir/trash" && mv -T -- "$entry" "$dir/trash/grove-freeze.entry" || { grove_backup_frozen_stop 1 "its worktree entry could not be deleted: $entry"; return; }
    fi
  fi
  grove_backup_scratch_clear "$dir/trash" "$dir/packed.new" || { grove_backup_frozen_stop 1 "what is left of its dir could not be deleted: $dir/trash"; return; }
}

######################################################################
# to deep
######################################################################

######################################################################
# .what = a crew at cold, put into the bucket and checked there; then its branch and its marks go
# usage: grove_backup_frozen_deep <unit>     GROVE_BACKUP_FROZEN_NOTE = a 🌙 to say, or empty
#   its dir under grove-freeze/ stays, for the caller to take last (grove_backup_frozen_dir_out): while it is
#   there the crew reads as cold, so a run cut before then is finished by the next one
# .why the record goes up last: a freeze with none in the bucket was cut, and counts for naught
# .why its files are hashed first: the grove's copy is about to go, and s3 checks only what it was sent
######################################################################
grove_backup_frozen_deep() {
  local unit="$1" tmp="$GROVE_BACKUP_RUN_TMP/deep" org repo tree dir clone branch short head tip at grove freeze file half rc there=0
  org="$(grove_backup_unit_field "$unit" org)" repo="$(grove_backup_unit_field "$unit" repo)" tree="$(grove_backup_unit_field "$unit" tree)"
  dir="$(grove_backup_frozen_dir_of "$unit")"
  clone="$(grove_backup_seat_home)/git/$org/$repo"
  GROVE_BACKUP_FROZEN_NOTE=""
  grove_backup_scratch_clear "$tmp" && mkdir -p "$tmp" || { grove_backup_frozen_stop 1 "no scratch dir could be made"; return; }
  grove_backup_frozen_record_get "$dir/packed/crew.json" "$org" "$repo" "$tree" >"$tmp/crew" || { grove_backup_frozen_stop 1 "the record beside its pack is refused: $GROVE_BACKUP_FROZEN_WHY"; return; }
  branch="$(jq -r '.branch // ""' "$tmp/crew")" head="$(jq -r '.head_sha // ""' "$tmp/crew")" freeze="$(jq -r .freeze "$tmp/crew")"
  short="${branch#refs/heads/}"

  # its branch must be as it was packed: a commit made since is in no pack
  if [[ -n "$branch" && -d "$clone" ]]; then
    tip="$(grove_backup_git "$clone" rev-parse -q --verify "$branch")"
    [[ -z "$tip" || "$tip" == "$head" ]] \
      || { grove_backup_frozen_stop 2 "its branch moved since it was packed: $short was at ${head:0:12}, and is at ${tip:0:12}" "give what is there now a branch of its own, and set this one back: git -C $clone branch $short-2 ${tip:0:12} && git -C $clone update-ref $branch $head"; return; }
    at="$(grove_backup_lay_live_checkout_of "$clone" "$short" | head -n 1)"
    [[ -z "$at" ]] || { grove_backup_frozen_stop 2 "its branch $short is checked out in another tree: $at" "check out another branch there, then run this again"; return; }
  fi
  for half in contribution conversation; do
    [[ "$(jq -r --arg h "$half" '.files[$h] != null' "$tmp/crew")" == true ]] || continue
    grove_backup_frozen_half_fits "$dir/packed" "$half" "$tmp/crew" || { grove_backup_frozen_half_stop "$dir/packed" "$half" "$unit" "$GROVE_BACKUP_GROVE"; return; }
    printf '%s\n' "$half.tar.gz" >>"$tmp/files"
  done

  # a run cut after the record went up has no put left to make
  for grove in $(printf '%s\n' "$GROVE_BACKUP_GROVE" "$(jq -r .grove "$tmp/crew")" | awk '!seen[$0]++'); do
    grove_backup_s3_head "$(grove_backup_frozen_key "$grove" "$unit" "$freeze" crew.json)" "$tmp/head"
    rc=$?
    [[ "$rc" -eq 0 ]] && { there=1; break; }
    [[ "$rc" -eq 6 || "$grove" != "$GROVE_BACKUP_GROVE" ]] || { grove_backup_frozen_s3_stop "$rc"; return; }
  done
  if [[ "$there" -eq 0 ]]; then
    : >"$dir/put-begun" || { grove_backup_frozen_stop 1 "no file could be written under $dir"; return; }
    while IFS= read -r file; do
      half="$([[ "$file" == *.gz ]] && gzip -dc "$dir/packed/$file" | sha256sum || sha256sum <"$dir/packed/$file")"
      grove_backup_s3_put "$dir/packed/$file" "$(grove_backup_frozen_key "$GROVE_BACKUP_GROVE" "$unit" "$freeze" "$file")" "${half:0:64}"
      rc=$?
      [[ "$rc" -eq 0 ]] || { grove_backup_frozen_s3_stop "$rc"; return; }
    done < <(cat "$tmp/files"; echo crew.json)
    # the class its two files are kept by; the bucket's own rule keeps what has none, so a refusal costs naught
    while IFS= read -r file; do
      grove_backup_tag_set "$(grove_backup_frozen_key "$GROVE_BACKUP_GROVE" "$unit" "$freeze" "$file")" frozen || GROVE_BACKUP_FROZEN_NOTE="its files carry no \`frozen\` label: the bucket refused it, and keeps what has none"
    done <"$tmp/files"
  fi

  if [[ -n "$branch" && -d "$clone" ]] && grove_backup_git "$clone" show-ref --verify --quiet "$branch"; then
    grove_backup_lay_git "$clone" update-ref -d "$branch" "$head" 2>"$tmp/err" || { grove_backup_frozen_stop 1 "its branch could not be deleted: $(head -n 1 "$tmp/err")"; return; }
  fi
  if [[ -n "$branch" && -d "$clone" ]]; then
    grove_backup_lay_config_write "$clone" "$tmp/err" --local --remove-section "branch.$short" || grep -qi 'no such section' "$tmp/err" \
      || { grove_backup_frozen_stop 1 "what the config of $clone says of its branch could not be deleted: $(head -n 1 "$tmp/err")"; return; }
  fi
  grove_backup_frozen_marks_del "$unit"
}

# .what = the marks of a crew's last daily copies: it has none to be compared with, once it is in the bucket whole
grove_backup_frozen_marks_del() { # <unit>
  local half file
  for half in "$1" "$1/actors"; do file="$(grove_backup_mark_file "$half")"; rm -f -- "$file" "${file%.json}.stamp"; done
}

# .what = a put or a read of the bucket that failed: denied is the grant's owner to cure, any other a fault
# .why GROVE_BACKUP_FROZEN_SHARED: the next crew would meet the same one, so a sweep ends there
GROVE_BACKUP_FROZEN_SHARED=0
grove_backup_frozen_s3_stop() { # <rc>
  GROVE_BACKUP_FROZEN_SHARED=1
  # s3 did answer here: what reached it is not what was sent
  [[ "$GROVE_BACKUP_AWS_ERR" != *BadDigest* ]] || { grove_backup_frozen_stop 1 "the backup did not take it: $GROVE_BACKUP_AWS_ERR" "run this again: it puts the file again"; return; }
  [[ "$1" -eq 3 || "$1" -eq 4 ]] || { grove_backup_frozen_stop 1 "the backup did not take it: $GROVE_BACKUP_AWS_ERR" "run this again once it answers"; return; }
  grove_backup_cause_denied
  grove_backup_frozen_stop 2 "the backup refused it: $GROVE_BACKUP_CAUSE" "$GROVE_BACKUP_FIX"
}

######################################################################
# .what = a crew whose dir is whole here again: say so in the bucket, where it may have its freeze, then clear
#   what is left of it under grove-freeze/
# usage: grove_backup_frozen_called_back <unit>
# .why the word goes up before the packed copy goes: until it is up, a restore and a read of the grove take this
#   crew for a frozen one, and `packed/` is what says a word is owed
# .why to this grove's own address, whichever grove the freeze is of: it may write no other. "called back" is
#   asked of both (grove_backup_frozen_bucket_walk)
######################################################################
grove_backup_frozen_called_back() {
  local unit="$1" dir freeze file="$GROVE_BACKUP_RUN_TMP/rethaw.json" rc
  dir="$(grove_backup_frozen_dir_of "$unit")"
  if [[ -e "$dir/put-begun" && -f "$dir/packed/crew.json" ]]; then
    [[ -n "${GROVE_BACKUP_BUCKET:-}" && -n "${GROVE_BACKUP_GROVE:-}" ]] || { grove_backup_frozen_stop 1 "the backup is out of reach, and it is yet to be told that this crew is back" "once it answers, run this again"; return; }
    freeze="$(jq -r '.freeze // "" | strings' "$dir/packed/crew.json" 2>/dev/null)"
    grove_backup_freeze_is_valid "$freeze" || { grove_backup_frozen_stop 1 "the record at $dir/packed names no freeze"; return; }
    jq -nc --arg grove "$GROVE_BACKUP_GROVE" --arg freeze "$freeze" --arg at "$(date -u -d "@$(grove_backup_now)" +%Y-%m-%dT%H:%M:%SZ)" --arg by "$(id -un)" '{ v: 1, grove: $grove, freeze: $freeze, at: $at, by: $by }' >"$file" \
      || { grove_backup_frozen_stop 1 "no scratch file could be written"; return; }
    grove_backup_s3_put "$file" "$(grove_backup_frozen_key "$GROVE_BACKUP_GROVE" "$unit" "$freeze" rethaw.json)" "$(sha256sum <"$file" | cut -c1-64)"
    rc=$?
    [[ "$rc" -eq 0 ]] || { grove_backup_frozen_s3_stop "$rc"; return; }
  fi
  # a lay cut between its two marks leaves the one beside the tree, and the tree is whole by now
  rm -f -- "$(grove_backup_seat_home)/git/$(grove_backup_unit_field "$unit" org)/_worktrees/$(grove_backup_unit_field "$unit" tree)$GROVE_BACKUP_RESTORE_UNFINISHED_SUFFIX"
  grove_backup_frozen_dir_out "$unit"
}

# .what = the last of a crew that is in the bucket: its dir under grove-freeze/, and each empty one above it
grove_backup_frozen_dir_out() { # <unit>
  local dir
  dir="$(grove_backup_frozen_dir_of "$1")"
  [[ ! -e "$dir/packed" ]] || mv -T -- "$dir/packed" "$dir/trash" || { grove_backup_frozen_stop 1 "$dir/packed could not be moved"; return; }
  # `packed.new/` is a fetch or a pack that was cut
  grove_backup_scratch_clear "$dir/trash" "$dir/packed.new" && rm -f -- "$dir/put-begun" || { grove_backup_frozen_stop 1 "$dir could not be cleared"; return; }
  grove_backup_frozen_dir_prune "$1"
  [[ ! -e "$dir" ]] || { grove_backup_frozen_stop 1 "$dir is still there: $(find "$dir" -mindepth 1 -print -quit)"; return; }
}
