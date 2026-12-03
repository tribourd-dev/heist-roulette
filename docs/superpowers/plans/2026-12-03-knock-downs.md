# Knock-downs: implementation plan (Part 3 of 3)

> **For agentic workers:** REQUIRED SUB-SKILL: Use superpowers:subagent-driven-development (recommended) or superpowers:executing-plans to implement this plan task-by-task. Steps use checkbox (`- [ ]`) syntax for tracking.

**Goal:** hard hits knock a conscious character (guard, civilian, police, player) flat for 1.5–3 s. They go limp, then get up and carry on, keeping what they knew. The hits that count:
- a fast heavy object;
- the thermal charge's blast;
- a sprinting collision;
- a second bonk in quick succession.

**Architecture:**
- **A pure rules module (`KnockDowns`)** decides whether a hit knocks someone down and for how long.
- **A host node (`KnockDownWatch`)** watches the sources and calls Part 1's `LimpBodies.go_limp(character, push, seconds)` with the short timer.
  - Thrown or flying PhysBodies are checked with a swept chest test, like Bonk.
  - Blasts are checked by radius.
  - Player pairs are checked for sprint collisions.
- **Players** use Part 1's limp handover (Milestone 3) at the shorter time.

**Tech stack:** Godot 4.7.2, GDScript, Jolt, GUT, the scenarios, `tools/session_check.sh`.

**Spec:** `docs/superpowers/specs/2026-12-03-ko-ragdoll-design.md` ("Part 3"). **Needs Parts 1 and 2 merged:** `LimpBodies.go_limp(character, push, seconds)`, `PhysBody`, `ItemBody`, `Shoves`, and the physical thrown items.

## Global constraints

- **Part 1's global constraints apply** (performance is measured, never a gate, for the demo).
- **The values** **(my calls, from the spec):**
  - **an object hit:** faster than 6 m/s and heavier than 5 kg;
  - **the blast:** within `ChargePlug.BLAST_RANGE` (4 m);
  - **a sprint collision:** two players closer than 0.8 m, one at `Footsteps.GAIT_SPRINT`, closing faster than 5 m/s. Both go down;
  - **a double bonk:** a second Bonk on the same victim within 3 s;
  - **how long:** 1.5 s (a sprint collision, a double bonk), 2.5 s (an object), 3.0 s (the blast);
  - **immunity:** 4 s after getting up;
  - **noise:** 8 m.
- **A knock-down is not a knock-out.**
  - It never sets a guard's `down_left`, a civilian's OUT, or a player's `knocked_out`.
  - It's no takedown: a knocked-down guard keeps his suspicion and alert state, and gets up investigating where the hit came from (`guard.investigate(point)`).
  - In the alarm, the guard-catch rules hold: a knock-down breaks a grab like a bonk, and it never takes a guard out of the alarm.
- **Knock-downs are loud.**
  - `heist.make_noise(at, 8.0)`.
  - Civilians who see one react as to a punch.
  - An unmasked customer's sprint collision draws nobody (props' rule).
- **Crewmates:**
  - Knock-downs between players count as crew hits toward `Punches` limits (`hits_on`, `KO_IMMUNITY`).
  - A player who's knocked down drops what they carried, through the existing `drop_item_of`. With Part 2 it flies physically.
- **Tied, cuffed, held and already limp characters can't be knocked down.**

## Review focus

