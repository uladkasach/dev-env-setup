# F4 — the compressor stays gzip

## .the fork

on one 78 MB sample of a moved transcript: gzip → 19.6 MB, zstd -3 → 9.2 MB. zstd halves the bytes and runs faster.

## .taken

gzip. once segments ship only what moved, the bytes per pass fall by orders of magnitude, and the compressor's factor of two acts on a small number. zstd would add a package to every grove and a second key suffix every restore must read.

## .rework

clean: a later version may write `.tar.zst` beside the gzip reader.

## .confidence

85%. revisit if a base (which ships a tree's whole `.actors`) proves the larger cost.

## .where

`1.vision.yield.md` · `.what is awkward`
