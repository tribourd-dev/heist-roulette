# Progression & Economy Implementation Plan

> **For agentic workers:** REQUIRED SUB-SKILL: Use superpowers:subagent-driven-development (recommended) or superpowers:executing-plans to implement this plan task-by-task. Steps use checkbox (`- [ ]`) syntax for tracking.
>
> **Team note:** each task is one GitHub issue (milestone *M8 Progression & economy*). Claim it, follow `CLAUDE.md`, and self-merge when it's green and up to date.

**Goal:** Payouts after every heist, crew rank from XP, cosmetic unlocks bought with cash, and a saved profile.

**Architecture:**
- `scripts/gameplay/progression.gd` (pure: payouts, XP, ranks, the unlock catalogue).
- `scripts/autoload/profile.gd` (the local save).
- The host computes payouts at the reveal (`roles.gd`) and sends each player their own lines.
- The results screen shows the summary. A Locker panel at staging buys and equips.
- Equipped cosmetics go through the host to every peer.

**Tech Stack:** Godot 4.7.2, GDScript, GUT 9.7.1.

**Spec:** `docs/superpowers/specs/2026-11-29-progression-economy-design.md`

## Global Constraints

- Cosmetic only: nothing in this plan may change a gameplay number.
- Payouts are computed only on the host; a client never decides its own payout.
- Each player's own payout lines are sent only to that player (`rpc_id`), never broadcast (objectives stay private).
- The save never crashes the game: a bad file → `profile.corrupt-<time>.json` + a fresh profile.
- The numbers and the unlock table come from the spec, in one constant block in `progression.gd`.

## Review Focus

- A player who disconnects before the reveal gets no payout and nothing is written for them.
- Rank-up across two or more ranks from one heist shows the final rank once.
- Buying with exactly enough cash works; with $1 short, it's refused.
- A save from an older version migrates; a save from a *newer* version loads without losing its unknown fields.
- Late joiners see everyone's equipped cosmetics.

---

### Task 1: Save system (#76)
**Files:** create `scripts/autoload/profile.gd` (autoload `Profile`), `tests/unit/test_profile.gd`; register the autoload in `project.godot`.
**Interfaces:** `Profile.data: Dictionary`, `Profile.load_profile(path := DEFAULT_PATH) -> void`, `Profile.save_profile() -> void`, `static Profile.migrate(d: Dictionary) -> Dictionary`, `static Profile.fresh() -> Dictionary`, `signal changed`, `Profile.warning: String` (shown on the main menu after recovering a corrupt file).
- [ ] Tests: `test_round_trip`, `test_fresh_owns_free_starters`, `test_migrate_v0_to_v1`, `test_corrupt_file_recovered`, `test_unknown_fields_kept`, `test_atomic_write_leaves_no_tmp`.
- [ ] Implement; the main menu shows `Profile.warning` when set.
- [ ] `tools/check.sh`, then the PR.

### Task 2: Payouts, rank and the summary (#77)
**Files:** create `scripts/gameplay/progression.gd`, `tests/unit/test_payouts.gd`, `tests/unit/test_progression.gd`; modify `roles.gd` (compute at the reveal, `rpc_id` each player's result), `scripts/ui/results_screen.gd` (summary), `player.gd` (rank in the name label).
**Interfaces:** `static Progression.payout(peer: int, ctx: Dictionary) -> Dictionary` (lines + total), `static Progression.xp_for(payout_total: int, won: bool) -> int`, `static Progression.rank_for(xp: int) -> int`, `static Progression.xp_for_rank(r: int) -> int`; `Profile.apply_heist(result: Dictionary) -> Dictionary` (returns the before/after rank).
- [ ] Tests from the spec's Testing section, plus the economy-sheet simulation.
- [ ] Implement; the summary appears after the reveal on the results screen.
- [ ] `tools/check.sh`, then the PR.

### Task 3: Unlocks, the Locker and synced cosmetics (#78)
**Files:** create `scripts/gameplay/unlocks.gd` (the catalogue and its rules), `scripts/ui/locker.gd`, `tests/unit/test_unlocks.gd`; modify `player.gd` (apply the mask/outfit look), `heist.gd` (van tint from the host's equip), `pause_menu.gd` (a Locker button in staging).
**Interfaces:** `static Unlocks.CATALOGUE`, `static Unlocks.can_buy(profile: Dictionary, id: String) -> String` ("" = ok, else the reason), `Profile.buy(id) -> bool`, `Profile.equip(kind, id) -> bool`; a player's `cosmetics: Dictionary` synced from their own peer.
- [ ] Tests from the spec.
- [ ] Programmer-art looks for each id (mask mesh, shape and colour; outfit tint; van tint; tool colour override in your own hands).
- [ ] `tools/check.sh`, then the PR.

## Order
1 → 2 → 3.
