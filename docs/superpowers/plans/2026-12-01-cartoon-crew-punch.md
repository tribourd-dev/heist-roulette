# Cartoon crew and punching (step 1) Implementation Plan

> **For agentic workers:** REQUIRED SUB-SKILL: Use superpowers:subagent-driven-development (recommended) or superpowers:executing-plans to implement this plan task-by-task. Steps use checkbox (`- [ ]`) syntax for tracking.

**Goal:** Replace the crew's mannequin with a fully procedural cartoon body and add host-authoritative punching (issue #332).

**Architecture:**
- `ToonBody`: a `Node3D` of primitive meshes. A pure `pose_for(state)` / `pose_targets(pose, t)` pair drives it, and it's eased in `_process` from the player's synced `body_state()`.
- `Punches`: a heist child that owns punch rules on the host. It syncs `staggered` / `knocked_out` per peer and broadcasts `punched` events.
- The loud F takedown is removed; the punch replaces it.

**Tech Stack:** Godot 4.7.2, GDScript (typed, tabs), GUT 9.7.1, the project's `NetUtil.add_sync` replication.

**Spec:** `docs/superpowers/specs/2026-12-01-cartoon-crew-punch-design.md` (Step 1, §1–§6 and §5b; approved 2026-12-01)

## Global Constraints

- Godot 4.7.2 / GDScript; typed; `##` doc comment at the top of every new script; `.uid` files committed with their scripts.
- No imported or generated art: primitives built in code only. Needs go in `docs/ASSET_MANIFEST.md`.
- Movement, collision capsule, stealth and detection rules unchanged. `ToonBody` has **no collision objects**.
- Host-authoritative: clients only call `request_*` RPCs (`@rpc("any_peer","call_local","reliable")`, sender from `get_remote_sender_id()` falling back to the local id). The host validates and broadcasts.
- Player-facing text via `tr()` / `I18n.t()`; run `python tools/i18n/extract.py` after adding text.
- New features in their own scripts; hook into `player.gd`, `heist.gd`, `game.gd` minimally.
- Values from the spec:
  - PUNCH_COOLDOWN 0.6 s; PUNCH_WINDUP 0.15 s; PUNCH_REACH 1.6 m; sweep radius 0.35 m;
  - NPC KO uses `Takedowns.OUT_TIME` (45 s) and `NOISE_RADIUS` (10 m); alarmed guard / officer stagger 1.5 s / 1.0 s;
  - crew stagger 1.2 s; second hit within 4 s → crew KO 3 s (CREW_KO_TIME); KO immunity 6 s after getting up;
  - crew punch noise radius 4 m.
- `tools/check.sh` must print CHECK PASSED. Dev runs (`--dev-stealth-run`, `--dev-tools-run`, `--dev-job-run`, `--dev-tutorial-run` both parts, `--dev-restraint-run`) keep passing.

## Review Focus

