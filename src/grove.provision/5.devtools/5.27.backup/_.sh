#!/usr/bin/env bash
######################################################################
# .what = camper's trees and home dirs back up every 3 hours, each tree one unit
#
# .why
#   - a grove holds the only copy of its unpushed work; a restore is the path back
#   - it declines off `cloud@*`: only a camp grove holds the aws identity the bucket grants
#     (`rule.require.aws-params-on-camp-groves-only`)
#   - infra owes /etc/grove/name and /etc/grove/backup.bucket; a run names the one absent
######################################################################

grove_provision_5_27_backup() {
  bundle.upgrade 5.27.backup.provision.upsert
  bundle.upgrade 5.27.backup.provision.verify
}

# .what = the files this bundle installs → "src<TAB>dst<TAB>mode" lines
# .why one list: the upsert copies exactly what the verify diffs
# .why the library is many files beside the agent: `grove.backup.sh` loads them in order, and
#   `grove.backup.pack.sh` alone is hashed into each fingerprint, so an edit to any other
#   repacks no tree
grove_provision_5_27_backup_files() {
  local dir="$GROVE_SRC/grove.provision/5.devtools/5.27.backup"
  printf '%s\t%s\t%s\n' \
    "$dir/grove-backup"                 /usr/local/lib/grove-backup/grove-backup                 755 \
    "$dir/grove.backup.sh"              /usr/local/lib/grove-backup/grove.backup.sh              644 \
    "$dir/grove.backup.pack.sh"         /usr/local/lib/grove-backup/grove.backup.pack.sh         644 \
    "$dir/grove.backup.operations.sh"   /usr/local/lib/grove-backup/grove.backup.operations.sh   644 \
    "$dir/grove.backup.lock.sh"         /usr/local/lib/grove-backup/grove.backup.lock.sh         644 \
    "$dir/grove.backup.frozen.sh"       /usr/local/lib/grove-backup/grove.backup.frozen.sh       644 \
    "$dir/grove.backup.frozen.acts.sh"  /usr/local/lib/grove-backup/grove.backup.frozen.acts.sh  644 \
    "$dir/grove.backup.frozen.back.sh"  /usr/local/lib/grove-backup/grove.backup.frozen.back.sh  644 \
    "$dir/grove.backup.snapshots.sh"    /usr/local/lib/grove-backup/grove.backup.snapshots.sh    644 \
    "$dir/grove.backup.retention.sh"    /usr/local/lib/grove-backup/grove.backup.retention.sh    644 \
    "$dir/grove.backup.tree.sh"         /usr/local/lib/grove-backup/grove.backup.tree.sh         644 \
    "$dir/grove.backup.lay.sh"          /usr/local/lib/grove-backup/grove.backup.lay.sh          644 \
    "$dir/grove-backup.service"         /etc/systemd/system/grove-backup.service                 644 \
    "$dir/grove-backup.timer"           /etc/systemd/system/grove-backup.timer                   644
}

# .what = does this tier carry the camp aws identity the bucket grants? — the one gate both phases ask
grove_provision_5_27_backup_applies() { [[ "${GROVE_ENV_SERVER:-}" == cloud@* ]]; }
