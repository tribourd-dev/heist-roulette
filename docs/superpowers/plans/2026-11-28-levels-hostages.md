# Levels + Hostages Implementation Plan

> **For agentic workers:** REQUIRED SUB-SKILL: Use superpowers:subagent-driven-development (recommended) or superpowers:executing-plans to implement this plan task-by-task. Steps use checkbox (`- [ ]`) syntax for tracking.
>
> **Team note:** each task is one GitHub issue (milestone *M5 Levels + hostages*). Claim it, then follow `CLAUDE.md`: branch, GUT tests, `tools/check.sh` → `CHECK PASSED`, a PR with `Closes #N`, and self-merge when it's green and up to date. **Depends on** says what must be merged first. "Stub OK" means you can start against the stated interface.

**Goal:**
- Level content leaves `heist.gd`: a `Level` script per target, and the host picks the target at a job board by the van.
- Civilians who witness and panic.
- Hostages that silence witnesses and buy police time.
- The Jewelry Store as a second playable target.

**Architecture:**
- `heist.gd` keeps the generic rules and owns one child `Level` node, built from `Levels.ALL[level_id]`.
- Obstacles become small interaction-provider scripts in `scripts/gameplay/obstacles/`.
- Civilians are host-simulated NPCs synced like guards.
- Hostage state lives in a `hostages.gd` node next to `restraints.gd`, and reuses its hold-action protocol.

**Tech Stack:** Godot 4.7.2, GDScript (typed), Godot high-level multiplayer, GUT 9.7.1.

**Spec:** `docs/superpowers/specs/2026-11-28-levels-hostages-design.md`. The rules and numbers live there.

## Global Constraints

- Host-authoritative: every civilian state change, grab, tie, untie, drag and hostage-area bonus is decided on the host. A player's own movement stays owned by their peer; this includes a dragged tied player.
- Adding a level = one `scripts/levels/<id>_level.gd` plus one line in `Levels.ALL`. No level-specific code in `heist.gd`.
- Level nodes have deterministic names, so code-built synchronizers match on every peer after a rebuild.
- The street, van, tool rack and green zone are shared by every level.
- Numbers (from the spec):

  | What | Value |
  |---|---|
  | Civilian vision | 9 m, 70° cone, line of sight |
  | Witness meter | 1.5 s to fill |
  | Civilian run speed | 4.0 m/s |
  | Grab civilian | 0.5 s, follows 1.2 m behind |
  | Tie / untie civilian | 3 s, one person |
  | Drag speed | 3.4 m/s (carry speed), uses the hand slot |
  | Hostage bonus | +10 s each, first time in the area only, cap +30 s per heist; untie in the area −10 s, once each |
  | Jewelry gate | bolt cutters 2 s quiet; climb 4 s, noise radius 12 m |
  | Display case | glass cutter 3 s quiet; smash 1 s → alarm |
  | Jewelry safe | drill 8 s; manager keyholder 15 s (grab trips the alarm) |

## Review Focus

- **Level swap with a client connected**: after the host switches the job twice, the client's guards and loot still sync. Test: `test_level_swap_keeps_node_names`.
- **Join during staging after a swap**: a late joiner must build the current level, not the bank. Covered by the smoke test, with `--level=jewelry` on the host.
- **Releasing a running witness**: if you grab a running civilian and let go, they must go back to running, not idle. Test: `test_release_running_civilian_runs_again`.
- **Bonus abuse**: moving the same hostage in and out of the area must count once. Test: `test_hostage_bonus_counts_once`.
- **Dragging a tied player who disconnects**: the dragger must get their hand slot back. Test: `test_drag_target_disconnect_frees_hand`.

---

### Task 1: Level framework (#53)

**Files:**
- Create: `scripts/levels/level.gd`, `scripts/levels/levels.gd`, `scripts/levels/bank_level.gd`, `scripts/gameplay/obstacles/{vault_door,security_panel,locked_door}.gd`, `scripts/gameplay/job_board.gd`
- Modify: `scripts/gameplay/heist.gd` (layout, obstacles and data move out), `scripts/gameplay/sabotage_tasks.gd` (reads from the level), `scripts/autoload/network.gd` (`--level=ID`)
- Test: `tests/unit/test_levels.gd`, `tests/unit/test_network.gd`; existing tests must pass unchanged, except for paths (`Level/VaultDoor` …)

