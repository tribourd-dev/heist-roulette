# Movement Guard Implementation Plan

> **For agentic workers:** REQUIRED SUB-SKILL: Use superpowers:subagent-driven-development (recommended) or superpowers:executing-plans to implement this plan task-by-task. Steps use checkbox (`- [ ]`) syntax for tracking.

**Goal:** The host notices impossible movement from a client and ignores that player's actions for 2 s (#255).

**Architecture:** Pure allowance logic in `MoveGuard` (static functions, like `HoldGate`). A host-only `MoveWatch` node, a child of the heist, feeds it each remote player's synced position once per physics frame. `heist.move_ok(sender)` gates every action RPC and the two position-only effects (securing loot in the van, the getaway).

**Tech Stack:** Godot 4.7.2, GDScript, GUT 9.7.1.

**Spec:** `docs/superpowers/specs/2026-11-29-movement-guard-design.md`

## Global Constraints

- `MAX_SPEED := 9.0`, `RESERVE := 4.0`, `PAUSE := 2.0`, `GRACE := 3.0`; horizontal (XZ) distance only.
- Fell off the map: stored `pos.y < -5.0` → accept and re-baseline.
- Host's own player (`multiplayer.get_unique_id()`) and tutorial bots (`Network.is_bot`) are never checked.
- No new RPC, so no `PROTOCOL_VERSION` change. No player-facing text (log lines only, no `tr()`).
- New logic in its own scripts; `heist.gd` gets only hooks. Don't touch `game.gd`.
- Tabs, typed GDScript, `##` doc comment at the top of each new script; commit `.uid` files with their scripts.
- `tools/check.sh` must print `CHECK PASSED`.

## Review Focus

1. **A long gap between updates (lost packets, frozen host), then a burst:** honest movement over the gap is not flagged. Pinned in Task 1 (`test_long_gap_allows_its_distance`).
2. **Standing still for a long time, then teleporting:** a still player's updates still arrive (the synchronizer sends on every sync interval), so `t` stays fresh and the teleport is flagged. Pinned in Task 2 (`test_still_player_then_teleport_flags`).
3. **Restart while a client is far from spawn:** the respawn jump arrives up to a round trip later and must not flag. Pinned in Task 2 (`test_restart_grace_covers_the_respawn`).
4. **A player leaves and rejoins with a new peer id, or Play again:** no stale pause or baseline carries over. Pinned in Task 2 (`test_forget_and_reset`).
5. **A paused carrier stands in the van:** the bag secures after the pause, not never. Pinned in Task 3 (`test_paused_carrier_secures_after_the_pause`).

---

### Task 1: `MoveGuard` allowance logic

**Files:**
- Create: `scripts/gameplay/move_guard.gd` (`class_name MoveGuard extends RefCounted`)
- Test: `tests/unit/test_move_guard.gd`

**Interfaces:**
- Produces:
  - `static func step(state: Dictionary, pos: Vector3, now: float) -> bool` (true = violation; mutates `state` = `{pos, t, allowance, paused_until, grace_until}`; empty dict = first update)
  - `static func paused(state: Dictionary, now: float) -> bool`
  - `static func grace(state: Dictionary, now: float) -> void` (sets `grace_until = now + GRACE`; works on an empty dict too)
  - consts `MAX_SPEED`, `RESERVE`, `PAUSE`, `GRACE`

- [ ] **Step 1: Write the failing tests** in `tests/unit/test_move_guard.gd`. Helper `_walk(s, from, dir, speed, dt, n, t0) -> bool` feeds n steps and returns whether any flagged.

