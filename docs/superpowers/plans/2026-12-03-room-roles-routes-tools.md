# Room roles: ROUTE and TOOL rooms Implementation Plan

> **For agentic workers:** REQUIRED SUB-SKILL: Use superpowers:subagent-driven-development (recommended) or superpowers:executing-plans to implement this plan task-by-task. Steps use checkbox (`- [ ]`) syntax for tracking. Each task is its own GitHub issue (number next to the title): claim it before you start (`gh issue edit N --add-assignee @me`), one PR per task, `Closes #N`. Tasks are independent of each other unless a task says "Blocked by".

**Goal:** the Grand Bank rooms that open a way in, a shortcut or a loot route, or hold a tool for a crew that brought the wrong one: the bag drop, the delivery window, the tube station, the appointment desk, the barrel ramp, the bridge rope, the news chopper, the counterweights, lost property, the builders' kit, the pallet jack, the stores' cutters and the armoury (spec section 3c).

**Architecture:** one script per room under `scripts/levels/grand_bank/roles/` with `static func build(lvl)`. Tools found on site are the van's own tool items (`tool_item.gd`, `Tools.DEFS`) placed in the level; new item kinds (pallet jack, spare radio, flare) are carryables in the room's script. Geometry changes (the barrel ramp) touch the shared room table and are isolated in one task.

**Tech Stack:** Godot 4.7.2, typed GDScript, GUT 9.7.1, `ApproachCheck`, `--dev-route-run`.

**Spec:** `docs/superpowers/specs/2026-12-03-grand-bank-vault-routes-design.md`, section 3c, section 6 (the manual on the tray and in the tubes), section 8.

## Dependencies on the framework

**Blocked by** framework Task 1 (`GBRoomRoles` rows and paths). Task 13 (ARM) is also blocked by framework Task 2 (`cuff_keys` pass). Task 9 (SEC) is consumed by framework Task 10 (the confiscated manual goes to the tray at `GBRoomRoles.spot(lvl, "SEC")`), but neither blocks the other. Consumed:

```gdscript
GBRoomRoles.spot(lvl, code); lvl.choice(name, count); lvl.hoist (LootLift: per_storey, gates "hoist_gate", "hoist_gate_b1")
lvl._add_scripted_obstacle(...); heist.make_noise(point, radius); lvl.keyring.give(id, by)
GBWaysIn.approaches(); GBRoutes.layer_routes(); ApproachCheck.blocked_leg(lvl, approach)
```

## Global Constraints

- The framework plan's global constraints apply.
- Every new path is proven walkable by `ApproachCheck` on seeds 0, 1, 2, 7 and keeps `--dev-route-run` at `done: 12/12` (or 13/13 after Task 5).
- Loot rules stay the heist's: nothing here secures a bag except through the heist's own securing (Task 7 adds one public wrapper, the only `heist.gd` edit in this plan).
- Tools on site are ordinary tool items: they reset on Play again and count for `tool_master`.
- One test file per task: `tests/unit/test_gb_room_<code>.gd`.

## Review Focus

