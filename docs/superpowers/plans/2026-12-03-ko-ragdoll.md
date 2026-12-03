# Knocked-out bodies as physics objects: implementation plan (Part 1 of 3)

> **Part 1 of the physical world** (spec: three parts). Part 2 (loose objects) and Part 3 (knock-downs) get their own plans once this lands, on its real interfaces. Build `LimpBody` and `LimpBodies.go_limp` so that a later caller can pass a short timer: `go_limp(character, push, seconds := -1.0)`, where -1 means "the character's own knock-out timer". Part 3's knock-downs need that.

> **For agentic workers:** REQUIRED SUB-SKILL: Use superpowers:subagent-driven-development (recommended) or superpowers:executing-plans to implement this plan task-by-task. Steps use checkbox (`- [ ]`) syntax for tracking.

**Goal:** every knocked-out character (guards, civilians, staff, police, players) goes limp as a physics body. It can be shoved, punched, carried, thrown and found where it lands, and it wakes up where it lies.

**Architecture:**
- **The body:** one host-simulated Jolt `RigidBody3D` "sack" per limp body (`LimpBody`), syncing one transform.
- **The limbs:** the character's six ToonBody parts flop around it with a pure, local spring step (`ToonLimp`), never synced.
- **Characters** hand over to their LimpBody while out, and are put back at its rest point on waking.
- **Players** keep owning their own movement, except while limp: the host owns the body, then respawns them at its rest point with MoveGuard grace.

**Tech stack:** Godot 4.7.2, GDScript, Jolt (the engine default), GUT 9.7.1, the ScenarioRunner scenarios and `tools/session_check.sh`.

**Spec:** `docs/superpowers/specs/2026-12-03-ko-ragdoll-design.md`

## Global constraints

- **Typed GDScript, tabs**, and a `##` doc comment at the top of every new script (CLAUDE.md).
- **Host-authoritative.** Clients never simulate a LimpBody: it's frozen and kinematic on clients, placed from synced state.
- **Conscious movement, the collision capsule and the movement networking don't change.** No active ragdoll. Tied and cuffed characters never go limp.
- **New features go in their own scripts.** Keep `game.gd` and `heist.gd` changes to minimal hooks.
- **Constants from the spec:**
  - `LimpBody.LAYER` = 64, mask 1 | 16 | 64; capsule r 0.35, h 1.6;
  - pick-up hold 0.6 s;
  - throw = 0.6 × `THROW_SPEED` and 0.6 × `THROW_LIFT`;
  - wake once at rest, or after 3 s more at most;
  - a crew KO held while carried up to 10 s;
  - freeze after 2 s at rest;
  - out of bounds below y −12.5;
  - MoveGuard grace 3 s.
- **Performance is measured and recorded, never a gate, for the first demo** (the owner). No body caps here: they belong to the optimization issue.
- **Player-facing text** goes through `tr()`, then `python tools/i18n/extract.py`.
- **Every milestone ends with:**
  - `tools/check.sh` printing CHECK PASSED;
  - a real run (the scenario named in the milestone);
  - an independent review (`.claude/agents/qa-reviewer.md`);
  - the docs (PROGRESS, DECISIONS, TESTING) updated;
  - its own PR.

## Review focus

1. **A body thrown or knocked out of the map, under a floor or into a sealed room** should wake on a reachable floor of its storey. Tests: Task 4 (`test_wakes_on_the_navmesh_near_where_it_lies`) and Task 11 (`test_out_of_bounds_goes_back`).
2. **A client must see the body where the host has it.** Guards must not react to a body nobody can see. Test: Task 3, the session check D2 (client and host body positions within 0.5 m at rest).
3. **A player waking up mustn't trip MoveGuard** (a teleport of several metres) or lose their carried state. Test: Task 9 (`test_waking_grants_move_grace`).
4. **A body must never knock out a guard, or end someone's stealth by itself.** A thrown body bonks by the item rules only. Test: Task 7 (`test_a_thrown_body_only_bonks`).
5. **A carried body's carrier being punched, cuffed or caught** must drop the body cleanly, with no body stuck on a freed carrier. Test: Task 6 (`test_carrier_knocked_out_drops_the_body`).

