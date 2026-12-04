# Room roles: LURE and POWER rooms Implementation Plan

> **For agentic workers:** REQUIRED SUB-SKILL: Use superpowers:subagent-driven-development (recommended) or superpowers:executing-plans to implement this plan task-by-task. Steps use checkbox (`- [ ]`) syntax for tracking. Each task is its own GitHub issue (number next to the title): claim it before you start (`gh issue edit N --add-assignee @me`), one PR per task, `Closes #N`. Tasks are independent of each other unless a task says "Blocked by".

**Goal:** the Grand Bank rooms whose lever pulls guards away or switches a defence off for a window: the lunch bell, the decaf swap, donuts, the anthem, the freezer, the flood, the server reboot, the laser switch, the breaker, and the hall and trading-floor set pieces' new pull (spec section 3b).

**Architecture:** each lever is one script under `scripts/levels/grand_bank/roles/` defining an inner class that extends `GBLever` and a `static func build(lvl)` that adds it. Existing set pieces (chandelier, SELL! bell, freezer) are extended by listening to their heist events, not by editing them, except the freezer's lure (Task 7).

**Tech Stack:** Godot 4.7.2, typed GDScript, GUT 9.7.1.

**Spec:** `docs/superpowers/specs/2026-12-03-grand-bank-vault-routes-design.md`, section 3b (the table of windows, costs, cooldowns and uses), section 2 (levers, errands, blackouts), section 8.

## Dependencies on the framework

**Blocked by** framework Task 1 (`GBRoomRoles` rows and script paths) and Task 3 (`GBLever`, `GBErrands`, `blind_cameras`, `lasers_off`, lever hazards). Consumed:

```gdscript
class GBLever extends GBSetPiece: lever_id, use_time, window, cooldown, uses, noise, checker, prompt; _apply(by); _end(); hazards(); active(); ready()
lvl.errands.send(names: Array[String], to: Vector3, seconds: float, why: String)
lvl.errands.send_nearest_along(radius: float, at: Vector3, count: int, seconds: float, why: String)
GBLever.blind_cameras(lvl, seconds); GBLever.lasers_off(lvl, seconds)
heist.heist_event (chandelier_fell, sell_bell, freezer_guard); lvl.population (operator, booth_guard, guard names in GBPopulation.GUARDS)
```

## Global Constraints