1. **A knock-down chain:** someone knocked down again the moment they get up, by repeated throws, a pinball between two players, or a blast after a throw. Immunity should stop it. Test: Task 1 (`test_immunity_after_getting_up`), Task 3 (`test_no_chain_between_two_sprinters`).
2. **A knocked-down player's client and the host disagree** about where they got up, which would trip MoveGuard. Test: Task 4 (session check D4: no `[move] violation`, and both see the player up within 1 m).
3. **A guard knocked down in the alarm** must stay in the alarm and keep chasing afterwards, not reset to patrol. Test: Task 2 (`test_an_alarmed_guard_gets_up_still_alarmed`).
4. **A knock-down that drops a job item or loot** somewhere unreachable must not soft-lock the heist. Test: Task 2 (the dropped item comes to rest reachable, by Part 2's Reach).
5. **Hits that shouldn't count:** a slow object, a light one, a crouched player brushing past, a customer jogging into a guard. Test: Task 1 (the threshold tests) and Task 3 (`test_walking_into_someone_never_knocks_down`).

---

## File structure

| File | Responsibility |
|---|---|
| `scripts/gameplay/knock_downs.gd` (new) | `KnockDowns`: pure rules for whether a hit knocks someone down, for how long, and immunity |
| `scripts/gameplay/knock_down_watch.gd` (new, a node under Heist) | Host: watches flying PhysBodies, blasts, sprinting pairs and repeat bonks; calls `go_limp`; the noise; immunity per character; events |
| `scripts/gameplay/obstacles/charge_plug.gd` | Hook: the blast tells KnockDownWatch |
| `scripts/gameplay/bonk.gd` | Hook: each bonk tells KnockDownWatch (for the double bonk) |
| `scripts/gameplay/guard.gd` | `wake_from_knock_down(from: Vector3)`: up, `investigate(from)`, keeping his alert state |
| `scripts/gameplay/civilian.gd` | Up again: she panics (`_let_go` as after a tumble) |
| `scripts/dev/scenarios.gd` | New scenario: `knock_downs` |
| `tools/session_check.sh` | New case: D4 |

---

## Milestone 8: knock-downs from objects and blasts (one PR)

### Task 1: KnockDowns, the rules

**Files:**
- Create: `scripts/gameplay/knock_downs.gd`
- Test: `tests/unit/test_knock_downs.gd`

**Interfaces:**
- Produces:
  - `class_name KnockDowns`;
  - constants: `OBJECT_SPEED := 6.0`, `OBJECT_MASS := 5.0`, `SPRINT_CLOSING := 5.0`, `SPRINT_RANGE := 0.8`, `BONK_WINDOW := 3.0`, `SHORT := 1.5`, `OBJECT := 2.5`, `BLAST := 3.0`, `IMMUNITY := 4.0`, `NOISE := 8.0`;
  - `static func from_object(speed: float, mass: float) -> float` (seconds, or 0 for no knock-down);
  - `static func from_blast(dist: float, range_m: float) -> float`;
  - `static func from_sprint(closing: float, either_sprinting: bool, dist: float) -> float`;
  - `static func from_bonks(last_bonk_at: float, now: float) -> float`;
  - `static func immune(up_at: float, now: float) -> bool`;
  - `static func can_fall(state: Dictionary) -> bool`, where `state` has `tied`, `cuffed`, `held`, `limp`.

- [ ] **Step 1: Write the failing tests**

```gdscript
func test_a_fast_heavy_object_knocks_down() -> void:
	assert_eq(KnockDowns.from_object(8.0, 6.0), KnockDowns.OBJECT)
	assert_eq(KnockDowns.from_object(5.9, 6.0), 0.0, "too slow")
	assert_eq(KnockDowns.from_object(8.0, 2.0), 0.0, "a thrown tool only bonks")

func test_the_blast_within_range() -> void:
	assert_eq(KnockDowns.from_blast(3.9, 4.0), KnockDowns.BLAST)
	assert_eq(KnockDowns.from_blast(4.1, 4.0), 0.0)

func test_sprint_collisions() -> void:
	assert_eq(KnockDowns.from_sprint(6.0, true, 0.7), KnockDowns.SHORT)
	assert_eq(KnockDowns.from_sprint(6.0, false, 0.7), 0.0, "nobody sprinting")
	assert_eq(KnockDowns.from_sprint(3.0, true, 0.7), 0.0, "too slow")

func test_a_second_bonk_in_three_seconds() -> void:
	assert_eq(KnockDowns.from_bonks(10.0, 12.5), KnockDowns.SHORT)
	assert_eq(KnockDowns.from_bonks(10.0, 13.5), 0.0)

func test_immunity_after_getting_up() -> void:
	assert_true(KnockDowns.immune(10.0, 13.9))
	assert_false(KnockDowns.immune(10.0, 14.1))

func test_tied_cuffed_held_or_limp_never_fall() -> void:
	for k in ["tied", "cuffed", "held", "limp"]:
		assert_false(KnockDowns.can_fall({k: true}), k)
	assert_true(KnockDowns.can_fall({}))
```

- [ ] **Steps 2-4: Run (FAIL), implement, run (PASS).**
- [ ] **Step 5: Commit.**

### Task 2: KnockDownWatch: objects and blasts, NPCs and players

**Files:**
- Create: `scripts/gameplay/knock_down_watch.gd` (a node added under Heist next to Punches: one line in heist.gd)
- Modify:
  - `charge_plug.gd` (~:147-152: on the bang, call `KnockDownWatch.blast(global_position, BLAST_RANGE)`);
  - `guard.gd` (`wake_from_knock_down(from)`);
  - `civilian.gd` (get up panicked);
  - `limp_bodies.gd` (when a timed limp ends, call the character's wake-from-knock-down hook, not its KO wake).
- Test: `tests/unit/test_knock_downs.gd` (with a real Heist on `bank`)

**Interfaces:**
- Consumes: `LimpBodies.go_limp(character, push, seconds)` (Part 1), `PhysBody.thrown_by` and velocity (Part 1), `ItemBody.mass` (Part 2), `Punches.hits_on` / crew-hit limits.
- Produces:
  - `class_name KnockDownWatch extends Node` (group `"knock_downs"`);
  - `func knock_down(character: Node3D, push: Vector3, seconds: float, by := 0, from := Vector3.INF) -> bool` (host: applies the rules, immunity, noise, events `"knocked_down"` with `{"who", "by", "seconds"}`; false if refused);
  - `func blast(at: Vector3, range_m: float) -> void`;
  - `func on_bonk(victim: Node3D, by: int) -> void`.

- [ ] **Step 1: Write the failing tests**

```gdscript
func test_a_thrown_chair_knocks_a_guard_down_and_he_gets_up_investigating() -> void
	# a 6 kg ItemBody thrown at 8 m/s into a patrolling guard: he goes limp (body_for != null) for about 2.5 s; down_left stays 0;
	# once up he's investigating near the thrower's position at the throw

func test_an_alarmed_guard_gets_up_still_alarmed() -> void
	# in the alarm a guard is knocked down: after he gets up, heist.is_alarm() and his chase state are unchanged

func test_the_blast_knocks_down_everyone_within_four_metres() -> void
	# a guard at 3 m and a player at 3.5 m go down for 3 s; a civilian at 5 m doesn't

func test_a_knocked_down_player_drops_his_bag_reachably() -> void
	# a player carrying a job item is knocked down by an object: the item is dropped, flies, and comes to rest on the navmesh (Part 2 Reach)

func test_knock_downs_are_loud() -> void
	# a spy on heist.make_noise: one call with radius KnockDowns.NOISE at the victim
```

- [ ] **Steps 2-4: Run (FAIL), implement, run (PASS).**
  - The object source: each physics tick, for every PhysBody with `thrown_by != 0` (or any flying body faster than `OBJECT_SPEED`), a swept segment against characters' chests (radius 0.6, the same geometry as `Bonk.hit`).
  - A thrown LimpBody counts as 60 kg.
- [ ] **Step 5: Commit.**

### Task 3: The real run

- [ ] **Step 1: A new scenario, `knock_downs`.**
  - The steps: bank, guards live; pick up a cafe chair (Part 2); throw it at the hall guard.
  - The checks:
    - "he went down (limp) and got up within 3.5 s";
    - "he isn't knocked out (down_left 0)";
    - "he investigated where the chair came from";
    - "the clatter was loud (a noise event)".
  - Then: punch a customer out, carry her (Part 1) and throw her at a second customer. Check "the second customer went down and got up".
  - Run `tools/playtest.sh knock_downs`. Expected: PASS.
- [ ] **Step 2: `tools/check.sh`, the QA review, the docs, the PR.**

---

## Milestone 9: sprint collisions, double bonks, and players (one PR)

### Task 4: Sprint collisions and double bonks

**Files:**
- Modify:
  - `scripts/gameplay/knock_down_watch.gd` (the player-pair check from each player's own synced `net_position` and `gait`, like `prop.gd:84-107`);
  - `scripts/gameplay/bonk.gd` (call `on_bonk` after a hit; ~:143-176).
- Test: `tests/unit/test_knock_downs.gd`

- [ ] **Step 1: Write the failing tests**

```gdscript
func test_two_sprinters_collide_and_both_fall() -> void
	# two players' net_positions closing at 6 m/s, both GAIT_SPRINT, within 0.8 m: both limp for 1.5 s

func test_walking_into_someone_never_knocks_down() -> void
	# closing at 3 m/s, GAIT_WALK: nobody falls

func test_no_chain_between_two_sprinters() -> void
	# they collide again 2 s after getting up: refused (immunity)

func test_a_second_bonk_knocks_down() -> void
	# bonk a civilian, then again 2 s later: she's down for 1.5 s; a third bonk 1 s after she's up is refused
```

- [ ] **Steps 2-4: Run (FAIL), implement, run (PASS).**
- [ ] **Step 5: The real run, session check case D4.** The host sprints into a sprinting client (two `--dev-` flags drive them: add `--dev-sprint-at=SECONDS` to `Network.parse_dev_args()`, with a test in `test_network.gd` and entries in the CLAUDE.md and README flag tables).
  - Expected:
    - both log `[knock] 1 down 1.5 s` and `[knock] 2 down 1.5 s`;
    - the client gets up within 1 m of where the host saw it rest;
    - the host logs no `[move] violation`.
  - Run `tools/session_check.sh`. Expected: its summary passes, D4 included.
- [ ] **Step 6: Commit.**

### Task 5: Feel, docs and the human checklist

- [ ] **Feel:**
  - a fall bark per kind, reusing the Bonk barks and adding three lines via `tr()` (then `python tools/i18n/extract.py`);
  - stars on the limp body for the knock-down's length (ToonBody's KO stars);
  - the camera's KO tilt on a knocked-down player.
- [ ] **The test:** `test_a_knock_down_shows_stars_for_its_length_only()` (ToonBody's `stars_visible()` while limp, false once up).
- [ ] **Docs:**
  - DECISIONS: knock-downs, with their values, the immunity and the crew limits;
  - PROGRESS, TESTING;
  - KNOWN_ISSUES: the ragdoll lines;
  - a `docs/PLAYTEST_REPORT.md` section labelled for humans: Are knock-downs funny or annoying? Is immunity long enough? Do sprint collisions get abused?
- [ ] **`tools/check.sh`, the QA review, the PR.**