**Interfaces (produces):**
- `class_name Level extends Node3D`: `var id: String`, `var display_name: String`, `func build() -> void`, `func brief() -> Array[String]`, `func spawn_points() -> Array[Vector3]`, `func hostage_area() -> AABB`, `func civilians() -> Array[Dictionary]` (`{name, pos, wander: Array[Vector3], keyholder: String}`; `""` = none), `func sabotage_tasks() -> PackedStringArray`, `func objective_ids() -> Array[String]`.
- `Levels.ALL: Dictionary` (id → script), `Levels.ORDER: Array[String]`, `static func next_id(id: String) -> String`.
- `heist.level_id: String` (synced), `heist.get_level() -> Level`, `heist.set_level(id: String) -> void` (host, staging only).
- Obstacle scripts join `interaction_providers` and emit through `heist.heist_event` with the same kinds and payloads as today.

- [ ] Write `test_levels.gd`: `test_every_level_builds`, `test_positions_on_floor`, `test_brief_not_empty`, `test_names_unique`, `test_next_id_wraps`, `test_set_level_only_in_staging`, `test_level_swap_keeps_node_names`. Add `test_parse_level` to `test_network.gd`.
- [ ] Move the bank out of `heist.gd` into `bank_level.gd` and the obstacle scripts. Run `tools/test.sh`: all old tests pass.
- [ ] Add the job board (a Label3D plus an interact target `job_board` at about (-1.3, 1.2, 9.2), beside the brief board). Host in staging: "Next job: <name>". On a swap, every peer rebuilds the level, then players respawn and tools reset.
- [ ] Add `--level=ID` (host) to `parse_dev_args`, and to the CLAUDE.md and README tables.
- [ ] `tools/check.sh` → `CHECK PASSED`. Check that `--dev-heist-run` and `--dev-tools-run` give the same output as on main. Commit.

**Depends on:** #52 (this spec). Merge it before Tasks 2–4 touch levels.

### Task 2: Civilians (#54)

**Files:**
- Create: `scripts/gameplay/civilian.gd`
- Modify: `scripts/levels/bank_level.gd` (two customers in the hall, plus the teller as a keyholder civilian), `scripts/gameplay/teller.gd` (folds into `civilian.gd`, or extends it with `keyholder = "vault"`)
- Test: `tests/unit/test_civilian.gd`; `test_teller.gd` keeps passing

**Interfaces:**
- Consumes: `Level.civilians()`, `heist.get_visible_players()`, `heist.raise_alarm(reason, by)`, guards from the level.
- Produces: `class_name Civilian extends CharacterBody3D`; `enum CState { IDLE, WITNESS, RUN, PANIC, HELD, TIED }`; synced `cstate`, `witness`, `net_position`, `net_yaw`, `escorted_by`; `func is_acting(peer: int) -> bool` (on heist: carrying something, or mid-interaction or hold action); `func set_held(by: int) -> void`, `func set_tied(t: bool) -> void`; heist event `civilian_reported {civilian}`.

- [ ] Write tests: `test_idle_ignores_empty_handed_crew`, `test_witness_fills_when_crew_acts`, `test_lost_sight_drains`, `test_run_to_guard_raises_alarm`, `test_alarm_panics_every_state`, `test_grab_cancels_report`, `test_release_running_civilian_runs_again`, `test_no_witness_during_alarm`.
- [ ] Implement `civilian.gd` per the spec's state table. Use NetInterp on clients, like guards.
- [ ] Make the teller a keyholder civilian, with M4 behaviour unchanged (`test_teller.gd` passes).
- [ ] `--shot` of the bank hall with civilians, for the PR. `tools/check.sh` → `CHECK PASSED`. Commit.

