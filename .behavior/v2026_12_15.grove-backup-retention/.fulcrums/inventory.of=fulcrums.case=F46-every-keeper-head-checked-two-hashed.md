# F46 — the proof checks every keeper's head, and hashes the bytes of two

## .the fork
the vision's proof says every keeper's bytes and stored sha match. a hash needs the bytes, so a hash of every keeper fetches the whole kept set.
- (a) fetch and hash every keeper
- (b) every keeper: its tag, its size against the list, its sha metadata present, a chain's segments whole; one tree and one chain fetched, hashed, and laid aside

## .taken
(b). (a) costs a full egress of the kept set per grove, and the bytes were hashed once already, by the admit at put time (`grove_backup_pack_admit`). what the migration can break is a tag or a place, never a byte, and (b) checks every tag and every place. the render says "keepers whole (head)" and "2 laid aside, byte for byte", so it claims no more than it checked.

## .rework
clean: one more fetch loop if the wisher wants (a).

## .confidence
80%.

## .where
blueprint `prove.grove-backup-migration-ready`.

## .verdict
best-guess, open to the wisher.
