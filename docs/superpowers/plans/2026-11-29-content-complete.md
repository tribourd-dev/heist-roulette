# Content Complete Implementation Plan

> **For agentic workers:** REQUIRED SUB-SKILL: Use superpowers:subagent-driven-development (recommended) or superpowers:executing-plans to implement this plan task-by-task. Steps use checkbox (`- [ ]`) syntax for tracking.
>
> **Team note:** each task is one GitHub issue (milestone *M9 Content complete*). Claim it, follow `CLAUDE.md`, and self-merge when it's green and up to date.

**Goal:** Difficulty tiers, seeded variants, four new tools, the Casino and the Armored Truck Depot, and about 30 objectives.

**Architecture:**
- Tiers and seeds are synced `heist.gd` values that the Level reads while building.
- The Level helpers apply the mirror.
- New tools are `tool_item.gd` kinds; consumables have charges.
- New obstacles are `Obstacle` subclasses.
- New targets are `Level` scripts.

**Spec:** `docs/superpowers/specs/2026-11-29-content-complete-design.md`

## Global Constraints

- `--dev-*` runs and existing tests build seed 0 on Normal, so current behaviour is the default.
- No level-specific code in `heist.gd` (from the levels spec).
- The numbers come from the spec's tables, kept in one constant block per feature.

## Review Focus

- A client joining after the host rerolled the seed builds the same layout.
- A mirrored layout keeps every obstacle reachable: the navmesh and the doorways flip together.
- A consumable thrown, then taken by a teammate before it lands, can't be used twice.
- A difficulty change mid-heist is refused.

---

### Task 1: Difficulty tiers (#85)
`heist.difficulty` (synced; Easy/Normal/Hard) and a tier sign at the van. `Difficulty.TABLE` holds the multipliers. Guards, cameras, civilians and the police timer read it, and `Progression.payout` applies the payout multiplier.
Tests: `test_difficulty.gd`.

### Task 2: Seeds and variants (#81)
`heist.seed` (synced; random on Play again, or `--seed=N`). `Level.variant_options()`, `Level.choice(name)`, and a mirror applied in every Level helper. Bank and Jewelry variants per the spec. The seed is shown at the reveal.
Tests: `test_variants.gd`.

### Task 3: New tools (part of #82, so the Casino can use them)
`keycard_cloner`, `emp`, `smoke` (consumables with `charges`), and `spreader`. The EMP and smoke effects are nodes that guards, cameras and civilians check. `KeycardDoor` and `LaserGrid` obstacles.
Tests: `test_new_tools.gd`.

### Task 4: The Casino (#82)
`scripts/levels/casino_level.gd` per the spec, with its variants and a dev run.
Tests: `test_casino.gd`.

### Task 5: The Armored Truck Depot (#83)
`scripts/levels/depot_level.gd`, the `ArmoredTruck` obstacle (spreader / driver / loud drill), and the dispatch board, with variants and a dev run.
Tests: `test_depot.gd`.

### Task 6: Objectives to ~30 (#84)
The 18 new objectives with tracker rules and tests, per-level `objective_ids()`, and sabotage tasks for the Casino and the Depot.
Tests: `test_objectives_m9.gd`.

## Order
1 → 2 → 3 → 4 → 5 → 6. Tasks 1 and 2 touch shared files, so do them first and in order. Task 6 can start once Task 5's events exist.
