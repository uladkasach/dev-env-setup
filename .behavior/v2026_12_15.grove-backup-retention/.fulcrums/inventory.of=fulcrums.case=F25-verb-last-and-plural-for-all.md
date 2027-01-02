# F25 — new bash functions carry a sanctioned verb, last, and a plural noun reads all

## .the fork

`rule.require.get-set-gen-verbs` asks each operation for a sanctioned verb (get · set · gen · del; as/is) and `get` to carry `One` or `All`. the bundle names its functions noun first, verb last (`grove_backup_s3_put`, `grove_backup_mark_set`), and no function in it carries `One` or `All`.

- (a) verb first with `One`/`All` (`getOneRetentionClass`), as the typescript rule reads
- (b) the bundle's form: noun first, a sanctioned verb last; a singular noun reads one (`_tag_get`), a plural reads all (`_versions_get`, `_snapshots_get`)

## .taken: (b)

a mixed library is worse than either form alone: a reader of `ops` meets ~100 functions in one form. (b) meets the rule's intent (no synonym verb, no unsanctioned `tag`, `copy`, `list`, `apply`) and keeps one form per file. the orchestrator steps keep `_step` beside the extant `grove_backup_chain_step` and `grove_backup_unit_step`.

## .rework: clean

a rename. the same bundle-wide sweep the named-args dream names would carry a form change, if the wisher prefers (a).

## .confidence: 75%

the rule is written for typescript domain operations; its bash shape is undeclared, so the translation of `One`/`All` to singular/plural is mine.

## .where

`3.3.1.blueprint.product.yield.md`, the s3 seam block note.

## .verdict

open.
