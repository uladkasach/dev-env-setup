#!/usr/bin/env bash
######################################################################
# .what = the one loader of the backup library
#
# .why the load order has one definition, and it is the list below: each file calls only the
#   files above it, but for one: the walk of a pass (`operations`) also walks the crews at cold, which
#   `frozen` knows, and runs once all of them are loaded. every consumer (the agent, the bundle's verify, each skill, each play) names
#   this file and never one of the list, so no consumer can load a file without the ones it needs
#
# usage: source grove.backup.sh
######################################################################

# .what = the engine's number: each verb of a checkout names the one it was written for, and refuses another
#   (git.tree.operations.sh reads this line before it sources the file, so it stays on a line of its own)
# .why a number, never a digest: an engine one deploy behind runs the same verbs well. it goes up only where
#   a function the verbs call changes what it takes, prints, or does
GROVE_BACKUP_ENGINE_NUMBER=2

_grove_backup_lib_dir="$(dirname "$(readlink -f "${BASH_SOURCE[0]}")")"

# a failed source stops the chain, and the loader returns that failure, so a consumer's guard fires
# shellcheck source=./grove.backup.pack.sh
source "$_grove_backup_lib_dir/grove.backup.pack.sh" \
  && source "$_grove_backup_lib_dir/grove.backup.operations.sh" \
  && source "$_grove_backup_lib_dir/grove.backup.lock.sh" \
  && source "$_grove_backup_lib_dir/grove.backup.frozen.sh" \
  && source "$_grove_backup_lib_dir/grove.backup.snapshots.sh" \
  && source "$_grove_backup_lib_dir/grove.backup.retention.sh" \
  && source "$_grove_backup_lib_dir/grove.backup.tree.sh" \
  && source "$_grove_backup_lib_dir/grove.backup.lay.sh"
_grove_backup_lib_rc=$?

unset _grove_backup_lib_dir
_grove_backup_lib_status=$_grove_backup_lib_rc
unset _grove_backup_lib_rc
return "$_grove_backup_lib_status"