---

## File structure

| File | Responsibility |
|---|---|
| `scripts/gameplay/phys_body.gd` (new) | `PhysBody`, the base for everything physical (Parts 1 and 2): host Jolt simulation, client kinematic placement from one synced transform, `push`, rest detection and freezing, the bounds return, impact events, the carried placement |
| `scripts/gameplay/limp_body.gd` (new) | `LimpBody extends PhysBody`: the capsule sack for a limp character, its character link, the head point, the floppy ToonBody parts |
| `scripts/gameplay/toon_limp.gd` (new) | Pure spring step that flops the ToonBody parts around a moving body (unit-tested without meshes) |
| `scripts/gameplay/limp_bodies.gd` (new, a node under Heist) | The registry: spawns a LimpBody when a character goes out, wakes it, the 12-body budget, `body_for(character)`, `character_for(body)` |
| `scripts/gameplay/guard.gd`, `civilian.gd` | Hooks only: call `LimpBodies.go_limp(self, push)` on a knock-out; pause the brain while limp; `wake_at(point)` |
| `scripts/gameplay/punches.gd` | A crew KO goes limp; KO held while carried (10 s); the wriggle |
| `scripts/gameplay/player.gd` | While limp: no own movement, the camera follows the body's head point; `respawn` on waking |
| `scripts/gameplay/heist.gd` | Minimal hooks: `get_bodies()` reads LimpBody positions; the pick-up, throw and drop offers route to LimpBodies; the van zone counts carried crewmates |
| `scripts/gameplay/bonk.gd` | A thrown LimpBody runs `Bonk.hit` like an item |
| `scripts/dev/scenarios.gd` | New scenarios: `limp_guard`, `limp_throw` |
| `tools/session_check.sh` | New case D2: a client's KO, carried and thrown by the host |
| `tests/unit/test_toon_limp.gd`, `test_limp_body.gd`, `test_limp_bodies.gd`, `test_limp_players.gd` (new) | Unit tests |

---

## Milestone 1: NPCs go limp (one PR)

### Task 1: ToonLimp, the floppy limbs

**Files:**
- Create: `scripts/gameplay/toon_limp.gd`
- Test: `tests/unit/test_toon_limp.gd`