- Throwing or dropping things where the new routes lead (the skip, the tube, the chopper's winch): an item that misses lands somewhere reachable (`Reach`), never inside geometry (Tasks 1, 3, 7: `test_missed_item_reachable`).
- The cart and the new shortcuts: the gold cart can't be pushed into the barrel ramp's crawl or down the bridge rope (Tasks 5, 6: `test_no_cart`).
- Mirrored layouts for new geometry (Task 5 runs `ApproachCheck` on seeds 1 and 7).
- A client riding or using the new routes: movement is the player's own; the host only decides gates and items (Task 6's rope slide test runs the slide on a non-host peer's player).
- Play again after the chopper has come, the rope is tied, the counterweights are loaded: all reset (each task's `test_reset`).

## Files this plan owns

`scripts/levels/grand_bank/roles/{pgc_skip,bay_delivery,tub_station,sdr_desk,cel_ramp,gal_rope,hel_chopper,coi_counterweight,sec_lost_property,ren_kit,pls_jack,str_cutters,arm_locker}.gd`; edits to `tube_network.gd` (Task 3), `grand_bank_rooms.gd`, `gb_ways_in.gd`, `gb_routes.gd` (Task 5 only), `heist.gd` (Task 7: one public wrapper), `loot_lift.gd` (Task 8 only if `per_storey` isn't settable at runtime), `docs/ASSET_MANIFEST.md` (each task's placeholder entries); tests `tests/unit/test_gb_room_*.gd`.

---

### Task 1: Pigeon Court's bag drop (issue #ISSUE-R1)

**Files:** Create `roles/pgc_skip.gd` (a skip in the lane 4 m from the van's back door, and a soft-landing catch volume under the court); Test `tests/unit/test_gb_room_pgc.gd`.
- [ ] **Step 1: Failing tests**: `test_bag_lands_in_skip` (a bag thrown from the storey-1 and storey-2 balconies over the court comes to rest inside the skip's AABB 2 x 1 x 1.2 m), `test_soft_landing` (no impact noise from a bag landing in the skip), `test_skip_near_van` (skip centre within 4.5 m of `GBWaysIn.VAN`), `test_missed_item_reachable`.
- [ ] **Step 2: Run, FAIL.** `"$G" --headless --path . -s addons/gut/gut_cmdln.gd -gdir=res://tests/unit -gselect=test_gb_room_pgc.gd -gexit`
- [ ] **Step 3: Implement. Step 4: Run, PASS.**
- [ ] **Step 5: Commit** `Grand Bank Pigeon Court: the bag drop`.

### Task 2: The armoured-car delivery window (issue #ISSUE-R2)

**Files:** Create `roles/bay_delivery.gd` (host node); Test `tests/unit/test_gb_room_bay.gd`.
- [ ] **Step 1: Failing tests**: `test_delivery_by_choice` (`delivery` 1 or the delivery night: at bank second 420 the car docks: both hoist gates open 120 s, then shut unless something is in the way), `test_no_delivery` (`delivery` 0 and another night: nothing), `test_banner` (a public banner when it docks), `test_reset`.
- [ ] **Step 2-4. Step 5: Commit** `Grand Bank bay: the delivery window`.

### Task 3: A tube station in the vault lobby (issue #ISSUE-R3)

**Files:** Modify `scripts/levels/grand_bank/tube_network.gd` (a station at the B1 vault lobby; small tools and the manual may be posted); Create `roles/tub_station.gd` only if the station needs its own builder; Test `tests/unit/test_gb_room_tub.gd`.
- [ ] **Step 1: Failing tests**: `test_vault_lobby_station` (`TubeNetwork.route("tube_exchange", "vault_lobby")` is a valid path), `test_small_tools_post` (lockpicks, laptop, jammer, keycard cloner and the manual can be posted; the drill and loot bags over the light limit can't), `test_missed_item_reachable` (wrong room: the item arrives at a reachable station).
- [ ] **Step 2-4. Step 5: Commit** `Grand Bank tubes: send tools down to the vault lobby`.

### Task 4: The appointment desk escort (issue #ISSUE-R4)

**Files:** Create `roles/sdr_desk.gd` (the booking desk; the vault clerk becomes an escort, like the manager's keyholder walk in `teller.gd`); Test `tests/unit/test_gb_room_sdr.gd`.
- [ ] **Step 1: Failing tests**: `test_book_unmasked` (6 s, unmasked only, clerk at work), `test_escort_opens_day_gate` (the clerk walks to the day gate with the booker within 4 m and opens it; event `keyholder_opened`), `test_escort_breaks` (the booker masks up or goes more than 8 m away: the clerk goes back to her desk), `test_grabbing_clerk_alarms` (as the head teller).
- [ ] **Step 2-4. Step 5: Commit** `Grand Bank deposit reception: book a viewing, get walked to the day gate`.

### Task 5: The barrel ramp (issue #ISSUE-R5)

**Files:** Modify `scripts/levels/grand_bank/grand_bank_rooms.gd` (the crawl's gap), `gb_ways_in.gd` (a crawl link), `gb_routes.gd` (`layer_routes()`: a layer-2 skip "barrel_ramp"); Create `roles/cel_ramp.gd` (the hatch and the dressing); Test `tests/unit/test_gb_room_cel.gd`. Load `level-validation` before starting.
- [ ] **Step 1: Failing tests**: `test_crawl_walkable` (ApproachCheck along cellar -> crawl -> tunnel on seeds 0, 1, 2, 7), `test_crouch_only` (a standing capsule is blocked), `test_no_cart`, `test_existing_routes_still_clear` (every `approaches()` path still walkable).
- [ ] **Step 2-4.** Real run: `--dev-route-run --level=grand_bank --seed=0` and `--seed=7` both `done`.
- [ ] **Step 5: Commit** `Grand Bank cellar: the barrel ramp into the old tunnel`.

### Task 6: The bridge rope (issue #ISSUE-R6)

**Files:** Create `roles/gal_rope.gd`; Test `tests/unit/test_gb_room_gal.gd`.
- [ ] **Step 1: Failing tests**: `test_tie_once` (3 s, once; event `rope_tied`), `test_slide` (any player: 2 s slide from the bridge to the hall floor, landing noise 4 m; a non-host peer's player moves itself), `test_one_way` (no climb back up), `test_hands_full_ok_no_cart` (a bag in hand slides; the cart can't), `test_reset`.
- [ ] **Step 2-4. Step 5: Commit** `Grand Bank gallery: the bridge rope`.

### Task 7: The news chopper (issue #ISSUE-R7)

**Files:** Create `roles/hel_chopper.gd` (the flare, the chopper's placeholder, the winch); Modify `scripts/gameplay/heist.gd` (`func secure_elsewhere(bag, by: int, bonus: float) -> void`, a public wrapper over `_secure` that adds the style bonus; one function); Test `tests/unit/test_gb_room_hel.gd`.
- [ ] **Step 1: Failing tests**: `test_flare_calls_chopper` (3 s; arrives 60 s later; hovers 45 s; leaves), `test_winch` (2 s per bag, at most 4; each is secured with a +10% bonus on its value), `test_bags_only` (players can't board), `test_not_late_in_alarm` (no flare in the alarm's last 60 s: `time_left < 60`), `test_missed_item_reachable`, `test_reset`.
- [ ] **Step 2-4. Step 5: Commit** `Grand Bank helipad: the news chopper takes the loot`.

### Task 8: The coin-store counterweights (issue #ISSUE-R8)

**Files:** Create `roles/coi_counterweight.gd`; Test `tests/unit/test_gb_room_coi.gd`.
- [ ] **Step 1: Failing tests**: `test_three_sacks` (load 3 coin sacks, 2 s each, at the counterweight cage -> `lvl.hoist.per_storey == 6.0`; 2 sacks: still 12.0), `test_reset`.
- [ ] **Step 2-4. Step 5: Commit** `Grand Bank coin store: counterweights for the hoist`. Good first task.

### Task 9: Lost property (issue #ISSUE-R9)

**Files:** Create `roles/sec_lost_property.gd` (the tray at `GBRoomRoles.spot(lvl, "SEC")`); Test `tests/unit/test_gb_room_sec.gd`.
- [ ] **Step 1: Failing tests**: `test_tool_by_seed` (`lost_property` 0, 1, 2 -> lockpicks, bolt cutters, jammer on the tray), `test_take_1s`, `test_tray_is_manual_spot` (the tray's surface point equals the framework's confiscation point), `test_reset`.
- [ ] **Step 2-4. Step 5: Commit** `Grand Bank security lobby: lost property`. Good first task.

### Task 10: The builders' kit (issue #ISSUE-R10)

**Files:** Create `roles/ren_kit.gd` (a drill and a thermal charge, `tool_item.gd`, in the wing under renovation of tonight's `reno` choice); Test `tests/unit/test_gb_room_ren.gd`.
- [ ] **Step 1: Failing tests**: `test_kit_in_tonights_wing` (each `reno` option: the two tools lie inside the renovated rooms), `test_kit_tools_work` (the kit's drill opens the vault's thermal lock like the van's), `test_reset`.
- [ ] **Step 2-4. Step 5: Commit** `Grand Bank renovation: the builders left their tools`. Good first task.

### Task 11: The pallet jack (issue #ISSUE-R11)

**Files:** Create `roles/pls_jack.gd` (a `pallet_jack` carryable; with it, `BullionCart` accepts one pusher); Test `tests/unit/test_gb_room_pls.gd`.
- [ ] **Step 1: Failing tests**: `test_solo_push` (one player with the jack moves the loaded cart at 50% of its paired speed), `test_clatter` (a noise of 6 m every 2 s while moving), `test_takes_the_hand`, `test_reset`.
- [ ] **Step 2-4. Step 5: Commit** `Grand Bank pallet store: push the gold cart alone`.

### Task 12: The stores' bolt cutters (issue #ISSUE-R12)

**Files:** Create `roles/str_cutters.gd`; Test `tests/unit/test_gb_room_str.gd`.
- [ ] **Step 1: Failing tests**: `test_cutters_by_seed` (`stores_cutters` 1: bolt cutters on the shelf; 0: an empty hook labelled "BORROWED - DEREK"), `test_reset`.
- [ ] **Step 2-4. Step 5: Commit** `Grand Bank stores: bolt cutters on the shelf, some nights`. Good first task.

### Task 13: The armoury: cuff keys and the spare radio (issue #ISSUE-R13)

**Files:** Create `roles/arm_locker.gd` (a `KeyHook` for `cuff_keys`; a `spare_radio` carryable whose carrier gets captions of guard callouts); Test `tests/unit/test_gb_room_arm.gd`. **Blocked by** framework Task 2.
- [ ] **Step 1: Failing tests**: `test_cuff_keys_open_clink` (`GBKeyLocks` opens `clink_door`, quietly), `test_radio_captions` (a guard's `_warn` or `investigate` while a crew member carries the radio -> that peer gets a caption "Guard, <room name>: <callout>"; others don't), `test_radio_takes_the_hand`.
- [ ] **Step 2-4. Step 5: Commit** `Grand Bank armoury: cuff keys and a spare radio`.

## Build order

All after framework Task 1 (Task 13 also after framework Task 2). Task 5 (geometry) first among these if possible: it is the only one that changes shared layout files, and later route tests include it.

## Self-review notes

Spec 3c rows -> tasks: PGC 1, BAY 2, TUB 3, SDR 4, CEL 5, GAL 6, HEL 7, COI 8, SEC 9, REN 10, PLS 11, STR 12, ARM 13. MEZ, STC, BEL, LAU, TUN, SPR, DIN are Keep rows (framework Task 1 data only).
