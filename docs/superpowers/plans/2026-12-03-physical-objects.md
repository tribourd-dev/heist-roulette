# Loose objects are physical: implementation plan (Part 2 of 3)

> **For agentic workers:** REQUIRED SUB-SKILL: Use superpowers:subagent-driven-development (recommended) or superpowers:executing-plans to implement this plan task-by-task. Steps use checkbox (`- [ ]`) syntax for tracking.

**Goal:** loot bags, job items, tools on the floor, knocked props, new light furniture and the gold cart become host-simulated rigid bodies. They tumble, roll, stack, get shoved and knocked over, and make noise when they land.

**Architecture:**
- **Every Carryable keeps its Area3D, its interaction and its sync of `carried_by`.** The host gives it an `ItemBody`, a `PhysBody` from Part 1 that is host-only and doesn't sync itself.
- **While the item is loose, the host copies the ItemBody's transform into the item's synced position and rotation.** Clients render it through NetInterp.
- **Carried items behave as today:** frozen, on the carrier's back.
- **`launch()` becomes a push.** The hand-rolled arc and `_land` go away. Landing is "came to rest after a throw".

**Tech stack:** Godot 4.7.2, GDScript, Jolt, GUT, the scenarios, `tools/session_check.sh`.

**Spec:** `docs/superpowers/specs/2026-12-03-ko-ragdoll-design.md` ("Part 2"). **Needs Part 1 merged:** `PhysBody`, `PhysBody.push/at_rest/rest_point/set_carried/impact`, and the host shove from Part 1's `LimpBodies`.

## Global constraints

- **Part 1's global constraints apply,** including: performance is measured, never a gate, for the demo.
- **What doesn't become physical:** doors, gates, the vault, walls, every heist obstacle, counters, desks, shelves, and the Founder's Statue.
- **The gold cart keeps its pair rules** (crawl 1.1 m/s, pair 3.6 m/s, lurch, break distance), now as speed limits on a rolling body.
- **Thrown items keep today's speeds** (`THROW_SPEED` 8, `THROW_LIFT` 2.5) and today's Bonk rules (one victim per throw, a 2 s per-victim cooldown, a 1.0 m chest radius).
- **Impact noise:** `radius = clamp(speed × sqrt(mass) × 0.6, 2, 10)` m on contacts faster than 3 m/s, through `heist.make_noise(at, radius, false)`. There's none when the last player to touch the item is an unmasked customer (`spot_factor < 1`), matching props today.
- **Masses** **(my call):**

  | Object | Mass |
  |---|---|
  | Loot bag | 6 kg |
  | Light bag / drawer | 3 kg |
  | Tool | 2 kg |
  | Prop | 4 kg |
  | Chair | 6 kg |
  | Cone | 1.5 kg |
  | Parcel | 3 kg |
  | Gold cart | 60 kg |

- **Reachability:** a loot bag, job item or tool that comes to rest more than 1.5 m from the navmesh on its storey (on top of a shelf, wedged in a gap) moves to the nearest navmesh point, with a puff (`Vfx`). Below y −12.5 it goes `home` (PhysBody).
- **Items at their level spot start asleep** (frozen) until touched, so shelves and the rack don't need exact collision.

## Review focus

1. **A thrown item that lands somewhere unreachable,** or keeps rolling down stairs forever, should end up reachable and at rest. Test: Task 2 (`test_unreachable_rest_moves_to_the_navmesh`, `test_it_comes_to_rest_on_stairs`).
2. **A job item or loot the crew needs must never soft-lock the heist.** Test: Task 2 (the same test, across all job items of every target via `Levels.available()` plus `--all-levels`).
3. **The client and host must agree where a loose item lies,** or a client aims at nothing. Test: Task 3 (session check D3: the host's and the client's item positions within 0.3 m at rest).
4. **Existing flows that throw or drop must still work:**
   - the drill that bucks out of hands;
   - the charge's blast;
   - the slapstick confetti bag;
   - the lemon lockpicks;
   - consumables that go off on landing;
   - dropping on a MoveGuard violation.

   Test: Task 2, plus the scenarios `bonk`, `slapstick`, `hot_drill`, `lemon_tools`, `jewelry_heist` and `slip_trip` must still PASS.
5. **A shoved chair must not push a player through a wall,** or block a doorway for good. Test: Task 5 (`test_shoves_never_move_players`, `test_furniture_rests_out_of_doorways`).

---

## File structure