```gdscript
func test_first_update_is_a_baseline()      # step({}, (50,0,50), 10.0) == false
func test_teleport_flags_and_pauses()       # baseline (0,0,0)@10.0; step (10,0,0)@10.033 == true; paused @11.9 true; @12.1 false
func test_one_teleport_one_pause()          # after the flag, a normal step from the new spot (0.2 m @+0.033) == false
func test_fast_run_flags_honest_sprint_doesnt()  # 15 m/s, 30 steps of 1/30 s -> flags; 8.5 m/s for 300 steps -> never
func test_burst_fits_the_reserve()          # 0.4 s of 7 m/s sprint (2.8 m) in one step with dt 0.0 after a fresh baseline -> false
func test_long_gap_allows_its_distance()    # baseline @10.0, then 14 m @12.0 (2 s at 7 m/s) -> false; 25 m @12.0 instead -> true
func test_vertical_is_ignored()             # (0,0,0) -> (0,-30,0) in one step -> false
func test_fell_off_the_map_rebaselines()    # stored pos y=-12, next (0,1,2) 40 m away -> false
func test_grace_accepts_any_jump()          # grace(s, 10.0); 60 m jump @11.0 -> false; @13.5 a 60 m jump -> true
func test_drag_speed_is_honest()            # Hostages.DRAG_SPEED * 1.3 for 300 steps -> never flags
```

- [ ] **Step 2: Run, expect failures** (`MoveGuard` not found).
Run: `source tools/lib.sh; "$(godot_bin)" --headless --path . -s addons/gut/gut_cmdln.gd -gtest=res://tests/unit/test_move_guard.gd -gexit`

- [ ] **Step 3: Implement `move_guard.gd`.** Follow the spec's `step` algorithm exactly. Step 2: `allowance = min(RESERVE, allowance) + (now - t) * MAX_SPEED`. Grace and fell-off checks come before spending. On violation: `paused_until = now + PAUSE`, then `allowance = RESERVE`. Always store `pos` and `t` last.

- [ ] **Step 4: Run, expect PASS.**

- [ ] **Step 5: Commit** `move_guard.gd`, `.uid` and the test: "MoveGuard: movement allowance for #255".

---

### Task 2: `MoveWatch` host node

**Files:**
- Create: `scripts/gameplay/move_watch.gd` (no `class_name`: heist preloads it, avoiding the global-class-cache problem)
- Modify: `scripts/gameplay/heist.gd`: `_ready` (create the child), `reset_state()` (reset), every `_respawn_players.rpc()` call site (~1097, ~1380, ~1391) plus `_load_level` (`grace_all`), the `Network.player_disconnected` hook (`forget`)
- Test: `tests/unit/test_move_watch.gd`

**Interfaces:**
- Consumes: `MoveGuard.step / paused / grace`
- Produces (on the `MoveWatch` node, held as `heist._move_watch`):
  - `func observe(peer: int, pos: Vector3, now: float) -> void`: one `MoveGuard.step`; on violation, print `[move-guard] peer %d moved %.1f m in %.2f s: actions paused`
  - `func is_paused(peer: int, now := -1.0) -> bool` (`now < 0` → `Time.get_ticks_msec() / 1000.0`)
  - `func grace_all(now := -1.0) -> void` (every known peer, and any peer seen later during that window: store `_grace_until_all`)
  - `func forget(peer: int) -> void`, `func reset() -> void`
  - `heist.move_ok(sender: int) -> bool`: true if `sender == multiplayer.get_unique_id()`, `Network.is_bot(sender)`, or not paused

Runtime wiring (host only, `multiplayer.is_server()`): in `_physics_process`, for each `heist.get_players()` remote player not yet hooked, connect its `$Sync.synchronized` to mark the peer dirty (and call `MoveGuard.grace` for it: a fresh body). Then call `observe` once per dirty peer with `player.net_position`, and clear the dirty set.

- [ ] **Step 1: Write the failing tests** (`HeistScript.new()` + `add_child_autofree`, as in `test_rpc_validation.gd`; drive `heist._move_watch.observe` with explicit times):

```gdscript
func test_teleport_pauses_then_recovers()       # observe CLIENT (0,0,0)@10, (10,0,0)@10.033; is_paused(CLIENT, 11.0) true; (CLIENT, 12.2) false
func test_still_player_then_teleport_flags()    # 300 updates at the same spot every 1/30 s, then a 10 m jump -> paused
func test_restart_grace_covers_the_respawn()    # baseline far away; grace_all(20.0); 40 m jump @22.5 -> not paused
func test_forget_and_reset()                    # pause CLIENT; forget(CLIENT) -> not paused; pause again; heist.reset_state() -> not paused
func test_move_ok_trusts_host_and_bots()        # move_ok(host id) and a bot id true while their state is "paused"; a paused CLIENT false
```

