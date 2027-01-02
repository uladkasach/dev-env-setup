# F2 — an append ships as its tail alone

## .the fork

a conversation file that grew can ride whole (7.7 GB raw of `.jsonl` moved in one 3h window), or as the bytes past its last recorded length (the new lines alone).

## .taken

the tail, when three facts are true: the file's inode is the one the mark recorded, its size is at least the recorded length, and the 4 KiB before that length hash as recorded. any of the three false → the file ships whole. a fresh base re-anchors every file whole (F5).

## .rework

clean: the segment records each member as `whole` or `tail from <offset>`; a pass that ships every file whole is a valid writer of the same shape.

## .confidence

80%. the window check is a heuristic: a writer that rewrites a file in place, keeps its inode, grows it, and leaves the 4 KiB at the old length unchanged would pass it with an earlier byte changed. claude code appends to a transcript and never rewrites one in place; the residual is named, and a base bounds how long a miss could stand.

## .where

`1.vision.yield.md` · `.the contract`
