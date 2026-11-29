# Art direction plan

> **Team note:** each task is one GitHub issue. Claim it, then follow `CLAUDE.md`: branch, GUT tests, `tools/check.sh` → `CHECK PASSED`, a PR with `Closes #N`, and self-merge when green and up to date. The rules and numbers live in the spec.

**Spec:** `docs/superpowers/specs/2026-11-29-art-direction-design.md`

**Goal:** every asset in one chunky flat-shaded, comedic style; tools and loot readable at 10 m; no role tells.

## Tasks (in order)

| Issue | Task | Depends on |
|---|---|---|
| #148 | Art foundations: palette texture, shared materials, reference board, triangle budget check | — |
| #149 | Daytime and lockdown lighting | #148 (stub OK) |
| #68 | Crew characters: proportional low-poly, boiler suit, colour band, novelty masks under the existing mask ids | #148 |
| #69 | First-person hands and held tools/loot | #148 |
| #70 | Bank environment art pass (1 m modular kit, bank palette rows) | #148, #149 |
| #118 | Jewelry store environment art pass | #70 (kit conventions) |
| #119 | VFX pass | #148 |
| #73 | UI art pass (chunky outlined type, `Palette` colours) | — |
| #117 | Asset list for 1.0, using the spec's budgets | #148 |

## Global constraints

- One shared palette texture; `mat_palette` / `mat_palette_emissive` / `mat_glass` only, unless a PR justifies another.
- Gameplay accent rows (9–10) only on tools, loot and interactables.
- Every character/animation PR answers: "Could this tell anyone who the saboteur is?"
- Shutters at the alarm are visual only.
- Budgets from the spec; `tools/check_assets.sh` enforces names, folders and LFS.