**Depends on:** #53. Stub OK: develop against a test level that returns `civilians()`.

### Task 3: Hostages (#55)

**Files:**
- Create: `scripts/gameplay/hostages.gd` (group `hostages`, an interaction provider)
- Modify: `scripts/gameplay/civilian.gd` (held/tied hooks), `scripts/gameplay/restraints.gd` (a `dragged_by` for tied players), `scripts/gameplay/player.gd` (a dragged tied player follows `dragged_by`; drag uses the hand slot), `scripts/gameplay/heist.gd` (a generic `add_police_time(seconds)`), `scripts/levels/bank_level.gd` (the hostage area behind the counter, plus a floor decal), `scripts/gameplay/sabotage_tasks.gd` (the untie-a-hostage task on every level)
- Test: `tests/unit/test_hostages.gd`

**Interfaces:**
- Consumes: `Civilian.set_held/set_tied`, `Level.hostage_area()`, the restraints hold protocol (`request_action_start(kind, target_id)` / `request_action_end()`).
- Produces: hold kinds `grab_civ`, `tie_civ`, `untie_civ`, `drag` (targets `civ:<name>` and `player:<id>`); synced `hostage_bonus: float`; `heist.add_police_time(s: float) -> void`; events `hostage_tied {by, civilian}`, `hostage_untied {by, civilian}`, `hostage_bonus {seconds}`.

- [ ] Write tests: `test_tie_civilian_takes_3s_one_person`, `test_untie_civilian_runs_or_flees`, `test_drag_uses_hand_slot`, `test_hostage_bonus_10s_cap_30`, `test_hostage_bonus_counts_once`, `test_untie_in_area_removes_10s_once`, `test_tied_player_follows_dragged_by`, `test_tied_player_adds_no_time`, `test_drag_target_disconnect_frees_hand`.
- [ ] Implement per the spec's Hostages section.
- [ ] `tools/check.sh` → `CHECK PASSED`. Commit.

**Depends on:** #54.

### Task 4: Jewelry Store (#56)

**Files:**
- Create: `scripts/levels/jewelry_level.gd`, `scripts/gameplay/obstacles/{display_case,chained_gate,safe}.gd`
- Modify: `scripts/levels/levels.gd` (register it), `scripts/gameplay/loot_bag.gd` (a `light` flag: no slowdown, sprint allowed), `scripts/gameplay/objectives.gd` (`jewel_runner` loyal, `case_smasher` chaos, plus a per-level filter), `scripts/gameplay/game.gd` / `dev_tools_run.gd` (`--dev-heist-run` follows the level's scripted steps)
- Test: `tests/unit/test_jewelry.gd`

**Interfaces:**
- Consumes: `Level`, the obstacle provider pattern from Task 1, `Civilian` with `keyholder = "safe"` from Task 2, `hostage_area()` from Task 3.
- Produces: level id `"jewelry"`; events `gate_cut`, `gate_climbed`, `case_cut`, `case_smashed`, `safe_drilled`, `safe_opened_by_keyholder`.

- [ ] Write tests: `test_gate_cutters_quiet`, `test_gate_climb_makes_noise`, `test_case_cutter_quiet`, `test_case_smash_trips_alarm`, `test_light_bags_dont_slow`, `test_safe_needs_drill`, `test_manager_opens_safe_in_15s`, `test_jewelry_brief_and_tasks`.
- [ ] Build the layout from the spec diagram: 6 cases, office with the safe and panel, the stock room as the hostage area, 2 cameras, 1 guard, 2 clerks, 3 customers, 2 window-shoppers, and the manager.
- [ ] Run a 3-player headless check with `--level=jewelry` and a windowed `--shot` for the PR. `tools/check.sh` → `CHECK PASSED`. Commit.

**Depends on:** #53. Stub OK for civilians and hostages until #54 and #55 merge. Keep the layout and obstacles first, and add the manager and the stock room once those land.

## Order

Task 1 first. Then Tasks 2 and 4 can run in parallel (different files). Task 3 comes after Task 2. Close epic #58 when its exit criteria hold.