- [ ] **Step 2: Run, expect failures.**
- [ ] **Step 3: Implement `move_watch.gd` and the heist hooks.**
- [ ] **Step 4: Run, expect PASS**, plus `tools/test.sh` (no regressions from the new child in heist).
- [ ] **Step 5: Commit** "MoveWatch: the host feeds MoveGuard and pauses actions (#255)".

---

### Task 3: Gate actions and position-only effects

**Files:**
- Modify: `scripts/gameplay/heist.gd`: `hold_ok` (first line, before the `time <= 0` shortcut: `if not move_ok(sender): return false`), `_record_start` (return if not `move_ok`), the van securing loop (~1140: `and move_ok(item.carried_by)`), `_escape` (~1167: skip paused players)
- Modify: `request_action_start` in `scripts/gameplay/hostages.gd`, `restraints.gd`, `takedowns.gd`, `teller.gd`, `weapons.gd`: return early if `not heist.move_ok(sender)` (each already resolves its heist and sender; reuse those)
- Test: `tests/unit/test_move_guard_gates.gd`

**Interfaces:**
- Consumes: `heist.move_ok(sender)`, `heist._move_watch.observe`

- [ ] **Step 1: Write the failing tests:**

```gdscript
func test_paused_client_fails_hold_ok_even_for_instant_actions()  # pause CLIENT; hold_ok(CLIENT, "x", 0.0) false
func test_paused_client_cannot_start_a_hold()                     # pause; request_hold_start path (_record_start) leaves _hold_starts empty
func test_paused_carrier_secures_after_the_pause()                # carrier in van zone, paused -> bag not secured on _physics_process; after PAUSE -> secured
func test_paused_player_misses_the_getaway()                      # two free players in the van zone, one paused -> escaped_ids excludes them
func test_every_action_entry_checks_move_ok()                     # source grep: hold_ok and _record_start bodies, each of the 5 request_action_start, the securing loop and _escape contain "move_ok("
```

For the time-dependent tests, give `move_ok` an optional `now := -1.0` passed through to `is_paused`, or pause via `observe` with times relative to `Time.get_ticks_msec() / 1000.0`. The builder picks.

- [ ] **Step 2: Run, expect failures.**
- [ ] **Step 3: Add the gates.**
- [ ] **Step 4: Run `tools/test.sh`, expect all PASS** (the dev runs and the existing take, restraint and hostage tests act as the host, so they stay exempt).
- [ ] **Step 5: Commit** "Gate actions, van securing and the getaway on MoveGuard (#255)".

---

### Task 4: Docs, real runs, check, PR

**Files:**
- Modify: `docs/qa/rpc-audit.md` (movement row in the shared properties; replace "Not covered" with the movement guard and its limits: scouting, going silent then jumping, wall-clipping)
- Modify: `docs/KNOWN_ISSUES.md` (K15 row: movement follow-up done)

- [ ] **Step 1: Update both docs.**
- [ ] **Step 2: Two-instance teleport probe** (temporary `game.gd` patch as in K15, restored afterwards; `--start-heist-in=6 --seed=0 --difficulty=easy`): the client teleports 10 m to the office door, then holds E honestly at once. Expected: host prints `[move-guard] peer … moved` and the door stays shut. After 2.5 s an honest hold opens it ("office door broken open"). Restore `game.gd` and check `git diff --stat scripts/gameplay/game.gd` is empty.
- [ ] **Step 3: Honest run:** host `--start-heist-in=6` plus a client `--bot --log` for 60 s, with a restart in the middle (host `--dev-…` is not needed; trigger a restart through the probe patch if simpler). Expected: no `[move-guard]` line in either log.
- [ ] **Step 4: `git checkout -- project.godot`; `tools/check.sh`** → `CHECK PASSED`.
- [ ] **Step 5: Independent review** (`qa-reviewer` agent on the branch diff); fix findings, retest.
- [ ] **Step 6: Commit, push, `gh pr create`** with `Closes #255`; merge only when CI is green and the branch is up to date with `main`.