**Interfaces:**
- Produces:
  - `class_name ToonLimp`;
  - `static func step(parts: Dictionary, body_vel: Vector3, body_up: Vector3, delta: float) -> Dictionary`, where `parts` maps a part name (`"head"`, `"mitt_l"`, `"mitt_r"`, `"foot_l"`, `"foot_r"`) to `{"offset": Vector3, "vel": Vector3}`, with `offset` relative to the body's centre. It returns the same shape advanced by `delta`;
  - `static func rest_offsets() -> Dictionary`: the limp pose (ToonBody's "ko" targets).

- [ ] **Step 1: Write the failing tests**

```gdscript
func test_limbs_lag_behind_a_moving_body() -> void:
	var p := ToonLimp.rest_offsets()
	var s := ToonLimp.step(_with_vel(p), Vector3(8, 0, 0), Vector3.UP, 0.05)
	assert_lt(s.head.offset.x, p.head.offset.x, "the head trails the way the body flies")

func test_limbs_settle_back_to_the_limp_pose() -> void:
	var s := _with_vel(ToonLimp.rest_offsets())
	s.mitt_l.offset += Vector3(0.5, 0.5, 0)
	for i in 240:
		s = ToonLimp.step(s, Vector3.ZERO, Vector3.UP, 1.0 / 60.0)
	assert_almost_eq(s.mitt_l.offset, ToonLimp.rest_offsets().mitt_l.offset, Vector3.ONE * 0.02)

func test_limbs_never_fly_off() -> void:
	var s := _with_vel(ToonLimp.rest_offsets())
	for i in 120:
		s = ToonLimp.step(s, Vector3(0, 40, 30), Vector3.RIGHT, 1.0 / 60.0)
	for k in s:
		assert_lt(s[k].offset.length(), 1.2, "%s stays attached" % k)
```

- [ ] **Step 2: Run `godot --headless -s addons/gut/gut_cmdln.gd -gconfig=.gutconfig.json -gselect=test_toon_limp -gexit`.** Expected: FAIL (class not found).
- [ ] **Step 3: Implement `ToonLimp`.** Approach: a damped spring toward the rest offset (rotated by `body_up`), minus the body's acceleration as inertia, plus gravity sag; clamp `offset.length()` ≤ 1.2.
- [ ] **Step 4: Run the tests.** Expected: PASS.
- [ ] **Step 5: Commit** ("ToonLimp: floppy limbs around a moving body").

### Task 2: PhysBody, the base; LimpBody, the sack

**Files:**
- Create: `scripts/gameplay/phys_body.gd`, `scripts/gameplay/limp_body.gd`
- Test: `tests/unit/test_limp_body.gd`

**Interfaces:**
- Consumes: `ToonLimp.step`, `ToonLimp.rest_offsets` (Task 1).
- Produces, the base (Part 2 builds on all of it):
  - `class_name PhysBody extends RigidBody3D`;
  - constants: `LAYER := 64`, `MASK := 1 | 16 | 64`, `REST_SPEED := 0.3`, `FREEZE_AFTER := 2.0`, `FLOOR_Y_MIN := -12.5`;
  - `var carried_by := 0`, `var thrown_by := 0`, `var home := Vector3.ZERO` (the bounds return falls back to it);
  - synced: `net_position: Vector3`, `net_quat: Quaternion`, `carried_by: int`, `asleep: bool`;
  - `signal impact(speed: float, at: Vector3)` (host: a contact faster than 1.5 m/s);
  - `func push(impulse: Vector3) -> void` (host; unfreezes);
  - `func at_rest() -> bool` (host: speed < `REST_SPEED` for at least 0.5 s, or frozen);
  - `func rest_point() -> Vector3` (the floor point under the body's centre);
  - `func set_carried(peer: int) -> void` (0 = loose: unfrozen; otherwise frozen and placed by every peer on the carrier's back);
  - `static func is_asleep_after(rest_s: float) -> bool` (≥ `FREEZE_AFTER`).
- Produces, the sack:
  - `class_name LimpBody extends PhysBody`;
  - `const RADIUS := 0.35`, `const HEIGHT := 1.6`;
  - `var character: Node3D` (who it stands in for);
  - `func head_point() -> Vector3` (for a player's camera).

- [ ] **Step 1: Write the failing tests** (build a floor StaticBody3D in the test; `await wait_physics_frames(n)`)

```gdscript
func test_a_pushed_body_flies_and_comes_to_rest_on_the_floor() -> void:
	var b := _spawn_body(Vector3(0, 1, 0))
	b.push(Vector3(6, 3, 0))
	await wait_physics_frames(10)
	assert_gt(b.global_position.x, 0.3, "it flew the way it was pushed")
	await wait_seconds(3.0)
	assert_true(b.at_rest(), "it settles")
	assert_almost_eq(b.rest_point().y, 0.0, 0.05, "on the floor")

func test_layers_world_props_and_bodies_only() -> void:
	var b := _spawn_body(Vector3.ZERO)
	assert_eq(b.collision_layer, 64)
	assert_eq(b.collision_mask, 1 | 16 | 64)

func test_it_freezes_after_two_seconds_at_rest_and_wakes_when_shoved() -> void:
	var b := _spawn_body(Vector3(0, 0.4, 0))
	await wait_seconds(3.0)
	assert_true(b.freeze, "asleep: no physics cost")
	b.push(Vector3(2, 0, 0))
	assert_false(b.freeze, "a shove wakes it")
```

- [ ] **Step 2: Run them.** Expected: FAIL.
- [ ] **Step 3: Implement PhysBody, then LimpBody on it.** Approach:
  - capsule shape, `continuous_cd = true`, `can_sleep = true`;
  - sync via `NetUtil.add_sync(self, [".:net_position", ".:net_quat", ".:carried_by", ".:asleep"])`;
  - clients: `freeze = true`, `freeze_mode = FREEZE_MODE_KINEMATIC`, transform from NetInterp (the same use as `guard.gd:274-279`) plus `Quaternion.slerp`;
  - the ToonBody parts follow `ToonLimp.step` each frame on every peer.
- [ ] **Step 4: Run the tests.** Expected: PASS.
- [ ] **Step 5: Commit** ("LimpBody: a host-simulated sack that syncs one transform").

### Task 3: LimpBodies, the registry; guards and civilians go limp

**Files:**
- Create: `scripts/gameplay/limp_bodies.gd` (a node added under Heist next to Punches; one line in `heist.gd` where the other gameplay nodes are added)
- Modify:
  - `scripts/gameplay/guard.gd`: `knock_out` (~:539), `_step_out` (~:569), `_process` pose (~:868-912);
  - `scripts/gameplay/civilian.gd`: `knock_out` (~:470), `tumble` (~:489), the OUT countdown (~:587-603);
  - `scripts/gameplay/heist.gd`: `get_bodies()` (~:797).
- Test: `tests/unit/test_limp_bodies.gd`

**Interfaces:**
- Consumes: LimpBody (Task 2).
- Produces:
  - `class_name LimpBodies extends Node`, in group `"limp_bodies"`;
  - `func go_limp(character: Node3D, push := Vector3.ZERO, seconds := -1.0) -> LimpBody` (host: spawns, hides the character (visible false, collision_layer 0), parks its brain; `seconds` ≥ 0 wakes it after that long whatever the character's own timer says, for Part 3's knock-downs and the civilian tumble);
  - `func wake(character: Node3D) -> Vector3` (host: returns the wake point, frees the body, restores the character there);
  - `func body_for(character: Node3D) -> LimpBody`;
  - `func character_for(body: LimpBody) -> Node3D`;
  - `func all() -> Array[LimpBody]`;
  - on Guard and Civilian: `func is_limp() -> bool`, `func wake_at(point: Vector3) -> void`.
- `heist.get_bodies()` returns the same characters as before, but `body_position(b)` is the LimpBody's position when limp (`guard._visible_body` uses it).

- [ ] **Step 1: Write the failing tests** (a real Heist on `bank` as `test_bank.gd` builds it; guards' brains disabled)

```gdscript
func test_a_knocked_out_guard_goes_limp_where_he_stood() -> void:
	var g := _guard("GuardHall")
	var at := g.global_position
	g.knock_out(45.0)
	var b: LimpBody = _limp().body_for(g)
	assert_not_null(b, "a limp body stands in for him")
	assert_almost_eq(b.global_position.distance_to(at + Vector3(0, LimpBody.HEIGHT / 2.0, 0)), 0.0, 0.3)
	assert_false(g.visible, "the standing guard is hidden")
	assert_eq(g.collision_layer, 0, "and out of the way")

func test_he_wakes_where_the_body_came_to_rest() -> void:
	var g := _guard("GuardHall")
	g.knock_out(1.0)
	_limp().body_for(g).push(Vector3(5, 2, 0))
	await wait_seconds(4.0)
	assert_null(_limp().body_for(g), "the body is gone once he's up")
	assert_true(g.global_position.distance_to(_spot_before_push(g)) > 1.0, "he got up where he landed")

func test_guards_find_the_body_where_it_lies() -> void:
	var g := _guard("GuardHall")
	g.knock_out(45.0)
	_limp().body_for(g).global_position += Vector3(4, 0, 0)
	assert_almost_eq(_heist.body_position(g), _limp().body_for(g).global_position, Vector3.ONE * 0.01)

func test_tied_characters_never_go_limp() -> void:
	var g := _guard("GuardHall")
	g.knock_out(45.0)
	g.set_tied(true)
	assert_null(_limp().body_for(g), "tied: back to the tied pose, dragged as today")

func test_a_bonked_civilian_is_limp_for_her_tumble_only() -> void:
	var c := _civ("Customer1")
	c.tumble(2.0)
	assert_not_null(_limp().body_for(c))
	await wait_seconds(3.5)
	assert_null(_limp().body_for(c), "up again after the tumble")
```

- [ ] **Step 2: Run them.** Expected: FAIL.
- [ ] **Step 3: Implement.**
  - The guard's `knock_out(seconds)` calls `go_limp(self, push)`, where `push` is the punch's direction from `Punches._hit_npc` (pass it through as a new optional `push := Vector3.ZERO` argument).
  - When `down_left` reaches 0, the guard calls `wake` and then the current wake logic, unchanged.
  - Civilians do the same in `knock_out` and `tumble`.
  - `set_tied(true)` on a limp character calls `wake` at the body's rest point first, then ties.
- [ ] **Step 4: Run the tests, then the whole suite (`tools/test.sh`).** Expected: PASS, with no regressions in `test_takedowns`, `test_bonk`, `test_punches` or `test_guard_*`.
- [ ] **Step 5: Commit** ("Guards and civilians go limp when knocked out").

### Task 4: Shoves, punches and blasts; waking on reachable ground

**Files:**
- Modify:
  - `scripts/gameplay/limp_bodies.gd`: `_physics_process` (the host shoves when a player's capsule overlaps a body);
  - `punches.gd`: `punch_target` and `_candidates` (a LimpBody is a target: `push` along the swing, no KO change);
  - the thermal charge's blast: `charge_plug.gd`, where it blows items out of hands, plus a `push` on bodies within 4 m.
- Test: extend `tests/unit/test_limp_bodies.gd`

**Interfaces:**
- Produces:
  - `const SHOVE := 2.5` (the impulse per metre per second of the player's speed into the body: the builder may tune it);
  - `func shove_from(player: Node3D, velocity: Vector3) -> void`;
  - `static func wake_point(level: Level, rest: Vector3) -> Vector3`: the nearest navmesh point on the same storey (`NavigationServer3D.map_get_closest_point`, then `Storey.same`), falling back to `rest`.

- [ ] **Step 1: Write the failing tests**

```gdscript
func test_walking_into_a_body_shoves_it() -> void
	# a fake player capsule moving at 4 m/s into a resting body: the body moves the same way, > 0.3 m in 1 s

func test_punching_a_body_sends_it_along_the_swing() -> void
	# Punches.punch_target finds the LimpBody; after the punch its velocity has a component > 2 m/s along the aim

func test_wakes_on_the_navmesh_near_where_it_lies() -> void
	# a rest point inside a wall's thickness or a sealed vault: wake_point is on the navmesh, same storey, within 3 m
```

- [ ] **Step 2: Run them.** Expected: FAIL.
- [ ] **Step 3: Implement.** `wake` uses `wake_point`. For the vault (sealed until opened), the navmesh excludes it, so the wake point lands outside.
- [ ] **Step 4: Run the tests.** Expected: PASS.
- [ ] **Step 5: The real run: a new scenario `limp_guard`** in `scripts/dev/scenarios.gd`.
  - The steps: bank, guards on hold except the hall guard; mask up; punch him (LMB); walk into the body; punch it again; wait for him to wake.
  - The checks:
    - "a limp body stands in for him";
    - "walking into it shoved it (moved > 0.3 m)";
    - "the punch sent it (moved > 1 m)";
    - "he got up where it lay (within 1.5 m of the body's last rest point)";
    - "he walks his patrol again within 5 s".
  - Run `tools/playtest.sh limp_guard`. Expected: `PASS limp_guard`.
- [ ] **Step 6: `tools/check.sh` (expected: CHECK PASSED), the QA review, the docs, the PR.**
  - DECISIONS: "knock-outs go limp (passive ragdoll); active ragdoll still rejected", superseding the cartoon-crew line.
  - TESTING: the new scenario.

---

## Milestone 2: carry and throw bodies (one PR)

### Task 5: Pick up a body (E), put it down (G)

**Files:**
- Modify: `scripts/gameplay/limp_bodies.gd`; `scripts/gameplay/heist.gd` (`get_interaction` / `request_interact`: a `"limp:<character name>"` target routed to LimpBodies, mirroring `"item:"`; `request_drop` ~:1292; `_hands_full` ~:767; `carrying_heavy` ~:675)
- Test: `tests/unit/test_limp_bodies.gd`

**Interfaces:**
- Produces:
  - `const PICKUP_TIME := 0.6`;
  - `func offer(peer: int, body: LimpBody) -> Dictionary` (`{"prompt": tr("Pick them up"), "time": PICKUP_TIME}`, or `{}` if hands are full or the body is carried);
  - `func pick_up(peer: int, body: LimpBody) -> void`;
  - `func drop(peer: int) -> void`;
  - `func carried_by(peer: int) -> LimpBody`.
- The LimpBody's collider has `interact_id` meta `"limp:<name>"`, on a layer the player's aim ray sees (add `4`, the interactables layer, to the body's *layer* while not carried; the mask stays as in Task 2).

- [ ] **Step 1: Write the failing tests**

```gdscript
func test_picking_up_a_body_fills_your_hands_and_slows_you() -> void
	# after pick_up: heist._hands_full(peer) true, heist.carrying_heavy(peer) true, the body frozen and on the carrier's back

func test_g_puts_it_down_in_front_of_you() -> void
	# after drop: carried_by(peer) null, the body unfrozen, within 1.5 m in front of the carrier

func test_carrier_knocked_out_drops_the_body() -> void
	# the carrier is punched to a KO, or cuffed or nabbed: the body is dropped at the carrier, not stuck on them
```

- [ ] **Steps 2-4: Run (FAIL), implement, run (PASS).** The carried placement is the same idea as `carryable.gd:148-153`: every peer places it on the carrier's back from the synced `carried_by`.
- [ ] **Step 5: Commit.**

### Task 6: Throw a body (Q)

**Files:**
- Modify: `scripts/gameplay/heist.gd` (`request_throw` ~:1378: when the thrower carries a LimpBody, call `LimpBodies.throw` instead)
- Modify: `scripts/gameplay/limp_bodies.gd`
- Test: `tests/unit/test_limp_bodies.gd`

**Interfaces:**
- Produces:
  - `const THROW_SCALE := 0.6`;
  - `func throw(peer: int) -> void` (host: unfreeze, place in front of the head, `push((forward * THROW_SPEED + Vector3.UP * THROW_LIFT) * THROW_SCALE * mass)`; `thrown_by = peer` for 2 s).

- [ ] **Step 1: Write the failing test**

```gdscript
func test_a_thrown_body_flies_forward_and_lands() -> void
	# throw from (0,0,0) facing -z: after 1.5 s the body is more than 2 m along -z, and at rest within 4 s
```

- [ ] **Steps 2-4: Run (FAIL), implement, run (PASS).**
- [ ] **Step 5: Commit.**

### Task 7: A thrown body bonks, by the item rules

**Files:**
- Modify: `scripts/gameplay/bonk.gd` (`Bonk.hit` ~:94: accept a LimpBody as the projectile); `limp_bodies.gd` (per physics tick while `thrown_by != 0`, call `heist.thrown_hit`, the same as `carryable.gd`)
- Test: `tests/unit/test_limp_bodies.gd`

- [ ] **Step 1: Write the failing test**

```gdscript
func test_a_thrown_body_only_bonks() -> void
	# a body thrown at a standing guard: guard.dizzy true (shake_off), guard.is_down() false;
	# at a civilian: she tumbles (limp for 2 s, then up); at a player: they drop what they carried, and are not knocked out
```

- [ ] **Steps 2-4: Run (FAIL), implement, run (PASS).**
- [ ] **Step 5: The real run: a scenario `limp_throw`.**
  - The steps: punch a customer out; hold E on her (pick up); walk 3 m; Q at the hall guard.
  - The checks: "carried her (hands full)", "thrown: she flew > 2 m", "the guard was bonked (dizzy) but not knocked out", "she woke where she landed".
  - Run `tools/playtest.sh limp_throw`. Expected: PASS.
- [ ] **Step 6: `tools/check.sh`, the QA review, the docs, the PR.**

---

## Milestone 3: players go limp (one PR)

### Task 8: A crew KO goes limp, held while carried; the wriggle

**Files:**
- Modify: `scripts/gameplay/punches.gd` (`_hit_crew` ~:246: call `go_limp(victim_body, push)`; `_count_down` ~:194: while `LimpBodies.carried_by_anyone(victim)`, hold the KO, but never past `CARRIED_KO_MAX`)
- Test: `tests/unit/test_limp_players.gd`

**Interfaces:**
- Produces:
  - in `Punches`: `const CARRIED_KO_MAX := 10.0`, `const WRIGGLE_TAPS := 8`;
  - `static func ko_left(left: float, carried: bool, out_for: float, delta: float) -> float` (pure: counts down unless carried and `out_for < CARRIED_KO_MAX`);
  - `func wriggle(peer: int) -> void` (a Jump tap from the victim, through the guard-grab's tap bucket; `WRIGGLE_TAPS` ends the KO and drops them from the carrier).

- [ ] **Step 1: Write the failing tests**

```gdscript
func test_a_carried_crewmate_stays_out_up_to_ten_seconds() -> void:
	assert_eq(Punches.ko_left(1.0, true, 4.0, 0.5), 1.0, "held while carried")
	assert_almost_eq(Punches.ko_left(1.0, true, 10.0, 0.5), 0.5, 0.001, "not past 10 s out")
	assert_almost_eq(Punches.ko_left(1.0, false, 2.0, 0.5), 0.5, 0.001, "on the floor it counts down")

func test_eight_taps_wriggle_free() -> void
	# a carried KO'd player sends 8 Jump taps: knocked_out cleared, dropped by the carrier, KO_IMMUNITY applies
```

- [ ] **Steps 2-4: Run (FAIL), implement, run (PASS).**
- [ ] **Step 5: Commit.**

### Task 9: The limp player's own machine; waking with MoveGuard grace

**Files:**
- Modify:
  - `scripts/gameplay/player.gd`: `_physics_process` ~:789-913: while limp, no move-and-slide, the capsule's layer 0, the camera at `LimpBody.head_point()` with the existing `_ko_tilt`;
  - `limp_bodies.gd` `wake`: for a player, call `player.respawn.rpc_id(peer, point, yaw)` and `heist._move_watch.grace(peer)`.
- Test: `tests/unit/test_limp_players.gd`

**Interfaces:**
- Consumes: `Player.respawn(pos: Vector3, yaw := 0.0)` (player.gd:652); `MoveWatch.grace_all` / `MoveGuard.grace(state, now)` (move_guard.gd:67).
- Produces: on Player, `func is_limp() -> bool` (from Punches' synced `knocked_out` plus `LimpBodies.body_for(self) != null`).

- [ ] **Step 1: Write the failing tests**

```gdscript
func test_waking_grants_move_grace() -> void
	# a client player limp, the body moved 6 m, then woken: MoveGuard records no violation for that peer, and heist.move_ok(peer) is true

func test_a_limp_player_does_not_move_himself() -> void
	# with move input held while limp, the player's CharacterBody doesn't move; the camera follows the body's head point
```

- [ ] **Steps 2-4: Run (FAIL), implement, run (PASS).**
- [ ] **Step 5: The real run: a new case D2 in `tools/session_check.sh`.**
  - The host punches a client twice (KO), picks them up, walks 4 m and throws.
  - It checks:
    - the client logs `[limp] 2 limp at (x, z)` and the host logs the same body within 0.5 m at rest;
    - the client wakes at the landing point (`[limp] 2 woke at (x, z)`, within 1.5 m of the rest point);
    - the host logs no `[move] violation`.
  - Run `tools/session_check.sh`. Expected: its summary passes, D2 included.
- [ ] **Step 6: Commit.**

### Task 10: A carried crewmate counts for the van

**Files:**
- Modify: `scripts/gameplay/heist.gd` (the van zone check ~:1611-1618 and the aboard count for `van_quorum`: a KO'd crewmate whose LimpBody is in `VAN_ZONE`, or carried by someone in it, counts as aboard)
- Test: `tests/unit/test_limp_players.gd`

- [ ] **Step 1: Write the failing test**

```gdscript
func test_a_knocked_out_crewmate_carried_into_the_van_is_aboard() -> void
	# two players, one KO'd and carried into VAN_ZONE by the other: the aboard count is 2, and the van can leave with both escaped
```

- [ ] **Steps 2-4: Run (FAIL), implement, run (PASS).**
- [ ] **Step 5: `tools/check.sh`, the QA review, the docs, the PR.**

---

## Milestone 4: budget, bounds and polish (one PR)

### Task 11: The bounds check; measuring the cost

**Files:** `scripts/gameplay/phys_body.gd`, `limp_bodies.gd`; `scripts/autoload/network.gd` (a dev flag); Test: `test_limp_bodies.gd`, `test_network.gd`

- [ ] **Step 1: Write the failing tests**

```gdscript
func test_out_of_bounds_goes_back() -> void
	# a body pushed below y -12.5 is put back at its last rest point (or `home`) within one physics frame

func test_dev_limp_flag() -> void
	# Network.parse_dev_args(["--dev-limp=12"]).dev_limp == 12
```

- [ ] **Steps 2-4: Run (FAIL), implement, run (PASS).** `--dev-limp=N` (host) knocks out N NPCs once the heist starts. Add it to `Network.parse_dev_args()` and to the CLAUDE.md and README flag tables.
- [ ] **Step 5: Measure, don't gate.** Run `--perf=20 --dev-limp=12` on `--level=grand_bank` and `--level=bank`, and record the host's process and physics times next to the baselines in `docs/PERFORMANCE.md`. There's no threshold for the demo (the owner): the numbers feed the optimization issue.
- [ ] **Step 6: Commit.**

### Task 12: Feel: thuds, squash, barks

**Files:** `limp_body.gd` (a landing thud through the existing Sfx `prop_knock` above a contact speed of 3 m/s; `ToonBody.kick_juice` on landing); `bonk.gd` (the bark for a body hit).

- [ ] **Step 1: The test:** `test_a_hard_landing_thuds_once()`: a body dropped from 2 m emits one `limp_thud` heist event, not one per frame.
- [ ] **Steps 2-4: Run (FAIL), implement, run (PASS).**
- [ ] **Step 5: Commit.**

### Task 13: Docs and the human checklist

- [ ] **Add the needs** to `docs/ASSET_MANIFEST.md`: a body-thud sound, a pick-up grunt, a carried pose (code placeholders for now).
- [ ] **Add a section to `docs/PLAYTEST_REPORT.md`, labelled for humans** (never ticked by an agent):
  - Does a flung body read as funny, not grim?
  - Is carrying too slow?
  - Is the 10 s carried KO fun or frustrating for the carried player?
  - Does the wriggle land?
- [ ] **Update** `docs/ARCHITECTURE.md` (the first RigidBody in the project: LimpBody, host-only), KNOWN_ISSUES K23 (the no-ragdoll note) and TESTING.
- [ ] **`tools/check.sh`, the QA review, the PR.**
