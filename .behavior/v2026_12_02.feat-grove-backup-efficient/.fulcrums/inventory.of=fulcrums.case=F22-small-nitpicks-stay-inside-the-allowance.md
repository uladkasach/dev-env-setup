# F22 — small nitpicks stay inside the allowance

## .the fork

four nitpicks name a cost or a gap, and each is real: the chain pack's byte range and its content-cut pipeline stay inline (r3 n1), the tar stderr grammar stays inline (r3 n2), the peer-latency flag of `network.tailnet.peers.get` has no test (r8 n1), and the `--help` blocks of eight box tools differ on an `exit:` block (r9 n1).

## .taken, why

leave them. each is a nitpick, and the stone's allowance is seven. the pipelines are one idea read once, in named functions; the flag needs a live peer to answer; the `exit:` blocks are documentation across tools this route did not write. a fix of each is a follow-up with its own diff and its own clamp.

## .rework

clean. each is a local extract or an added line.

## .confidence, why not higher

70%. the reviewers read each as in scope; a council may want the two extracts before merge.

## .where

`grove.backup.operations.sh` (`grove_backup_chain_pack`, `grove_backup_chain_cut_by_content`, `grove_backup_chain_tar_misses`) · `network.tailnet.peers.get.sh` · the box tools' `--help` blocks
