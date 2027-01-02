# F27 — a grove slug is no dox, an instance id is

## the fork

the dox scan once flagged the `grove-<org>-…-v<date>` slug shape. the slug is the grove's public name, used in every command and brief of this public repo. a scan that flags it blocks the repo's own text, and a green verdict meant little, since the slug was never the reason a box stayed private.

## taken

the slug passes the scan. the instance id (`i-<hex>`) stays flagged: it is the identifier that lets a stranger point a tool at a real box. the play `prove.dox-diff-passes-grove-slugs` clamps both: slugs exit 0, the instance id exits 1.

## rework

clean. restore the old play and the scan pattern, and re-apply the commit that dropped them.

## confidence

85%. the human decided this in the session that wrote commit `74ccbbb` ("free to publish"), and it was never written down until this entry. the human verifies this entry; an overturn is the rework above.

## where

`.play/permanent/prove.dox-diff-passes-grove-slugs.play.sh` · `dox.diff.verify` · commit `74ccbbb`
