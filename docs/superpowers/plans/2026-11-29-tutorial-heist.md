# Tutorial heist plan

> **Team note:** each task is one GitHub issue. Claim it, then follow `CLAUDE.md`: branch, GUT tests, `tools/check.sh` → `CHECK PASSED`, a PR with `Closes #N`, and self-merge when green and up to date. The rules and numbers live in the spec.

**Spec:** `docs/superpowers/specs/2026-11-29-tutorial-heist-design.md`

**Goal:** a ~10-minute training heist in a practice warehouse, solo with three scripted bots or with friends; part 1 as crew, part 2 as the saboteur.

## Tasks (in order)

| Issue | Task | Depends on |
|---|---|---|
| #151 | Practice warehouse level (`training`, hidden from the picker) | — |
| #152 | Step machine + three scripted bots (host-local fake peers), co-op rules, `--dev-tutorial-run` | #151 (stub OK) |
| #153 | First-launch prompt, menu button, Skip tutorial, saved completion and one-off rewards | #152 |

#95 closes when all three are merged.

## Global constraints

- Bots use the same host requests as players.
- Every step has a way forward (hint at 20 s, skip at 60 s).
- Rewards only once.
