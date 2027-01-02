#!/usr/bin/env bash
######################################################################
# .what = a verb cut ahead of any one of its acts on a crew, or midway through a delete, as a kill or a power loss
#   would end it
#
# .why the acts are counted and never listed: an act added to a verb is cut too, with no hand on the play. the
#   list of them is a snapshot of that play, so a new one shows
#
# .how  = a play sources this once it has the verb. it gives back
#         verb_cut · acts_masked · packed_is_whole
#   CUT_AT    the act it is cut ahead of; 0 = none
#   CUT_HALF  1 = cut within it, half of it done
######################################################################
CUT_AT=0 CUT_HALF=0 ACT_WITHIN=0
# a verb has a `seat` of its own, and what it calls would read that one
CUT_SEAT="$seat"

# .what = is this an act on the crew? what a run does in its own scratch is no one's to lose
act_is_the_crews() { # <name> <command…>
  local word name="$1"
  shift
  # a copy reads its first and writes its last
  [[ "$name" == cp ]] && set -- "${@: -1}"
  # git asks far more than it writes
  if [[ "$name" == git ]]; then
    case "$3 ${4:-}" in
      "worktree list") return 1 ;;
      "config --get"*|"config --list"*) return 1 ;;
      worktree*|config*|update-ref*|checkout*|index-pack*|hash-object*|read-tree*|update-index*|branch*|stash*) return 0 ;;
    esac
    return 1
  fi
  for word in "$@"; do
    # nor is what it makes in a pack that is not whole yet
    [[ "$word" == "$STATE/tmp"* || "$word" == */packed.new/* ]] && continue
    [[ "$word" == "$CUT_SEAT"/* || "$word" == "$STATE"/* || "$word" == -TERM || "$word" == grove=* ]] && return 0
    [[ "$word" == kill-session || "$word" == send-keys || "$word" == paste-buffer ]] && return 0
  done
  return 1
}

act() { # <name> <command…>
  local name="$1" n file
  # an act another one makes is a part of it
  [[ "$ACT_WITHIN" -eq 0 ]] && act_is_the_crews "$@" || { shift; "$@"; return; }
  local ACT_WITHIN=1
  shift
  printf '%s %s\n' "$name" "$(printf '%s\n' "$@" | grep -e "^$CUT_SEAT/" -e "^$STATE/" -e '^grove=' -e '^=' -e '^config$' -e '^update-ref$' -e '^worktree$' -e '^checkout$' -e '^index-pack$' -e '^hash-object$' -e '^Enter$' -e '^paste-buffer$' | paste -sd' ')" >>"$fixture/acts"
  n="$(wc -l <"$fixture/acts")"
  [[ "$n" -eq "$CUT_AT" ]] || { "$@"; return; }
  [[ "$CUT_HALF" -eq 1 ]] && act_half "$name" "$@"
  builtin kill -9 -- "-$VERB_PID"
}

# .what = one half of an act: half the files a delete would take, or a worktree git is yet to let go of
act_half() { # <name> <command…>
  local file name="$1"
  shift
  if [[ "$name" == git ]]; then
    "$@"
    for file in "$2"/.git/worktrees/*/; do [[ -e "$file/index" ]] || printf 'mid-add' >"$file/locked"; done
    return
  fi
  for file in "$@"; do [[ -d "$file" ]] && find "$file" ! -type d -print0; done | sort -z >"$fixture/half"
  head -z -n $(( ($(tr -cd '\0' <"$fixture/half" | wc -c) + 1) / 2 )) "$fixture/half" | command xargs -0 -r rm -f --
}

# .what = can this act be cut within? a delete, and the add of a worktree
act_has_half() { [[ "$1" == "rm "* || ( "$1" == "git "*" worktree "* && "$1" == *" $seat/"*"/_worktrees/"* ) ]]; } # <its line>

# .what = the verb, in a process group of its own, so a cut ends it with all it started
verb_cut() { # <the verb's words…>
  : >"$fixture/acts"
  set -m
  (
    VERB_PID="$BASHPID"
    printf '%s\n' "$VERB_PID" >"$fixture/verb.pid"
    mv() { act mv command mv "$@"; }
    rm() { act rm command rm "$@"; }
    cp() { act cp command cp "$@"; }
    tar() { act tar command tar "$@"; }
    mkdir() { act mkdir command mkdir "$@"; }
    kill() { act kill builtin kill "$@"; }
    eval "orig_$(declare -f crew_tmux)";             crew_tmux() { act tmux orig_crew_tmux "$@"; }
    eval "orig_$(declare -f grove_backup_s3_put)";   grove_backup_s3_put() { act put orig_grove_backup_s3_put "$@"; }
    eval "orig_$(declare -f grove_backup_tag_set)";  grove_backup_tag_set() { act tag orig_grove_backup_tag_set "$@"; }
    eval "orig_$(declare -f grove_backup_lay_git)";  grove_backup_lay_git() { act git orig_grove_backup_lay_git "$@"; }
    if declare -F crew_install_try >/dev/null; then
      eval "orig_$(declare -f crew_install_try)";    crew_install_try() { act install orig_crew_install_try "$@"; }
    fi
    "$@"
  ) >"$fixture/out" 2>&1 </dev/null &
  wait "$!" 2>/dev/null
  local rc=$?
  set +m
  return "$rc"
}

# .what = the acts of one run, less what differs by run and by box: for a snapshot
acts_masked() { # <tree>
  sed -E "s#$seat/.local/share/grove-freeze/acme/gadget/$1#<frozen>#g; s#$seat/git/acme/gadget/.git/worktrees/$1#<git dir>#g; s#$seat/git/acme/_worktrees/$1#<crew>#g; s#$seat/#~/#g; s#$STATE/tmp/run\.[^/]*#<scratch>#g; s#<scratch>/lay/unit\.[A-Za-z0-9]+#<scratch>/lay/unit#g; s#$STATE/marks/[0-9a-f]*#<mark>#g; s#$STATE#<engine>#g; s#grove=[^ ]*/freeze=[^/]*#<bucket>#g; s#(grove-restore\.(stage|aside))\.[0-9.]+#\1#g" "$fixture/acts"
}

# .what = a record and the files it names, each with the hash the record says? prints yes, or naught
packed_is_whole() { # <dir>
  local file
  [[ -f "$1/crew.json" ]] || return 0
  for file in contribution conversation; do
    [[ "$(sha256sum <"$1/$file.tar.gz" | cut -c1-64)" == "$(jq -r --arg f "$file" '.files[$f].sha256' "$1/crew.json")" ]] || return 0
  done
  echo yes
}
