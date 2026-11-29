---
name: existing-system-preservation
description: "Use before changing, replacing or refactoring any existing Heist Roulette system (a module, NPC, level, UI screen or save format). Trigger on: rewrite, replace, refactor, clean up, redo, migrate."
---

# Existing-system preservation

This is a built game. Improve it; don't restart it (CLAUDE.md, permanent rule 1).

1. **Inspect** the system and everything that calls it (`Grep` the public names). Note which tests cover it (`tests/unit/test_<name>.gd`).
2. **State the verified weakness** with evidence (a test, a log line, a screenshot, a `--perf` number). No evidence, no rewrite.
3. **Pin current behaviour** with regression tests before touching it.
4. **Change incrementally**, keeping public names and signals. One PR per step.
5. **Check saves**: anything in `Profile.data` keeps loading (`profile.gd` versioning and migration).
6. **Run** `tools/check.sh` plus the matching dev run (`--dev-tools-run`, `--dev-stealth-run`, `--scenario=...`).
7. **Rollback path**: the tag `baseline-2026-11-29` and small squash-merged PRs (`git revert <sha>`).
