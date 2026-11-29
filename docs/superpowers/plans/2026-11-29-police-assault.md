# Police Assault (Overtime) Implementation Plan

> **For agentic workers:** REQUIRED SUB-SKILL: Use superpowers:subagent-driven-development (recommended) or superpowers:executing-plans to implement this plan task-by-task. Steps use checkbox (`- [ ]`) syntax for tracking.

**Goal:** When the police timer hits zero, officers storm the building in waves (overtime) instead of the heist failing; the crew can still escape, and a capped assault clock ends it.

**Architecture:** `heist.gd` gains a last enum state `ASSAULT` and an `assault_left` clock. A new `Police` node (child of heist.gd, like `Surprises`) schedules waves and builds officers on every peer by RPC: guards (`guard.gd`) with `police := true`. Officers and, during ASSAULT, chasing guards only chase players they can see, and search the last seen spot otherwise (#224's `search()`). Each level declares `police_entries()`.

**Tech Stack:** Godot 4.7.2, GDScript (typed, tabs), GUT 9.7.1, `tools/check.sh`, the playtest runner (`scripts/dev/scenarios.gd`).

**Spec:** `docs/superpowers/specs/2026-11-29-police-assault-design.md` (approved). Read it before Task 1.

## Global Constraints

- Branch per CLAUDE.md: `226-police-assault` from fresh `main`; `tools/check.sh` → `CHECK PASSED` before the PR; `Closes #226` isn't used (the spec issue is closed). Open a build issue first ("Build: police assault (#226 spec)") and close it from the PR.
- Non-lethal: officers cuff (`heist.cuff`), no guns, damage or health.
- Values: assault clock **75 / 60 / 45 s** (easy / normal / hard); officers per wave **2 / 2 / 3**; wave interval **20 s**; first wave at 0 s; officer speed = guard `CHASE_SPEED` (4.0).
- Police entries: **≥ 2 per real level**, each **≥ 12 m** from the green zone (`heist.VAN_ZONE`), on the navmesh.
- No assault in `training` or the tutorial: there, zero on the timer fails as today.
- `ASSAULT` is appended **last** to `enum State` (`STATE_ESCAPED := 3` is hard-coded in `progression.gd` and `objective_tracker.gd`).
- `is_alarm()` stays true during ASSAULT; add `is_assault()`; `is_active()` includes ASSAULT.
- Bump `Network.PROTOCOL_VERSION` (new synced state, new RPC).
- Player-facing text is translatable (`tr()` / `I18n.t()` / `I18n.pack()`); run `python3 tools/i18n/extract.py` and draft the 5 languages (marked for review, as before).
- Officers look different from guards: **black** body, POLICE label, hi-vis yellow band.

## Review Focus

- **A client that joins or reconnects mid-assault** must see the officers already inside (they're built by RPC, so a late joiner misses past RPCs) → Task 3 adds `test_late_joiner_gets_existing_officers`.
- **Play again or a job change during the assault** must remove every officer and reset `assault_left` → Task 3 `test_restart_removes_officers`.
- **A player cuffed while standing in the green zone** as the van leaves: same as today (cuffed players don't escape) → Task 1 `test_cuffed_in_zone_doesnt_escape_during_assault`.
- **Mirrored layouts:** entries go through `Level._m()` and stay ≥ 12 m from the van → Task 2 tests both seeds 0 and 1 (odd = mirrored).
- **The saboteur cuffed by police** while the crew escapes: the crew still wins → Task 1 `test_saboteur_cuffed_crew_escapes_wins`.

---

### Task 1: The ASSAULT phase and its clock

**Files:**
- Modify: `scripts/gameplay/difficulty.gd` (TABLE: add `assault`, `officers`)
- Modify: `scripts/gameplay/heist.gd` (enum, `is_assault`, `is_alarm`, `is_active`, `_physics_process`, `get_interaction`/`request_interact` van rule, `_escape`, `reset_state`, sync list)
- Modify: `scripts/gameplay/negotiation.gd`, `scripts/gameplay/hostages.gd` (no time added during ASSAULT)
- Modify: `scripts/autoload/network.gd` (`PROTOCOL_VERSION` += 1)
- Test: `tests/unit/test_assault.gd`

**Interfaces:**
- Produces: `heist.State.ASSAULT`; `heist.assault_left: float` (synced); `heist.is_assault() -> bool`; `heist.assault_enabled() -> bool` (false in `training` / tutorial); heist events `assault_started` {} and `assault_sealed` {}; `Difficulty.value(tier, "assault") -> float`, `Difficulty.value(tier, "officers") -> int`.

- [ ] **Step 1: Write the failing tests** in `tests/unit/test_assault.gd` (same heist + FakePlayer setup as `tests/unit/test_guard_search.gd`):
  - `test_timer_zero_starts_the_assault`: raise the alarm, set `time_left = 0.05`, `_physics_process(0.1)` → `state == State.ASSAULT`, `is_alarm()` and `is_assault()` true, `assault_left == 60.0` (normal), event `assault_started` emitted.
  - `test_no_assault_in_training`: `level_id = "training"` → the same steps end in `State.FAILED`.
  - `test_assault_clock_seals_the_building`: in ASSAULT, step past 60 s → `State.FAILED`, `result_text` contains "SWAT sealed the building", event `assault_sealed`.
  - `test_tier_values`: assault 75/60/45 and officers 2/2/3 for easy/normal/hard.
  - `test_van_can_leave_empty_during_assault`: ASSAULT, `cash == 0`, the player in the van zone → `get_interaction("van", id)` is not info-only, and `request_interact("van")` ends in `State.ESCAPED`.
  - `test_van_still_needs_loot_before_the_assault`: ALARM, `cash == 0` → "Secure some loot first" (info-only).
  - `test_negotiator_and_hostages_add_no_time_in_assault`: ASSAULT → `negotiation.step(…)` releasing a hostage leaves `assault_left` and `time_left` unchanged.
  - `test_cuffed_in_zone_doesnt_escape_during_assault` and `test_saboteur_cuffed_crew_escapes_wins` (Review Focus).
- [ ] **Step 2: Run** `tools/test.sh` → the new tests fail.
- [ ] **Step 3: Implement.**
  - `difficulty.gd`: per tier, `"assault": 75.0 / 60.0 / 45.0`, `"officers": 2 / 2 / 3`.
  - `heist.gd`:
    - `enum State { STAGING, CASING, ALARM, ESCAPED, FAILED, ASSAULT }`;
    - `is_alarm()` returns ALARM or ASSAULT; `is_active()` includes ASSAULT;
    - in `_physics_process`, at `time_left <= 0`: `_start_assault()` if `assault_enabled()`, else today's fail;
    - in ASSAULT, count `assault_left` down and `_end(State.FAILED, I18n.pack("SWAT sealed the building. The crew is busted."))` at zero;
    - the van rule `cash <= 0` and `elif cash > 0` apply only when not `is_assault()`;
    - `reset_state` sets `assault_left = 0.0`;
    - add `assault_left` to the synced properties.
  - `negotiation.gd` / `hostages.gd`: return early from anything that changes `time_left` when `heist.is_assault()`.
  - `network.gd`: bump the protocol version.
- [ ] **Step 4: Run** `tools/test.sh` → all pass (fix any existing test that reads `State` by number).
- [ ] **Step 5: Commit** "Assault phase: overtime clock, van rule, no extra time (#226)".

### Task 2: Police entries per level

**Files:**
- Modify: `scripts/levels/level.gd` (`police_entries()` default `[]`; a helper for a closed breach gap)
- Modify: `scripts/levels/bank_level.gd`, `jewelry_level.gd`, `casino_level.gd`, `depot_level.gd` (override `police_entries()`; bank: two new breach gaps)
- Test: `tests/unit/test_police_entries.gd`

**Interfaces:**
- Produces: `Level.police_entries() -> Array[Vector3]` (already mirrored, floor height); `Level.open_breaches() -> void` (opens the bank's breach gaps; a no-op elsewhere).

- [ ] **Step 1: Write the failing tests**, building each level as `tests/unit/test_levels.gd` does:
  - `test_every_real_level_has_two_entries`: bank, jewelry, casino, depot → `police_entries().size() >= 2`; training → 0.
  - `test_entries_are_far_from_the_van`: for every entry, flat distance to `HeistScript.VAN_ZONE.get_center()` ≥ 12.0, for layout seeds 0 and 1.
  - `test_entries_are_on_the_navmesh`: after the navmesh bakes (`await wait_physics_frames(3)`), `NavigationServer3D.map_get_closest_point(map, e).distance_to(e) < 0.6`.
  - `test_bank_breaches_block_until_opened`: the breach blockers have `collision_layer == 1` before `open_breaches()` and 0 after.
- [ ] **Step 2: Run** → fail.
- [ ] **Step 3: Implement** the spots the spec proposes:
  - bank: a north fire exit behind the vault, and an east side door in the main hall, as wall gaps baked into the navmesh, each closed by a blocker that isn't in `_nav`;
  - jewelry: the east front door and the stock room;
  - casino: the staff door and the security office;
  - depot: the east and west fence breaches, and the office door.
  - Confirm each against the layout ASCII at the top of the level file.
- [ ] **Step 4: Run** → pass.
- [ ] **Step 5: Commit** "Police entries for every target (#226)".

### Task 3: Officers and waves

**Files:**
- Create: `scripts/gameplay/police.gd` (class `Police`, child of heist.gd)
- Modify: `scripts/gameplay/guard.gd` (`police` mode; sight-only chase during ASSAULT)
- Modify: `scripts/gameplay/heist.gd` (create `Police`; `get_guards()` includes officers; `_start_assault` calls `_police.begin()`; `reset_state` calls `_police.reset()`)
- Test: `tests/unit/test_police.gd`

**Interfaces:**
- Consumes: Task 1's `is_assault()`, `assault_left`, `Difficulty "officers"`; Task 2's `Level.police_entries()`, `Level.open_breaches()`; #224's `Guard.search(point)`, `Guard.can_spot(p)`.
- Produces:
  - `Police.wave_times(clock: float, interval: float) -> Array[float]` (static; normal → `[0, 20, 40]`);
  - `Police.begin() -> void` (host);
  - `Police.reset() -> void`;
  - `Police.officers: Array[Node3D]`;
  - RPC `Police.spawn_officer(officer_name: String, pos: Vector3)` (authority, call_local, reliable);
  - `Guard.police: bool`;
  - heist event `officers_arrived` {entry: int, count: int}.

- [ ] **Step 1: Write the failing tests:**
  - `test_wave_schedule`: `wave_times(60, 20) == [0.0, 20.0, 40.0]`; `wave_times(45, 20) == [0.0, 20.0, 40.0]`; `wave_times(75, 20) == [0.0, 20.0, 40.0, 60.0]`.
  - `test_first_wave_arrives_at_once`: start the assault → `police.officers.size() == 2` within one physics step, placed at two different entries (round-robin).
  - `test_officers_spawn_alerted_and_cuff_on_contact`: an officer 0.5 m from a free player → after `_physics_process(0.1)`, the player is in `cuffed_ids`.
  - `test_officers_only_chase_who_they_see`: a player behind a wall (no `can_spot`) and none visible → the officer doesn't move toward them. After seeing then losing them, `is_investigating()` is true, at the last seen spot.
  - `test_taser_and_warning_shot_work_hold_up_and_takedown_dont`: `knock_out(10)` stops the officer; `take_cover(4)` stops it; `weapons._can_hold_up(officer)` and `takedowns._can_be_taken_down(officer)` are false.
  - `test_restart_removes_officers`, `test_late_joiner_gets_existing_officers` (Review Focus): the host keeps `officers`. `Police._on_player_connected(peer_id: int)`, connected to `Network.player_connected`, calls `spawn_officer.rpc_id(peer_id, name, pos)` for each live officer. Test it through a pure helper, `Police.replay_list() -> Array` of `[name, position]`, which `_on_player_connected` sends.
- [ ] **Step 2: Run** → fail.
- [ ] **Step 3: Implement.**
  - `guard.gd`:
    - `var police := false`;
    - in police mode, `_ready` makes the body black with a hi-vis band and a POLICE label;
    - `alerted` is forced true; there's no patrol.
    - In `_physics_process`, when `heist.is_assault()` (police, or any guard), the chase target is the nearest player for whom `can_spot(p)` is true. With none, `search(last_seen)` once, then idle-sweep.
    - Outside ASSAULT, `_chase` behaves as today.
  - `police.gd`:
    - on the host, a timer over `wave_times(Difficulty "assault", 20.0)`;
    - each wave spawns `Difficulty "officers"` officers by `spawn_officer.rpc`, at entries chosen round-robin, with names `Officer%d`;
    - officers are added as children of the level, so guard sync paths match on every peer;
    - it calls `level.open_breaches()` at `begin()` and emits `officers_arrived`.
  - `heist.gd`: create `_police` next to `_surprises`; `get_guards()` returns `_guards + _police.officers`.
- [ ] **Step 4: Run** → pass, plus `--dev-tools-run` still prints `done: vault opened by drill=true, by teller=true`.
- [ ] **Step 5: Commit** "Officers and waves: police-mode guards, sight-only chase in the assault (#226)".

### Task 4: Presentation, results and achievements

**Files:**
- Modify: `scripts/gameplay/game.gd` (`_banner_text`: the assault headline)
- Modify: `scripts/audio/music.gd` (ASSAULT → the "alarm" phase at full layers, plus a one-shot `assault` stinger)
- Modify: `scripts/ui/captions.gd` (ASSAULT → "[Police burst in]")
- Modify: `scripts/gameplay/lighting.gd`, `scripts/gameplay/session.gd`, `scripts/audio/barks.gd`, `scripts/dev/scenarios.gd` (each `State.ALARM` check also accepts ASSAULT)
- Modify: `scripts/audio/barks.gd` (police `assault` lines: "Police! Get down!", "Hands where I can see them!", plus one of your own)
- Modify: `scripts/audio/sfx.gd` (`assault_started` global siren sting; `officers_arrived` door kick at the entry; `assault_sealed`)
- Modify: `scripts/gameplay/achievements.gd` (PHOTO_FINISH needs `not assault`; new `HOT_EXIT` "Hot exit": escape during the police assault)
- Modify: `scripts/autoload/telemetry.gd` (`record_heist` adds `assault: bool`)
- Modify: `locale/*` (extract and draft the 5 languages), `docs/achievements.md`, `docs/DESIGN.md` (rules section)
- Test: extend `tests/unit/test_assault.gd`, `test_music.gd`, `test_achievements.gd`, `test_barks.gd`

**Interfaces:**
- Consumes: Task 1's state and events.
- Produces: achievement id `HOT_EXIT`; music `stem_path("assault", 0)`; caption cue for ASSAULT.

- [ ] **Step 1: Write the failing tests:**
  - `test_banner_in_assault`: the headline starts with "THE POLICE ARE STORMING THE BUILDING!" and shows `ceil(assault_left)`.
  - `test_music_phase_for_assault`: `phase_for(State.ASSAULT, true) == "alarm"`, `layers_for("alarm", 0, 0.0) == 3`, and the stinger path is `"res://assets/music/shared/assault.ogg"`.
  - `test_caption_for_assault`: `cues({state: ALARM…}, {state: ASSAULT…})` contains "[Police burst in]".
  - `test_photo_finish_not_in_assault` and `test_hot_exit`.
  - `test_assault_barks_exist`: `Barks.LINES.police.assault.size() >= 3`.
  - `test_sfx_events`: `test_sfx`'s scan passes (new events have entries).
- [ ] **Step 2: Run** → fail.
- [ ] **Step 3: Implement** the edits listed under Files. The results text comes from `_end`, so the "Escaped during the assault!" line is `_escape()` choosing that text when `is_assault()`.
- [ ] **Step 4: Run** `tools/test.sh`, `tools/lint.sh`, `python3 tools/i18n/extract.py --check` → pass.
- [ ] **Step 5: Commit** "Assault presentation: banner, music, captions, barks, sounds, achievements (#226)".

### Task 5: Scripted check and the PR

**Files:**
- Modify: `scripts/dev/scenarios.gd` (new scenario `assault`: start the bank heist; force `time_left = 0.1`; log waves from 2 entries; a player near the van holds E and escapes; a second run with the player in the vault, who is cuffed before reaching the van)
- Modify: `tests/unit/test_scenarios.gd` (the scenario is registered)
- Modify: `docs/TESTING.md` (how to run it)

- [ ] **Step 1:** Add the scenario and its registration test. `tools/playtest.sh assault` (or the runner's documented form) → the report's checks all pass.
- [ ] **Step 2:** `tools/check.sh` → `CHECK PASSED`.
- [ ] **Step 3:** An independent QA review (`.claude/agents/qa-reviewer`) of the branch. Fix findings.
- [ ] **Step 4:** PR "Police assault (overtime) (#226 spec)" closing the build issue. Merge only when CI is green and the branch is up to date (CLAUDE.md).
- [ ] **Step 5:** Note for the owner: tuning (clock, waves) is for a **human playtest**.
