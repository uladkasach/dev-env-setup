#!/usr/bin/env bash
######################################################################
# .what = the operations the testbound plays share
#
# .why  = the preload's stderr lines are the contract a crew reads; each play
#         that drives a variant snaps those lines through ONE mask, so a value
#         that differs per run is masked the same way in every snapshot
#
# usage:
#   source "$(dirname "${BASH_SOURCE[0]}")/play.testbound.operations.sh"
#   testbound_preload_lines_masked tmp="$TMP_ROOT" < "$TMP_ROOT/<tag>.err"
######################################################################

# .what = the preload's own stderr lines, each value that differs per run masked;
#         reads stdin; named args: tmp=<the play's temp dir>
# .why  = jest writes to stderr too; only the preload's indented lines are its contract
testbound_preload_lines_masked() {
  local tmp="${1#tmp=}"
  # one mask expression per value that differs per run, each named above its own line;
  # the names sit in `#` lines, never inline in the pipeline, so no part of them runs
  local masks=(
    # the play's own temp dir
    -e "s#$tmp#<tmp>#g"
    # process ids, and the overflow or stray-generation scope that carries one
    -e 's/pid [0-9]+/pid <n>/g' -e 's/-o[0-9]+/-o<n>/g'
    # which slot the run landed on, and that slot's cores on this box
    -e 's/test-proof-(slot|fault)[0-9]+/test-proof-\1<n>/g' -e 's/test-slot[0-9]+/test-slot<n>/g'
    -e 's/cores [0-9,-]+/cores <cpus>/g'
    # the age of a run already on the slot
    -e 's/ · [0-9]+(m[0-9]+)?s · / · <age> · /g'
    # the kernel's count of workers it reaped for ram; the count and its noun vary
    #   together, so one placeholder stands for both
    -e 's/reaped [0-9]+ workers?/reaped <workers>/; s/oom_kill [0-9]+/oom_kill <n>/'
    # this seat's uid
    -e 's#/run/user/[0-9]+#/run/user/<uid>#g' -e 's/user@[0-9]+/user@<uid>/g'
  )
  grep -E '^   (•|🌙|✋|💥) |^      (⇒|read why:|fix:)' | sed -E "${masks[@]}"
}

# .what = each ✋ or 💥 block of a bundle's output whose head line matches a pattern:
#         the head, then every deeper line under it, each value that differs per box
#         masked; reads stdin; named args: tmp=<the play's temp dir> match=<ere>
# .why  = a verify under the real HOME also prints the box's own ✔ claims, which differ
#         per box; the failure block alone is the line a play drives, so it is what is snapped
testbound_fault_block_masked() {
  local tmp="${1#tmp=}" match="${2#match=}"
  local masks=(
    # the play's own temp dir
    -e "s#$tmp#<tmp>#g"
    # a uid: this seat's, or the fake second uid a play derives from it
    -e 's/uid [0-9]+/uid <uid>/g' -e 's/user@[0-9]+/user@<uid>/g' -e 's/user-[0-9]+/user-<uid>/g'
    -e 's#/run/user/[0-9]+#/run/user/<uid>#g'
  )
  awk -v m="$match" '
    /^   (✋|💥) / { open = ($0 ~ m); if (open) print; next }
    /^      / { if (open) print; next }
    { open = 0 }
  ' | sed -E "${masks[@]}"
}