| File | Responsibility |
|---|---|
| `scripts/gameplay/item_body.gd` (new) | `ItemBody extends PhysBody`: its shape and mass come from the item's kind. It's host-only (`sync_self = false`). It links back to its Carryable |
| `scripts/gameplay/carryable.gd` | It creates its ItemBody on the host. `launch` becomes a push. While loose it follows the body (host) and syncs `position` and `quaternion`, and clients interpolate. `flying` means "thrown and not at rest yet". The bonk becomes a swept segment from the body's last position. `_on_landed` fires on rest after a throw |
| `scripts/gameplay/reach.gd` (new) | Pure: `Reach.needs_move(rest, nav_point, max_gap)` and `Reach.target(...)`; plus the host-side nearest-navmesh-point query |
| `scripts/gameplay/shoves.gd` (new; it replaces the shove part of Part 1's `LimpBodies`) | Host: every PhysBody near a moving player is shoved along the player's velocity, by mass. The same rule for bodies and items |
| `scripts/gameplay/prop.gd`, `prop_item.gd` | A knock pushes the prop's item at its top (it topples physically). The prop mesh follows the item's full transform. The scripted fall (`_fall`, `_pose`) goes |
| `scripts/gameplay/furniture_item.gd` (new) | A Carryable kind for light furniture: its prompt ("Pick up the chair"), mass and shape |
| `scripts/levels/level.gd` | `_add_furniture(n, pos, kind, yaw)` |
| `scripts/levels/bank_level.gd` | It places the bank's furniture (Task 6) |
| `scripts/gameplay/gold_cart.gd` | It rolls: the carrier steers it with a force toward `place()`, capped at the pair speeds. The lurch becomes a sideways impulse |
| `scripts/dev/scenarios.gd` | New scenario: `loose_things` |
| `tools/session_check.sh` | New case: D3 |

---

## Milestone 5: carryables are physical (one PR)

### Task 1: ItemBody

**Files:**
- Create: `scripts/gameplay/item_body.gd`
- Test: `tests/unit/test_item_body.gd`

**Interfaces:**
- Consumes: `PhysBody` (Part 1, Task 2). Part 1's PhysBody gets a flag here: `var sync_self := true` (when false, `add_sync` is skipped and clients never instance it).
- Produces:
  - `class_name ItemBody extends PhysBody`;
  - `var item: Area3D` (its Carryable);
  - `static func mass_for(item: Node) -> float` (the masses in the global constraints, by the item's kind or script);
  - `static func shape_for(item: Node) -> Shape3D` (a box from the item's model bounds, falling back to 0.5 × 0.35 × 0.35).

- [ ] **Step 1: Write the failing tests**

```gdscript
func test_masses_by_kind() -> void:
	assert_eq(ItemBody.mass_for(_bag("vault")), 6.0)
	assert_eq(ItemBody.mass_for(_bag_light()), 3.0)
	assert_eq(ItemBody.mass_for(_tool("drill")), 2.0)

func test_an_item_body_never_syncs_itself() -> void:
	var b := ItemBody.new()
	b.sync_self = false
	add_child_autofree(b)
	assert_eq(b.find_children("*", "MultiplayerSynchronizer").size(), 0)
```

- [ ] **Steps 2-4: Run (FAIL), implement, run (PASS).**
- [ ] **Step 5: Commit.**

### Task 2: Carryables fly, tumble and rest physically

**Files:**
- Modify:
  - `scripts/gameplay/carryable.gd` (the whole flight section, `launch`, `reset`, `_process`);
  - `scripts/gameplay/heist.gd`: `request_throw` ~:1378 is unchanged, apart from the item's push. Check `drop_item_of` and `request_drop` ~:1287: a drop is a gentle push forward.
- Create: `scripts/gameplay/reach.gd`
- Test: `tests/unit/test_physical_items.gd`

**Interfaces:**
- Produces, on Carryable:
  - `var body: ItemBody` (host only);
  - synced: `.:position`, `.:quaternion` (new), `.:carried_by`, `.:flying`;
  - `func launch(from: Vector3, velocity: Vector3, by := 0) -> void`: the same signature, now `body.push(velocity * body.mass)` after placing the body at `from`.
- Produces: `class_name Reach`; `static func needs_move(rest: Vector3, nav_point: Vector3, max_gap := 1.5) -> bool`; `static func nearest(level: Level, rest: Vector3) -> Vector3`.

- [ ] **Step 1: Write the failing tests** (a real Heist on `bank`)

```gdscript
func test_a_thrown_bag_flies_and_comes_to_rest_on_the_floor() -> void
	# launch from the hall at (0,1.5,-2) toward -z at 8 m/s: after 3 s flying is false, the bag is >3 m along -z, y within 0.4 of the floor

func test_it_tumbles() -> void
	# during the flight the item's synced quaternion changes (it isn't always upright)

func test_a_thrown_item_still_bonks_once() -> void
	# thrown at a standing guard: guard.dizzy true; the item stops and drops near him; a second guard behind isn't bonked

func test_consumables_go_off_when_they_come_to_rest() -> void
	# a thrown smoke grenade: its _on_landed runs once, when at rest after the throw

func test_unreachable_rest_moves_to_the_navmesh() -> void
	# a bag put to rest on top of a shelf (1.9 m up): within 1 s it's on the navmesh within 1.5 m; repeated for every job item of every target

func test_it_comes_to_rest_on_stairs() -> void
	# a bag dropped on the hall stairs is at rest within 6 s

func test_items_at_their_spot_start_asleep() -> void
	# a fresh heist: every loot bag's body is frozen until touched
```

- [ ] **Step 2: Run them.** Expected: FAIL.
- [ ] **Step 3: Implement.**
  - The host-side `_physics_process` copies the body's transform into the item and calls `heist.thrown_hit(self, last, now)` while `thrown_by != 0` and the speed is above 3 m/s. On a hit, the item's velocity becomes `(0, min(vy, 0), 0)` (it drops, as today).
  - On rest after a throw: `flying = false`, `_on_landed()`, then the Reach check.
  - Clients feed position and quaternion into NetInterp, the same way the guards do (guard.gd:274-279).
- [ ] **Step 4: Run the new tests and the whole suite (`tools/test.sh`).** Expected: PASS, with no regressions in `test_bonk`, `test_carry*`, `test_slapstick`, `test_drill_heat`, `test_lemon_tools` or `test_charge_plug`.
- [ ] **Step 5: Commit.**

### Task 3: The real runs

- [ ] **Step 1: A new scenario, `loose_things`.**
  - The steps: bank, guards on hold; take the drill; throw it down the hall (Q); walk to it; pick it up again (E); throw a vault bag up the stairs.
  - The checks:
    - "the drill flew and came to rest more than 4 m away";
    - "it lay tumbled (not upright)";
    - "picked up again where it lay";
    - "the bag on the stairs came to rest and is reachable".
  - Run `tools/playtest.sh loose_things`. Expected: PASS.
- [ ] **Step 2: The existing throw scenarios still pass:** `tools/playtest.sh bonk slapstick hot_drill lemon_tools jewelry_heist slip_trip`. Expected: all PASS.
- [ ] **Step 3: The session check, case D3:** the host throws a bag, and the client logs its rest position. Expected: the host's and the client's positions within 0.3 m (`[loose] bag at (x,z)` on both).
- [ ] **Step 4: `tools/check.sh`, the QA review, the docs** (ARCHITECTURE: carried items are physical while loose; PROGRESS, TESTING), **the PR.**

---

## Milestone 6: props tumble; shoves; the bank's furniture (one PR)

### Task 4: Props topple physically and make impact noise

**Files:**
- Modify: `scripts/gameplay/prop.gd` (`knock` pushes `item.body` at its top along the bumper's direction; `_follow_item` copies the item's full transform; remove `_fall` and `_pose`); `scripts/gameplay/prop_item.gd`; `scripts/gameplay/carryable.gd` (impact noise from `body.impact`)
- Test: `tests/unit/test_physical_items.gd`

- [ ] **Step 1: Write the failing tests**

```gdscript
func test_a_bumped_bin_topples_away_from_the_bumper() -> void
	# knock(by=1) with the player west of the bin: after 1.5 s the bin lies (its up vector tilted > 60 degrees), and it moved east

func test_impacts_make_noise_by_speed_and_mass() -> void
	# the pure rule: Carryable.impact_radius(speed, mass): (2.0, 6) -> 0 (below 3 m/s); (6.0, 6) -> clamp(6 * 2.449 * 0.6, 2, 10) ~= 8.8; (20, 6) -> 10

func test_a_customers_bump_is_still_nobodys_business() -> void
	# an unmasked customer knocks a bin over: no make_noise call (a spy on heist.make_noise)
```

- [ ] **Steps 2-4: Run (FAIL), implement, run (PASS).** `static func impact_radius(speed: float, mass: float) -> float` lives on Carryable.
- [ ] **Step 5: Commit.**

### Task 5: Shoves for everything physical

**Files:**
- Create: `scripts/gameplay/shoves.gd` (move Part 1's player-into-body shove here and generalize it to every PhysBody, mass-scaled; `LimpBodies` calls into it)
- Test: `tests/unit/test_shoves.gd`

**Interfaces:**
- Produces: `class_name Shoves extends Node` (group `"shoves"`); `static func shove_impulse(player_vel: Vector3, overlap: float, mass: float) -> Vector3`; `const HEAVY := 30.0` (kg; heavier bodies aren't shoved by walking).

- [ ] **Step 1: Write the failing tests**

```gdscript
func test_shove_scales_with_speed_and_mass() -> void
	# shove_impulse((4,0,0), 0.2, 6) points along +x and is larger than shove_impulse((2,0,0), 0.2, 6); shove_impulse(.., 60) is ZERO (heavy)

func test_shoves_never_move_players() -> void
	# a player walking into a chair against a wall: the player's position never jumps (the player isn't in the PhysBody mask)

func test_furniture_rests_out_of_doorways() -> void
	# a chair at rest in a doorway's swing or across a 1 m gap is nudged clear (Reach-like): after 2 s the doorway's centre line is free
```

- [ ] **Steps 2-4: Run (FAIL), implement, run (PASS).**
- [ ] **Step 5: Commit.**

### Task 6: Light furniture in the bank

**Files:**
- Create: `scripts/gameplay/furniture_item.gd` (a Carryable kind: chair, cone, parcel; prompt `tr("Pick up the %s")`; `describe()`)
- Modify: `scripts/levels/level.gd` (`func _add_furniture(n: String, pos: Vector3, kind: String, yaw := 0.0) -> Area3D`, mirrored by `_m` like `_add_loot`); `scripts/levels/bank_level.gd` (place them: 8 cafe chairs by the cafe tables, 2 office chairs, 4 queue-post cones by the counter, 3 traffic cones at the dock, 4 parcels in the alley); `docs/ASSET_MANIFEST.md` (chair, cone, parcel models: code boxes for now)
- Test: `tests/unit/test_bank.gd`

- [ ] **Step 1: Write the failing test**

```gdscript
func test_the_bank_has_loose_furniture_on_the_navmesh() -> void
	# for seeds 0 and 1 (mirrored): at least 15 FurnitureItems; each is on the navmesh's floor (within 0.3 m) and not inside a wall
```

- [ ] **Steps 2-4: Run (FAIL), implement, run (PASS).** Run `--dev-route-run --level=bank --seed=0` and `--seed=1`. Expected: `[dev-route] done: 7/7 ways in clear`, so the furniture blocks no route.
- [ ] **Step 5: The real run:** extend `loose_things`: walk into a cafe chair (it slides), pick it up (E), and throw it at a customer (she tumbles). Run `tools/playtest.sh loose_things`. Expected: PASS.
- [ ] **Step 6: `tools/check.sh`, the QA review, the docs, the PR.**

---

## Milestone 7: the gold cart rolls (one PR)

### Task 7: The cart as a rolling body

**Files:**
- Modify: `scripts/gameplay/gold_cart.gd` (`_physics_process` ~:195: while carried, apply `force = (place() - pos) * K - vel * D`, capped so the horizontal speed ≤ `speed_for(pair, lurching)`; the lurch is a sideways impulse of `LURCH_SPEED × mass`; stairs are handled by the physics, so `STAIRS_DROP` goes)
- Test: `tests/unit/test_gold_cart.gd` (extend)

- [ ] **Step 1: Write the failing tests**

```gdscript
func test_the_cart_rolls_at_the_pairs_pace_and_no_faster() -> void
	# with a carrier and a helper walking at 5 m/s: after 3 s the cart's horizontal speed <= PAIR_SPEED + 0.1

func test_let_go_it_rolls_on_and_stops() -> void
	# released at 3 m/s on the flat: it travels further than 0.5 m and is at rest within 4 s
```

- [ ] **Steps 2-4: Run (FAIL), implement, run (PASS).**
- [ ] **Step 5: The real run:** `--dev-cart-run`, host and client (CLAUDE.md). Expected: it ends with `[cart-run] done: secured=true`, and both machines' `[cart-run] cart at (x, z)` logs agree within 0.5 m.
- [ ] **Step 6: `tools/check.sh`, the QA review, the docs, the PR.**