1. **Remote players under lag** (`--net-delay=150`): the punch must feel instant to the puncher, others see the swing, and nobody sees a stale KO pose after waking. Test: Task 7 session check F.
2. **Pose priority collisions** (e.g. a tied player who gets knocked out, a carrier who's grabbed): exactly one pose wins, per spec §5b.6. Test: Task 1 `test_pose_priority_matches_the_spec`.
3. **Griefing:** chain-punching a teammate must never keep them down past 3 s or stop them for good. Test: Task 3 `test_ko_immunity_after_waking`.
4. **Hold-to-toggle and gamepad:** RT punches, and a punch never latches or unlatches E/T. Test: Task 4 `test_punch_press_leaves_toggle_latches`.
5. **Play again mid-stagger:** all punch state clears on a new heist. Test: Task 3 `test_reset_clears_punch_state`.

---

### Task 1: ToonBody: shapes and pure poses

**Files:**
- Create: `scripts/gameplay/toon_body.gd` (+ `.uid`)
- Test: `tests/unit/test_toon_body.gd`

**Interfaces:**
- Produces:
  - `class_name ToonBody extends Node3D`.
  - `static func pose_for(s: Dictionary) -> String`, returning one of `"none","ko","tied","dragged","grabbed","hands_up","stagger","punch","aim","carry","crouch_walk","crouch","run","walk","idle"`. Keys read from `s`: `escaped, spectating, knocked_out, tied, dragged, held, cuffed, staggered, punching, aiming, carrying, crouching, speed` (float m/s), `holding` (tool/weapon id or "").
  - `static func pose_targets(pose: String, t: float) -> Dictionary`: part name (`body, head, mitt_l, mitt_r, foot_l, foot_r`) → `{pos: Vector3, rot: Vector3, scale: Vector3}` in body space at time `t` (s).
  - `func apply_state(s: Dictionary, delta: float) -> void`: picks the pose and eases parts toward its targets (`1 - exp(-12*delta)`).
  - `func set_look(outfit: Dictionary, player_color: Color, mask_look: Dictionary) -> void`.
  - `func punch_now(right: bool) -> void`: starts a PUNCH_TIME (0.35 s) swing locally.
  - `func mask_node() -> MeshInstance3D`.
  - `var built: bool`.
  - Constants: `PUNCH_TIME := 0.35`; `PARTS: Array[String]`.
- Shapes and proportions as spec §1 (body capsule r 0.38 h 1.0 at y 0.75; head sphere r 0.3 at y 1.45; mitts r 0.12; feet flattened capsules; a belt torus in the player colour; eyes hidden when masked).

- [ ] **Step 1: Write the failing tests** in `tests/unit/test_toon_body.gd`:
  - `test_pose_priority_matches_the_spec`:
    - `pose_for({"knocked_out":true,"tied":true})=="ko"`
    - `pose_for({"tied":true,"held":true})=="tied"`
    - `pose_for({"dragged":true,"cuffed":true})=="dragged"`
    - `pose_for({"held":true,"cuffed":true})=="grabbed"`
    - `pose_for({"cuffed":true,"staggered":true})=="hands_up"`
    - `pose_for({"staggered":true,"punching":true})=="stagger"`
    - `pose_for({"punching":true,"aiming":true})=="punch"`
    - `pose_for({"aiming":true,"carrying":true})=="aim"`
    - `pose_for({"carrying":true,"crouching":true})=="carry"`
    - `pose_for({"crouching":true,"speed":1.0})=="crouch_walk"`
    - `pose_for({"crouching":true})=="crouch"`
    - `pose_for({"speed":5.0})=="run"`
    - `pose_for({"speed":1.5})=="walk"`
    - `pose_for({})=="idle"`
    - `pose_for({"escaped":true,"knocked_out":true})=="none"`
  - `test_every_pose_has_targets_for_every_part`: each pose above except "none" returns all 6 parts, finite values.
  - `test_poses_read_differently`: for every pair of poses, the summed part-position distance at t=0.5 is > 0.15 (no two poses look alike).
  - `test_ko_and_tied_lie_down`: body `pos.y` < 0.5 for "ko" and "tied"; > 0.6 for "idle".
  - `test_hands_up_mitts_above_head`: both mitts' y > head y for "hands_up".
  - `test_walk_bobs`: body y differs between t=0.0 and t=0.25 for "walk"; is constant ±0.02 for "aim".
  - `test_no_collision`: a built `ToonBody` (force build) has no `CollisionObject3D` or `CollisionShape3D` descendants.
  - `test_eyes_hide_when_masked`: after `set_look(..., {"style":"box"})` with masked state, the eye meshes are invisible.
- [ ] **Step 2: Run** `"$(godot_bin)" --headless --path . -s addons/gut/gut_cmdln.gd -gconfig= -gtest=res://tests/unit/test_toon_body.gd -gexit`. Expected: FAIL (ToonBody not found).
- [ ] **Step 3: Implement `toon_body.gd`.** Headless builds no meshes unless `force_build` (mirror `NpcBody.should_build()`). Pose motion: walk/run bob at 2 per stride with frequency ∝ speed, lean ≤ 12°; crouch squashes the body to 0.7 in y; carry waddles (roll ±6°); stars and squash juice live in the VFX task, not here.
- [ ] **Step 4: Run the test.** Expected: PASS.
- [ ] **Step 5: Commit** `git add scripts/gameplay/toon_body.gd* tests/unit/test_toon_body.gd && git commit -m "ToonBody: procedural cartoon body and poses (#332)"`.

### Task 2: Remote players wear ToonBody

**Files:**
- Modify: `scripts/gameplay/player.gd` (`body_state()` at ~408; the `CrewBody.attach(self)` call at ~166; the `crew_body_hidden` metas at ~281 and ~546)
- Delete: `scripts/gameplay/crew_body.gd` (+ `.uid`), `tests/unit/test_crew_body.gd`, `tools/crew_contact_sheet.gd` (+ `.uid`)
- Create: `scripts/gameplay/toon_crew.gd` (+ `.uid`): the attachment that hides the capsule bits and feeds `ToonBody` (the role `CrewBody` had); `tools/toon_contact_sheet.gd` (+ `.uid`)
- Test: `tests/unit/test_toon_crew.gd`

**Interfaces:**
- Consumes: `ToonBody.apply_state`, `set_look`, `punch_now`, `mask_node`.
- Produces:
  - `player.body_state()` gains keys `holding: String` (`heist.carried_tool(id)`), `dragged: bool` (`hostages.drags` has `"player:<id>"`), `staggered: bool`, `knocked_out: bool` (from `Punches`, Task 3; `false` until it exists), `airborne: bool` (`not is_on_floor()`), `escaped: bool`, `punching: bool` (true for `ToonBody.PUNCH_TIME` after a punch starts).
  - `class_name ToonCrew extends Node3D` with `static func attach(p: Node3D, force_build := false) -> ToonCrew` (same contract as the old `CrewBody.attach`).
  - The capsule hiding keeps the meta name `crew_body_hidden` so `player.gd`'s checks still work.
  - `speed` is measured from the remote copy's real motion, as `CrewBody` did.

- [ ] **Step 1: Port `test_crew_body.gd`'s behaviours to `tests/unit/test_toon_crew.gd`:**
  - `test_attach_hides_capsule_bits`: Body, ColourBand, TrimBand and Head/Mask are invisible with the meta set.
  - `test_outfit_and_mask_follow_profile`
  - `test_own_player_has_no_body`
  - `test_body_state_new_keys`: holding, dragged, staggered, knocked_out, airborne, escaped, punching are present with the right types.
- [ ] **Step 2: Run.** Expected: FAIL.
- [ ] **Step 3: Implement** `ToonCrew`, the `body_state()` keys, and swap the attach call; delete the mannequin crew files. `tools/toon_contact_sheet.gd` renders every Task 1 pose side by side, labelled (pattern: the deleted `crew_contact_sheet.gd`); run with `"$(godot_bin)" --path . -s tools/toon_contact_sheet.gd`, which saves `user://toon_contact_sheet.png`.
- [ ] **Step 4: Run** the new test plus `test_player*.gd`, `test_masks*.gd`. Expected: PASS. Then `tools/smoke_test.sh`: PASS.
- [ ] **Step 5: Commit** "Remote crew wear ToonBody; mannequin crew retired (#332)".

### Task 3: Punches on the host (rules, sync, takedown changes)

**Files:**
- Create: `scripts/gameplay/punches.gd` (+ `.uid`)
- Modify:
  - `scripts/gameplay/heist.gd`: add the child next to Takedowns; `can_act()` also false while staggered or knocked out; `get_punches()`.
  - `scripts/gameplay/takedowns.gd`: remove the "brute" offer and kind; a noticed silent attempt returns `{}`, so the hold fails.
  - `scripts/gameplay/objective_tracker.gd`: "brawler" counts `punched` with `result == "ko"` on an NPC.
  - `scripts/gameplay/restraints.gd`: a stagger or KO of the grabber ends their grab; a victim's own actions end.
  - `scripts/gameplay/hostages.gd`, `scripts/gameplay/player.gd` (`_end_takedown` / active holds): cancel on stagger.
- Test: `tests/unit/test_punches.gd`; update `test_takedowns.gd`, `test_pay_phone.gd:111`, `test_sfx.gd:108`.

**Interfaces:**
- Consumes: `Takedowns.OUT_TIME`, `Takedowns.NOISE_RADIUS`; `npc.knock_out(seconds)`; `heist.drop_bag_of(id)`, `heist.drop_item_of(id)`, `heist.make_noise(pos, r)`, `heist.can_act(id)`, `heist.get_player(id)`, `heist.get_visible_players()`, `heist.is_alarm()`.
- Produces:
  - `class_name Punches extends Node`, group `"punches"`.
  - Constants: `COOLDOWN := 0.6, WINDUP := 0.15, REACH := 1.6, RADIUS := 0.35, CREW_STAGGER := 1.2, CREW_KO := 3.0, COMBO_WINDOW := 4.0, KO_IMMUNITY := 6.0, ALARM_STAGGER := 1.5, OFFICER_STAGGER := 1.0, CREW_NOISE := 4.0`.
  - Synced: `var staggered := {}` and `var knocked_out := {}` (peer → seconds left).
  - `@rpc("any_peer","call_local","reliable") func request_punch(aim: Vector3) -> void`.
  - `@rpc("authority","call_local","unreliable") func _show_swing(peer: int) -> void` (remote swing).
  - `func is_staggered(peer: int) -> bool`, `func is_knocked_out(peer: int) -> bool`.
  - Static: `func resolve(kind: String, alarmed: bool, officer: bool, hits_recent: int, immune: bool) -> Dictionary` returning `{result: "ko"|"stagger"|"none", seconds: float}`.
  - `func punch_target(puncher: int, aim: Vector3) -> Node3D` (the host sweep).
  - `func reset() -> void`.
  - Emits `heist_event("punched", {by, target, kind: "guard"|"civilian"|"officer"|"crew"|"whiff", result})`. An NPC KO also emits `heist_event("takedown", {by, target, silent: false})`.

- [ ] **Step 1: Write failing tests** in `tests/unit/test_punches.gd` (fixture pattern: `test_hostages.gd` / `test_skill_checks.gd`, a real heist with fake players):
  - `test_resolve_table`, every spec §3 row:
    - guard not alarmed → ko 45;
    - guard alarmed → stagger 1.5;
    - officer → stagger 1.0;
    - civilian → ko 45;
    - crew first → stagger 1.2;
    - crew second within window → ko 3.0;
    - crew immune → stagger.
  - `test_cooldown_and_refused_requests_count`
  - `test_reach_and_line_of_sight`: hit at 1.4 m; miss at 2.0 m; miss through a wall.
  - `test_windup_lets_a_target_step_away`: target moved out of reach during WINDUP → whiff.
  - `test_crew_stagger_drops_bag_tool_and_weapon`
  - `test_second_hit_knocks_out_then_wakes`
  - `test_ko_immunity_after_waking`: KO → wake → immediate punches only stagger for 6 s.
  - `test_no_hits_on_downed_targets`: tied, out cold and cowering targets take nothing.
  - `test_spectators_unmasked_and_full_hands_cant_punch`
  - `test_stagger_breaks_a_grab_and_cancels_holds`
  - `test_npc_ko_makes_noise_and_emits_takedown`
  - `test_reset_clears_punch_state`
  - `test_can_act_false_while_staggered_or_ko`
- [ ] **Step 2: Run.** Expected: FAIL.
- [ ] **Step 3: Implement** `punches.gd` and the listed modifications.
  - Timing: the host waits WINDUP with a timer per request, then sweeps (`PhysicsShapeQueryParameters3D`, sphere `RADIUS`, cast from the chest along `aim` clamped to horizontal ±30°, against players and NPCs; line of sight with `DoorSwing.SIGHT_MASK`).
  - Officers are guards with the officer flag that `police.gd` sets (check how `police.gd` marks them).
  - Update `test_takedowns.gd` (no brute; a noticed silent attempt returns `{}`), `test_pay_phone.gd` (a caller is stopped by a punch), `test_sfx.gd` (`is_quiet` for a `punched` KO is false).
- [ ] **Step 4: Run** `test_punches`, `test_takedowns`, `test_pay_phone`, `test_sfx`, `test_restraints`, `test_hostages`, `test_objective_tracker*`. Expected: PASS.
- [ ] **Step 5: Commit** "Punches on the host; the punch replaces the loud takedown (#332)".

### Task 4: The punch on the player's side

**Files:**
- Modify: `scripts/gameplay/player.gd`:
  - input: `fire` with empty hands → `request_punch`;
  - stagger speed clamp to walk, no sprint;
  - KO: camera roll 80° plus a grey tint, no input;
  - status line;
  - `body_state().punching`.
- Modify: `scripts/ui/hud_declutter.gd`: a `"fire"` hint "{fire} — Punch", shown when punchable.
- Test: `tests/unit/test_punch_input.gd`

**Interfaces:**
- Consumes: `Punches.request_punch`, `is_staggered`, `is_knocked_out`, `_show_swing`; `ToonBody.PUNCH_TIME`.
- Produces: `static func can_punch(hands_empty: bool, weapon: bool, free: bool, masked: bool) -> bool` in `player.gd` (pure); `static func punch_speed_cap(staggered: bool, base: float) -> float`.

- [ ] **Step 1: Write failing tests:**
  - `test_can_punch_rules`: every combination; a weapon in hand → false (fire stays fire).
  - `test_staggered_walks_only`
  - `test_punch_press_leaves_toggle_latches`: with hold_to_toggle on and E latched, a punch press keeps `_latched["interact"]`.
  - `test_punch_hint_rules`: the hint shows only when masked, hands empty and something punchable in reach; it drops out after one punch.
- [ ] **Step 2: Run.** Expected: FAIL.
- [ ] **Step 3: Implement.** The client plays `punch_now` on its own first-person mitts at once (Task 5) and calls `request_punch.rpc_id(1, aim)`.
- [ ] **Step 4: Run** the new test plus `test_hud_declutter`, `test_player*`. Expected: PASS.
- [ ] **Step 5: Commit** "Punch input, stagger and knock-out on the player (#332)".

### Task 5: First-person mitts

**Files:**
- Modify: `scripts/gameplay/fp_hands.gd`: glove model → primitive mitts (radius `MITT_R := 0.035` in camera space, outfit colour, player-colour cuff); idle low pose with empty hands; `func punch(right: bool) -> void` animates a 0.35 s jab (wind-up 0.1, strike 0.1, recover 0.15).
- Test: update `tests/unit/test_fp_hands.gd` (or the existing hands test).

**Interfaces:**
- Consumes: player outfit colour (the `body_state()` `outfit_look`).
- Produces: `FpHands.punch(right: bool)`; the mitt meshes are named `MittL` / `MittR`.

- [ ] **Step 1: Write failing tests:**
  - `test_mitts_replace_gloves`: no "fp_glove" item model is used.
  - `test_empty_hands_show_both_mitts_low`
  - `test_punch_moves_mitt_forward_then_back`: the mitt's z at 0.15 s is < its z at 0.0 and at 0.4 s.
  - The existing grip tests still pass.
- [ ] **Step 2–4:** Run (FAIL), implement, run (PASS).
- [ ] **Step 5: Commit** "First-person cartoon mitts with a jab (#332)".

### Task 6: Feedback: VFX, sounds, captions, juice, tutorial lines

**Files:**
- Modify:
  - `scripts/vfx/vfx.gd`: `"punched"` → a bonk puff at the target's head; a KO adds stars on the ToonBody head (crew) or NPC head until they're up.
  - `scripts/audio/sfx.gd`: `"punched"` → hit/whiff by `result` with the closest Kenney sounds.
  - captions "[Bonk]" / "[Whoosh]";
  - `ToonBody` juice: land squash, start stretch, stop jiggle, hit squash, mask pop;
  - `scripts/gameplay/tutorial.gd`: part 3's loud-takedown lines name the punch ("A punch works too, but everyone hears it").
- Modify: `docs/ASSET_MANIFEST.md` (the cartoon bonk/whoosh/boing sounds needed; a final toon character pass).
- Test: extend `test_vfx*.gd`, `test_sfx.gd`, `test_captions*.gd`, `test_toon_body.gd` (`test_juice_returns_to_rest`).

- [ ] **Step 1–4:** failing tests (puff and stars spawn and clear when the KO ends; sfx picks hit vs whiff; caption text; juice offsets return to 0 within 0.5 s), then implement, then pass. Run `python tools/i18n/extract.py`, then `--check`.
- [ ] **Step 5: Commit** "Punch feedback: bonk, stars, sounds, captions, juice (#332)".

### Task 7: End-to-end proof and docs

**Files:**
- Modify:
  - `tools/session_check.sh`: section **F**, a client punches the host twice. Host log `[punch]` lines: stagger, drop, KO, wake; under `--net-delay=150`. Uses a new dev flag only if needed (add it to `Network.parse_dev_args()` with a `test_network.gd` test, CLAUDE.md and README).
  - `scripts/dev/scenarios.gd`: a `punch` scenario, bank masked. Punch a guard (KO and noise), a civilian (KO and panic), and whiff; shots `punch_swing`, `punch_bonk`, `punch_stars`.
  - `tools/playtest.sh` if a seed is needed.
- Modify docs: `docs/DESIGN.md` (punch, cartoon crew), `docs/KNOWN_ISSUES.md` K7, `docs/PROGRESS.md`, `docs/TESTING.md`, `docs/PERFORMANCE.md` (the new perf number), README controls (LMB punch), `docs/qa/rpc-audit.md` (`request_punch`).

- [ ] **Step 1:** Write session check F and the `punch` scenario; run each; confirm they fail before Tasks 3–4 are complete (if built in order, confirm by temporarily disabling `request_punch`).
- [ ] **Step 2:** All dev runs pass: stealth, tools (bank, jewelry), job, assault, restraint, both tutorial parts.
- [ ] **Step 3:** `--perf=12` windowed with 3 joined bot clients (`--join --bot`) near the host; frame time no worse than the PERFORMANCE.md baseline.
- [ ] **Step 4:** Windowed screenshots: the contact sheet, the punch scenario shots, a 2-window crew view.
- [ ] **Step 5:** `tools/check.sh` prints CHECK PASSED. Independent QA review (`.claude/agents/qa-reviewer.md`); fix findings with RED→GREEN tests. Commit "Punch scenario, session check F, docs (#332)".