- The framework plan's global constraints apply.
- **Every lever's numbers are the spec's section 3b table, exactly**: use / window / cooldown / uses / noise / checker. Each task's test asserts them.
- Levers do nothing in the alarm (GBLever handles it; each task's test checks it once).
- Guards on errands still see: no lever blinds a guard (cameras are not guards).
- Each lever announces itself with a public banner (`I18n.pack`), so the crew always knows a lever was pulled (saboteur review, spec section 8).
- One test file per task: `tests/unit/test_gb_room_<code>.gd`. Real run: the loud route's lever steps `ok` in `--dev-vault-route-run` on seeds 0 and 2, or a `--log` run showing `lever_pulled` and the guards' positions moving.

## Review Focus

- Two levers at once (lunch bell during the breaker): both apply; blackouts extend, never stack (framework test) and errands to two places: the later errand wins for a guard on both lists (each errand task: `test_overlapping_errand`).
- A guard sent on an errand who is knocked out or tied mid-errand: stays down; no crash when the errand ends (Task 3's test).
- Play again mid-window: everything resets, guards back on routes, cameras unjammed (each task: `test_reset`).
- The lever's checker is off duty (crew scaling): the nearest on-duty guard checks instead.
- Mirrored seeds: errand points and lever spots go through `lvl._m()` (each task's placement test on seeds 0 and 1).

## Files this plan owns

`scripts/levels/grand_bank/roles/{hal_crash,caf_decaf,can_bell,trd_rush,gbr_donuts,lng_anthem,cld_cold,pmp_valve,srv_reboot,ctl_lasers,pln_breaker}.gd`; edit to `walk_in_freezer.gd` (Task 7 only); tests `tests/unit/test_gb_room_*.gd`.

---

### Task 1: The chandelier pulls the hall guards (issue #ISSUE-L1)

**Files:** Create `roles/hal_crash.gd` (listens to `chandelier_fell`); Test `tests/unit/test_gb_room_hal.gd`.
- [ ] **Step 1: Failing tests**: `test_crash_sends_hall_guards` (event `chandelier_fell` -> GuardHall and GuardFront on an errand to the crash point for 20 s), `test_not_in_alarm`, `test_reset`.
- [ ] **Step 2: Run, FAIL.** `"$G" --headless --path . -s addons/gut/gut_cmdln.gd -gdir=res://tests/unit -gselect=test_gb_room_hal.gd -gexit`
- [ ] **Step 3: Implement. Step 4: Run, PASS.**
- [ ] **Step 5: Commit** `Grand Bank hall: the chandelier's crash draws the hall guards`.

### Task 2: The decaf swap (issue #ISSUE-L2)

**Files:** Create `roles/caf_decaf.gd` (the order board, the swap, a `coffee_tray` carryable, the control-room desk drop spot); Test `tests/unit/test_gb_room_caf.gd`.
- [ ] **Step 1: Failing tests**: `test_order_window` (swap offered only bank seconds 240-300; 2 s), `test_tray_is_one_hand` (the tray takes the hand slot; it rides the dumbwaiter like a bag), `test_delivered_tray` (tray on the control-room desk, 2 s -> the operator dozes: `blind_cameras(60)`, `population.cameras_watched()` false for 60 s), `test_masked_tray_is_suspicious` (a guard seeing a masked player carry it: suspicion like loot), `test_once`.
- [ ] **Step 2-4. Step 5: Commit** `Grand Bank cafe: the decaf swap`.

### Task 3: The lunch bell (issue #ISSUE-L3)

**Files:** Create `roles/can_bell.gd`; Test `tests/unit/test_gb_room_can.gd`.
- [ ] **Step 1: Failing tests**: `test_numbers` (use 1 s, window 90, cooldown 240, uses 2, noise 15, checker GuardTea), `test_errand_list` (GuardTea, Teller, Barista, LoanOfficer, MailClerk, Trader to the canteen 90 s; the head teller and the branch manager stay), `test_overlapping_errand`, `test_reset`.
- [ ] **Step 2-4. Step 5: Commit** `Grand Bank canteen: the lunch bell`.

### Task 4: The SELL! bell's attention pull (issue #ISSUE-L4)

**Files:** Create `roles/trd_rush.gd` (listens to `sell_bell`); Test `tests/unit/test_gb_room_trd.gd`.
- [ ] **Step 1: Failing tests**: `test_bell_blinds_other_cameras` (on `sell_bell`: every camera but CamTrading and CamMezzanine jammed 20 s), `test_tea_guard_to_floor` (GuardTea errand to the trading floor 20 s), `test_not_in_alarm`.
- [ ] **Step 2-4. Step 5: Commit** `Grand Bank trading floor: the stampede draws every eye`.

### Task 5: Donut time (issue #ISSUE-L5)

**Files:** Create `roles/gbr_donuts.gd` (a `donut_box` carryable on the canteen counter, the table drop spot); Test `tests/unit/test_gb_room_gbr_donuts.gd`.
- [ ] **Step 1: Failing tests**: `test_box_on_table` (drop 2 s -> active), `test_next_two_guards_stop` (the next two guards whose route passes within 12 m each stand at the table 30 s; the third walks on), `test_once`, `test_reset`.
- [ ] **Step 2-4. Step 5: Commit** `Grand Bank guards' break room: donut time`.

### Task 6: The Founder's anthem (issue #ISSUE-L6)

**Files:** Create `roles/lng_anthem.gd` (a separate target, the sheet-music stand on the piano; the piano's tap gag in `gb_gags.gd` is untouched); Test `tests/unit/test_gb_room_lng.gd`.
- [ ] **Step 1: Failing tests**: `test_numbers` (use 5 s, window 40, cooldown 300, uses 2, noise 12, checker GuardExec), `test_gathering` (GuardExec, the Secretary and the President if in: errand to the lounge 40 s), `test_piano_tap_unchanged` (the piano's own target still plays one note).
- [ ] **Step 2-4. Step 5: Commit** `Grand Bank lounge: the Founder's anthem`.

### Task 7: Cold storage (issue #ISSUE-L7)

**Files:** Create `roles/cld_cold.gd`; Modify `scripts/levels/grand_bank/walk_in_freezer.gd` (a guard shut in stays 120 s; a thrown item landing inside within 10 m of GuardRover sends him to `investigate` it); Test `tests/unit/test_gb_room_cld.gd`.
- [ ] **Step 1: Failing tests**: `test_lure_by_throw` (item lands in the freezer, rover within 10 m -> he investigates the item), `test_shut_in_120` (shut with him inside -> out of play 120 s, then he bangs out and investigates the cold store), `test_too_far` (rover 15 m away: no lure).
- [ ] **Step 2-4. Step 5: Commit** `Grand Bank cold store: lure the rover into the freezer`.

### Task 8: Flood the gate hall (issue #ISSUE-L8)

**Files:** Create `roles/pmp_valve.gd` (a lever with `hazards()`: one spill covering the gate hall's floor); Test `tests/unit/test_gb_room_pmp.gd`.
- [ ] **Step 1: Failing tests**: `test_numbers` (use 4 s, window 45, uses 1, noise 8), `test_spill_while_active` (`lvl.set_pieces.hazards()` includes the gate hall spill while active, not after), `test_booth_guard_mops` (GuardBooth errand to the gate hall 45 s), `test_sprinting_guard_trips` (a guard sprinting through the spill trips, as SlipTrip does for players: if SlipTrip only trips players, this test asserts players only and the spec note "guards slip" is dropped in the PR).
- [ ] **Step 2-4. Step 5: Commit** `Grand Bank pump room: flood the gate hall`.

### Task 9: Reboot the camera server (issue #ISSUE-L9)

**Files:** Create `roles/srv_reboot.gd`; Test `tests/unit/test_gb_room_srv.gd`.
- [ ] **Step 1: Failing tests**: `test_numbers` (use 5 s, window 45, uses 1; noise 6 at the control room, not at the server), `test_cameras_down` (`blind_cameras(45)`), `test_operator_checks` (at the end GuardOperator investigates the server room).
- [ ] **Step 2-4. Step 5: Commit** `Grand Bank server room: reboot the cameras`.

### Task 10: The laser switch (issue #ISSUE-L10)

**Files:** Create `roles/ctl_lasers.gd`; Test `tests/unit/test_gb_room_ctl.gd`.
- [ ] **Step 1: Failing tests**: `test_numbers` (use 1 s, window 30, cooldown 60, unlimited uses), `test_laser_off` (`lasers_off(30)`: the cart hatch laser not lit for 30 s), `test_operator_sees_switch` (the switch's spot is inside GuardOperator's view at his post: `Guard.sees(spot)` true).
- [ ] **Step 2-4. Step 5: Commit** `Grand Bank control room: the vault laser's switch`.

### Task 11: The breaker (issue #ISSUE-L11)

**Files:** Create `roles/pln_breaker.gd`; Test `tests/unit/test_gb_room_pln.gd`.
- [ ] **Step 1: Failing tests**: `test_numbers` (use 3 s, window 60, uses 1, noise 10, checker GuardWing), `test_blackout` (cameras and laser dark 60 s), `test_emergency_light` (every peer: the level's `WorldEnvironment` ambient energy is ×0.4 while active, restored after; driven from the synced `active_until`).
- [ ] **Step 2-4. Step 5: Commit** `Grand Bank roof: the breaker`.

## Build order

All tasks after framework Tasks 1 and 3; any order among themselves. Task 2 benefits from the dumbwaiter (exists).

## Self-review notes

Spec 3b rows -> tasks: HAL 1, CAF 2, CAN 3, TRD 4, GBR donuts 5, LNG 6, CLD 7, PMP 8, SRV 9, CTL 10, PLN 11. Every row's numbers are in that task's `test_numbers`.
