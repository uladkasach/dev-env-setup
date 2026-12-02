# F4 — which bundle owns the NODE_OPTIONS line in ~/.zshenv

- fork: the line lives in `2.5.zsh/zshenv.sh` (its owner) and names a path `1.6.8.testbound` writes; or `1.6.8.testbound` writes a separate env file that `zshenv.sh` sources if present
- taken: the line in `zshenv.sh`, guarded on the preload file — the guarded-prepend shape that file already uses, one writer per file
- rework: clean — move one guarded line
- confidence: 65%. low because it couples two bundles by a path, and `rule.forbid.two-writers-on-one-artifact` argues for a clean split
- where: `1.vision.yield.md` `.what is awkward`
- verdict: —
