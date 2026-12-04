# Vault routes framework Implementation Plan

> **For agentic workers:** REQUIRED SUB-SKILL: Use superpowers:subagent-driven-development (recommended) or superpowers:executing-plans to implement this plan task-by-task. Steps use checkbox (`- [ ]`) syntax for tracking. Each task is its own GitHub issue (number next to the title): claim it before you start (`gh issue edit N --add-assignee @me`), one PR per task, `Closes #N`.

**Goal:** the shared pieces every room track builds on (room-roles data, the crew's notebook and key passes, levers and errands), and the player-facing loop: the prep board, three generated routes on the van's board, the route as the main objective, the route run, and the Heisting for Dummies manual.

**Architecture:** pure data and rules in small `class_name` scripts under `scripts/levels/grand_bank/` (unit-tested without scenes), host-authoritative nodes synced with `NetUtil.add_sync`, UI built in code under `scripts/ui/`, and one-line hooks into `grand_bank_level.gd`, `heist.gd` and `hud.gd`. Room mechanics live in their own scripts under `scripts/levels/grand_bank/roles/`, loaded from their data row, so the room tracks never edit framework files.

**Tech Stack:** Godot 4.7.2, typed GDScript (tabs, `##` doc comment on every script), GUT 9.7.1, the dev flags in `CLAUDE.md`.

**Spec:** `docs/superpowers/specs/2026-12-03-grand-bank-vault-routes-design.md` (section numbers below are the spec's).

## Global Constraints

- Godot 4.7.2; typed GDScript; tabs; `##` doc comment at the top of every script. Never `godot --check-only`.
- Host-authoritative game state; synced fields through `NetUtil.add_sync` (see `gb_keyring.gd`). Each player's movement stays owned by their own peer.
- New features in their own scripts; `grand_bank_level.gd`, `heist.gd`, `hud.gd`, `game.gd` get one-line hooks only.
- Player-facing text through `tr()` / `I18n.t()`; host-synced text with `I18n.pack()`; run `python3 tools/i18n/extract.py` after adding text.
- Fictional abstractions only (meters, timers, prompts). No visual assets: placeholder boxes and `Label3D`s; asset needs go in `docs/ASSET_MANIFEST.md`.
- Grand Bank only (`Level.vault_routes()` is [] elsewhere; spec section 9).
- Seeds for every layout test: 0, 1 (mirrored), 2, 7; generator tests: 0-19.
- Verified = a GUT test and a real run (`--dev-vault-route-run`, `--log` or a scenario). `tools/check.sh` must print `CHECK PASSED` before a PR (per the current team memory, CI is the gate while full local testing is paused).
- Run one test file: `"$(source tools/lib.sh; godot_bin)" --headless --path . -s addons/gut/gut_cmdln.gd -gdir=res://tests/unit -gselect=test_x.gd -gexit`.

## Review Focus

- A mirrored layout (odd seed): every `spot`, step and lever position goes through `lvl._m()`; the room-roles reachability test runs seed 1 and 7.
- A client, not the host: the prep board, route line and manual page must read only synced state; `test_prep_board.gd` and `test_gb_route_tracker.gd` each run their pure functions on a state dictionary, not on host nodes.
- Play again on the same layout and on a new layout: notebook, levers, route progress and the manual reset; the chosen route survives the same layout, clears on a new one (Task 6, Task 7 tests).
- The alarm: levers refuse, errands end, the route keeps tracking (Task 3 test `test_lever_refuses_in_alarm`).
- A player leaving mid-heist while holding or reading the manual: it drops where they were (Task 9 test `test_manual_drops_when_carrier_leaves`).

## Files this plan owns

`scripts/levels/grand_bank/gb_room_roles.gd`, `gb_key_locks.gd`, `gb_lever.gd`, `gb_errands.gd`, `gb_vault_routes.gd`, `gb_route_tracker.gd`, `dev_vault_route_run.gd`; `scripts/gameplay/route_board.gd`, `manual_item.gd`, `manual_watch.gd`; `scripts/ui/prep_board.gd`, `route_line.gd`, `manual_view.gd`; edits to `gb_keyring.gd`, `man_trap.gd` (one line), `gb_set_pieces.gd` (hazards line), `grand_bank_level.gd` (hooks), `level.gd` (`vault_routes()`), `heist.gd` (hooks), `hud.gd` (hooks), `project.godot` (`prep_board` action), `scripts/autoload/network.gd` (flag), `CLAUDE.md` and `README.md` (flag rows). Tests: `tests/unit/test_grand_bank_room_roles.gd`, `test_gb_notebook.gd`, `test_gb_lever.gd`, `test_prep_board.gd`, `test_gb_vault_routes.gd`, `test_route_board.gd`, `test_gb_route_tracker.gd`, `test_manual_item.gd`, `test_network.gd` (one test).

## What the room tracks consume (the stable interfaces)

```gdscript
# GBRoomRoles (Task 1)
const ROLE_KEY := "KEY"; const ROLE_CODE := "CODE"; const ROLE_POWER := "POWER"; const ROLE_LURE := "LURE"
const ROLE_ROUTE := "ROUTE"; const ROLE_TOOL := "TOOL"; const ROLE_VAULT := "VAULT"
const ROWS := { "LOK": {"name": ..., "storey": 0, "roles": [...], "layers": [4], "gives": ["badge"],
	"choice": ["badge_locker", 12], "spot": Vector3(...), "scripts": ["res://scripts/levels/grand_bank/roles/lok_lockers.gd"], "status": "N"}, ... }
static func build(lvl: GrandBankLevel) -> void          # loads each row's scripts that exist, calls its static build(lvl)
static func available(lvl: GrandBankLevel, code: String) -> bool
static func answers_for(layer: int) -> Array[String]
static func spot(lvl: GrandBankLevel, code: String) -> Vector3   # mirrored world point
# A room script: class_name-less, `static func build(lvl: GrandBankLevel) -> void`, adds its nodes under lvl.

# GBKeyring (Task 2)
func give(id: String, by := 0) -> bool        # existing
func give_note(id: String, by := 0) -> bool   # event note_taken {by, note}
func has_note(id: String) -> bool
func has_pass(gate_id: String) -> String      # first held key in PASSES that opens gate_id, or ""
const NOTES := {...}; const PASSES := {...}

# GBLever (Task 3), extends GBSetPiece
var lever_id: String; var use_time: float; var window: float; var cooldown: float; var uses: int
var noise: float; var checker: String; var prompt: String
func _apply(by: int) -> void      # override: start the effect (host)
func _end() -> void               # override: stop it (host)
func hazards() -> Array[Dictionary]   # optional, while active
func active() -> bool; func ready() -> bool
static func blind_cameras(lvl: GrandBankLevel, seconds: float) -> void
static func lasers_off(lvl: GrandBankLevel, seconds: float) -> void

# GBErrands (Task 3), lvl.errands
func send(names: Array[String], to: Vector3, seconds: float, why: String) -> void
func send_nearest_along(radius: float, at: Vector3, count: int, seconds: float, why: String) -> void
```

---

### Task 1: Room-roles data, the builder and the coverage test (issue #ISSUE-F1)

**Files:**
- Create: `scripts/levels/grand_bank/gb_room_roles.gd`, the folder `scripts/levels/grand_bank/roles/` (one script per room; the room tasks fill it)
- Modify: `scripts/levels/grand_bank/grand_bank_level.gd` (`build_target()`: one line `GBRoomRoles.build(self)` after `set_pieces = GBSetPieces.build(self)`), `scripts/levels/grand_bank/gb_layers.gd` (`_keys`: `second_key` becomes 3 options; option 2 places no hook: BRD's script does)
- Test: `tests/unit/test_grand_bank_room_roles.gd`

**Interfaces:** Produces `GBRoomRoles` (above). The 62 rows are Appendix A's rooms with the spec's section 3 contributions; `scripts` paths are fixed now: `roles/<code lower>_<word>.gd`, exactly the names listed in each room plan's tasks (GBR has two).

- [ ] **Step 1: Write the failing tests**

```gdscript
func test_every_major_room_has_a_role() -> void:
	assert_eq(GBRoomRoles.ROWS.size(), 62)
	for code: String in GBRoomRoles.ROWS:
		var r: Dictionary = GBRoomRoles.ROWS[code]
		assert_gt(r.roles.size(), 0, code)
		for role: String in r.roles:
			assert_true(role in GBRoomRoles.ROLES, "%s: %s" % [code, role])

func test_gives_are_defined() -> void:  # every gives id is in GBRoomRoles.KEYS, NOTES, LEVERS or ITEMS (Task 2 checks GBKeyring.NAMES and NOTES cover KEYS and NOTES)

func test_rows_match_the_rooms() -> void:  # code exists on that storey; spot inside its rects
	for code: String in GBRoomRoles.ROWS:
		assert_true(GrandBankRooms.has_room(code, GBRoomRoles.ROWS[code].storey), code)
		assert_true(GrandBankRooms.contains(code, GBRoomRoles.ROWS[code].storey, GBRoomRoles.ROWS[code].spot), code)

func test_every_layer_has_two_answers_on_every_seed() -> void:  # seeds 0..19, layers 1..6, via available()
func test_built_spots_are_reachable() -> void:  # seeds 0,1,2,7: map_get_closest_point within 0.6 m of spot(lvl, code), for rows with at least one script that exists
func test_missing_scripts_are_skipped() -> void:  # build() with a row pointing at a missing path adds nothing and errors nothing
```

(`GrandBankRooms.has_room`/`contains`: add them if absent, as two static helpers over the existing room rects; that is this task's only change to `grand_bank_rooms.gd`.)

- [ ] **Step 2: Run, expect FAIL** (`GBRoomRoles` not found).
- [ ] **Step 3: Implement** `gb_room_roles.gd` with the constants above and the new choices from spec section 1 (`digits` 3, `badge_locker` 12, `lost_property` 3, `stores_cutters` 2, `second_key` 3, `inspection` 3, `delivery` 2) in a `CHOICES` dictionary; `available()` reads `lvl.choice()` and `vault_door.lock`.
- [ ] **Step 4: Run, expect PASS**; run `--dev-route-run` on seed 0 and 2: unchanged `done: 12/12`.
- [ ] **Step 5: Commit** `Grand Bank room roles: the data every room track builds on`.

### Task 2: The crew's notebook and key passes (issue #ISSUE-F2)

**Files:**
- Modify: `scripts/levels/grand_bank/gb_keyring.gd` (notes, `NOTES`, `PASSES`, `has_pass`), `scripts/levels/grand_bank/man_trap.gd` (`has_key("badge")` -> `has_pass("man_trap") != ""`, prompt names the key)
- Create: `scripts/levels/grand_bank/gb_key_locks.gd` (interaction provider, group `interaction_providers`)
- Modify: `scripts/levels/grand_bank/gb_layers.gd` (`build`: add `GBKeyLocks` beside the keyring)
- Test: `tests/unit/test_gb_notebook.gd`

**Interfaces:** Consumes nothing new. Produces `give_note`, `has_note`, `has_pass`, `NOTES`, `PASSES` (spec section 2), event `note_taken {by, note}` and `key_used {by, key, gate}`.

- [ ] **Step 1: Failing tests**: `test_keyring_covers_room_roles` (every `GBRoomRoles.KEYS` id is in `NAMES`, every `GBRoomRoles.NOTES` id in `NOTES`), `test_note_given_once` (second `give_note` returns false; `notes` has it once), `test_has_pass` (`give("vip_pass")` -> `has_pass("man_trap") == "vip_pass"`; nothing held -> ""), `test_man_trap_accepts_any_pass` (built level seed 0, keyring gets `inspection_order`, the man-trap offers its swipe prompt), `test_key_lock_opens_gate` (give `engineer_card`, request interact on `hoist_gate`: it opens, event `key_used`), `test_reset_clears_notes`.
- [ ] **Step 2: Run, FAIL.**
- [ ] **Step 3: Implement.** `notes` synced alongside `keys`; `GBKeyLocks.get_interaction(target, peer)` offers `{"prompt": tr("Open with %s") % name, "time": 1.0}` when `target` is in a `PASSES` list, the obstacle is shut and the crew holds the key; `_use` calls the obstacle's `_open()` after setting `how = "key"`.
- [ ] **Step 4: Run, PASS.** `--dev-grand-run` on seed 0 still ends with the van leaving.
- [ ] **Step 5: Commit** `Grand Bank: the crew's notebook and key passes`.

### Task 3: Levers, errands and blackouts (issue #ISSUE-F3)

**Files:**
- Create: `scripts/levels/grand_bank/gb_lever.gd`, `scripts/levels/grand_bank/gb_errands.gd`
- Modify: `scripts/levels/grand_bank/grand_bank_level.gd` (a `var errands: GBErrands`, built after population: one line), `scripts/levels/grand_bank/gb_set_pieces.gd` (`hazards()` appends every node in group `gb_levers`' `hazards()` while active)
- Test: `tests/unit/test_gb_lever.gd`

**Interfaces:** Produces `GBLever`, `GBErrands` (above). Group `gb_levers`. Events `lever_pulled {by, lever}`, `lever_ended {lever}`, `errand_ended {who, why}`.

- [ ] **Step 1: Failing tests** with a test lever subclass (`window 10, cooldown 5, uses 2, noise 8`):
  - `test_window_and_cooldown`: pulled at t=0 -> `active()` until 10, `ready()` false until 15, true at 15.
  - `test_uses_run_out`: third pull is refused (`get_interaction` empty prompt time 0 with "used up" info).
  - `test_lever_refuses_in_alarm`: heist state ALARM -> `_apply` not called, info prompt "Nobody's falling for that now".
  - `test_noise_and_checker`: pull -> `heist.make_noise` called with radius 8 (spy on `noise_made`); at `_end` the checker guard `is_investigating()`.
  - `test_errand_and_return`: `send(["GuardTea"], p, 5.0, "lunch")` -> after the walk he stands at p; after 5 s his route is restored.
  - `test_errand_ends_on_sight`: a player in his view during the errand -> errand ends at once.
  - `test_blackouts_extend_not_stack`: `blind_cameras(10)` then `blind_cameras(4)` -> cameras jammed 10 s; then `blind_cameras(20)` at t=5 -> until 25.
- [ ] **Step 2: Run, FAIL.**
- [ ] **Step 3: Implement.** `GBLever` synced `active_until`, `ready_at`, `used` against the heist's time; `checker` "" means the nearest on-duty guard. `GBErrands` keeps `{guard: {to, until, route}}` and steps at 5 Hz on the host, using `GBPopulation._set_route` and restoring the saved route; knocked-out, tied, chasing or alerted guards are skipped.
- [ ] **Step 4: Run, PASS.**
- [ ] **Step 5: Commit** `Grand Bank: levers, errands and blackouts`.

### Task 4: The prep board (HUD) (issue #ISSUE-F4)

**Files:**
- Create: `scripts/ui/prep_board.gd` (a `Control` built in code)
- Modify: `scripts/ui/hud.gd` (instance it, one line, and feed it the level), `project.godot` (input action `prep_board`: Tab, gamepad Back/View), `scripts/ui/settings_menu.gd` (the action in the rebind list, if that list is explicit)
- Test: `tests/unit/test_prep_board.gd`

**Interfaces:** Consumes `GBRoomRoles.answers_for`, `GBKeyring.keys/notes`, `GBLever` group, `heist.carried_tool(peer)`. Produces `static func pip_states(state: Dictionary) -> Array[String]` ("grey", "gold", "passed") and `static func rows(state: Dictionary) -> Array[Dictionary]` (`{layer, name, answers: Array[String], passed}`), where `state` is `{keys, notes, tools, levers: {id: seconds_left}, passed: Array[int]}`; `static func passed_layers(lvl, crew_positions) -> Array[int]` (a layer is passed once a crew member stands in any room of `LAYER_BEYOND[layer]`; host records it in a synced `passed` array on `GBRoomRoles`' node, set once).

- [ ] **Step 1: Failing tests**: `test_pips_grey_gold_passed` (no answers -> 6 grey; `keys ["badge"]` -> pip 4 gold; `passed [1,2]` -> pips 1-2 "passed"), `test_rows_list_only_held_answers` (with `notes ["digit_1"]` row 5 lists "a digit of the combination" and nothing it doesn't hold), `test_lever_countdown` (`levers {"pln_breaker": 41.2}` -> row 4 shows "the breaker: 41 s"), `test_hidden_off_grand_bank` (bank level: the board is not visible).
- [ ] **Step 2: Run, FAIL.**
- [ ] **Step 3: Implement.** Pips: six 18 px squares under the stat chips; hold `prep_board` shows the full panel (centre right, 420 px wide). Refresh at 4 Hz. All names through `tr()`.
- [ ] **Step 4: Run, PASS.** Real run: `--level=grand_bank --seed=2 --start-heist --shot=.smoke/prep.png --shot-at=8` with a window; the six pips are visible.
- [ ] **Step 5: Commit** `Grand Bank: the prep board`.

### Task 5: The route generator (issue #ISSUE-F5)

**Files:**
- Create: `scripts/levels/grand_bank/gb_vault_routes.gd`
- Modify: `scripts/levels/level.gd` (`func vault_routes() -> Array[Dictionary]: return []`), `scripts/levels/grand_bank/grand_bank_level.gd` (`vault_routes()` returns `GBVaultRoutes.routes(self)`, cached per build)
- Test: `tests/unit/test_gb_vault_routes.gd`

**Interfaces:** Consumes `GBRoomRoles.available`, `GBRoutes.layer_routes()`, `GBWaysIn.approaches()`, `vault_door.lock`, `variants`. Produces `static func routes(lvl: GrandBankLevel) -> Array[Dictionary]` (three, `{id, style, name, steps}`; spec section 5 step format) and `static func jaccard(a: Array, b: Array) -> float`.

- [ ] **Step 1: Failing tests** over seeds 0-19:
  - `test_three_styles`: styles are exactly `["social", "quiet", "loud"]`, names "The Smooth Talk", "The Quiet Professional", "The Circus".
  - `test_step_counts`: every route has 8-14 steps; first step's `done.kind` is `zone` (or `event` `van_arrived`-anchored way in); last is `escaped`.
  - `test_layers_covered`: for each route, every layer 1-6 has a step with that `layer` (a skip step counts).
  - `test_routes_differ`: pairwise `jaccard(step ids) <= 0.4`.
  - `test_prep_spreads_out`: prep steps (those before their layer's step) visit rooms on at least 3 storeys.
  - `test_steps_available`: every step's `room` is `available(lvl, room)`; every gate a step names is in `layer_routes()` or `approaches()`.
  - `test_deterministic`: two builds of the same seed give identical routes; `short` texts are at most 48 characters.
- [ ] **Step 2: Run, FAIL.**
- [ ] **Step 3: Implement** the three templates of spec section 5 as data (`TEMPLATES`: per style, an ordered list of slots, each slot a list of candidate steps, first available wins). Step texts are consts in this level script so `extract.py` collects them; shown through `I18n.t`.
- [ ] **Step 4: Run, PASS.**
- [ ] **Step 5: Commit** `Grand Bank: three routes into the vault, per seed`.

### Task 6: The van route board and the vote (issue #ISSUE-F6)

**Files:**
- Create: `scripts/gameplay/route_board.gd` (`class_name RouteBoard extends Node`, interaction provider)
- Modify: `scripts/gameplay/heist.gd` (build it beside `Planning`; one line; `reset()` and level switch call through)
- Test: `tests/unit/test_route_board.gd`

**Interfaces:** Consumes `level.vault_routes()`. Produces synced `votes: Dictionary` (peer -> card), `chosen: int` (-1 until locked), `func chosen_route() -> Dictionary`, `static func decide(votes: Dictionary, host_vote: int) -> int` (most votes; tie: host's vote; none: 0), signal `route_chosen(index: int)`. Interaction ids `route_card_0..2`.

- [ ] **Step 1: Failing tests**: `test_decide` (`{2:1, 3:1, 1:0}` host 0 -> 1; `{2:1, 1:0}` host 0 -> 0 (tie, host); `{}` -> 0), `test_vote_moves` (a player votes 0 then 2: one vote, on 2), `test_host_lock_wins` (host holds card 2 for 1 s -> `chosen == 2`, later votes ignored), `test_departure_locks` (van departs with no lock -> `chosen == decide(...)`), `test_lists_only_while_riding` (cards' step `Label3D`s visible in STAGING, hidden from CASING on, the back text "Memorised it? Good." shown), `test_not_on_branch_office` (bank level: no board), `test_play_again_keeps_route` (same layout keeps `chosen`; new layout -> -1).
- [ ] **Step 2: Run, FAIL.**
- [ ] **Step 3: Implement.** Three cards on the east wall behind the planning board (measure against `Planning.SIGN_Z` and `DispatchVan`; fallback the roof flip chart, spec section 5). Each card: title, style, step count, numbered `short` list (font 22, `LabelFit`), vote pips in crew colours, the "THIS ONE" stamp. Hook departure through the existing van-radio departure path (`Ride.depart` caller).
- [ ] **Step 4: Run, PASS.** Real run: host plus one `--join` client at staging (`--start-heist-in=20`), client votes card 3, host locks card 2; both `--log` lines show `route=1`.
- [ ] **Step 5: Commit** `The van's route board: three routes, the crew votes, the host decides`.

### Task 7: The route as the main objective (issue #ISSUE-F7)

**Files:**
- Create: `scripts/levels/grand_bank/gb_route_tracker.gd`, `scripts/ui/route_line.gd`
- Modify: `scripts/levels/grand_bank/grand_bank_level.gd` (build the tracker: one line), `scripts/ui/hud.gd` (route line: one line), `scripts/gameplay/heist.gd` or the results builder (the "Stuck to the plan" line: +$1,000)
- Test: `tests/unit/test_gb_route_tracker.gd`

**Interfaces:** Consumes `RouteBoard.chosen_route()`, `GBKeyring`, `GBLever` events, `passed_layers` (Task 4). Produces synced `route_id: String`, `done: PackedInt32Array`, `skipped: PackedInt32Array`, `current: int`; `static func step_done(step: Dictionary, facts: Dictionary) -> bool` (facts: `{keys, notes, events: Array[String], open_gates, crew_rooms, passed, secured, escaped, levers}`); `static func current_of(n: int, done: PackedInt32Array) -> int`; event `route_step_done {index, by, skipped}`; `func followed_all() -> bool`.

- [ ] **Step 1: Failing tests**: one `test_done_<kind>` per `done` kind (key, note, event with data match, gate, zone, layer, lever, loot count, escaped); `test_out_of_order` (step 3 done before 1 -> `current == 0`, `done` has 3); `test_layer_pass_skips` (`passed [4]` -> layer-4 steps and their prep steps in `skipped`, `current` moves past them); `test_line_shows_one_step` (route_line text is "Next: " + current `short`, never two steps, hidden in STAGING and after escape); `test_stuck_to_the_plan` (all done none skipped + escaped -> bonus 1000; one skipped -> 0).
- [ ] **Step 2: Run, FAIL.**
- [ ] **Step 3: Implement.** Host evaluates at 4 Hz and on every `heist_event`; clients only read. Route line: under the mode badge, 20 pt, `tr("Next: %s")`.
- [ ] **Step 4: Run, PASS.** `--perf=30` on `--level=grand_bank --seed=2 --start-heist`: host process time within 0.1 ms of the baseline in `docs/PERFORMANCE.md`.
- [ ] **Step 5: Commit** `Grand Bank: the chosen route is the main objective`.

### Task 8: The route run (issue #ISSUE-F8)

**Files:**
- Create: `scripts/levels/grand_bank/dev_vault_route_run.gd`
- Modify: `scripts/autoload/network.gd` (`parse_dev_args`: `--dev-vault-route-run[=N]` -> `vault_route_run: int`, 0 = off, -1 = all three), `scripts/gameplay/game.gd` (start it: one line, like `dev_route_run`), `tests/unit/test_network.gd`, `CLAUDE.md` and `README.md` (the flag's row)
- Test: `tests/unit/test_network.gd::test_dev_vault_route_run_flag`

**Interfaces:** Consumes everything above. Produces stdout lines `[vault-route] seed S route R step K <id> ok|FAIL <why>` and `[dev-vault-route] done: N/3 routes completable`. Each step kind has a driver in a `DRIVERS` table (teleport to `GBRoomRoles.spot`, `request_interact` the step's target, wait up to 20 s for `route_step_done`). Room tasks add a driver row for their own step kind only if the generic one doesn't fit (in their own room script, as `static func drive(run, step) -> void`).

- [ ] **Step 1: Failing test** `test_dev_vault_route_run_flag`: `--dev-vault-route-run` -> -1; `=2` -> 2; absent -> 0.
- [ ] **Step 2: Run, FAIL. Step 3: Implement. Step 4: Run, PASS.**
- [ ] **Step 5: Real run:** `"$G" --headless --path . -- --host --level=grand_bank --seed=0 --dev-vault-route-run --quit-after=900` ends `done: N/3`. N may be below 3 until the room tasks land: the run prints which steps' rooms are not built yet (`SKIP unbuilt <code>`), and counts a route completable when every built step passes. Repeat on seeds 1, 2, 7.
- [ ] **Step 6: Commit** `--dev-vault-route-run: play each route's steps`.

### Task 9: Heisting for Dummies, the item and reading it (issue #ISSUE-F9)

**Files:**
- Create: `scripts/gameplay/manual_item.gd` (extends `carryable.gd`), `scripts/ui/manual_view.gd`
- Modify: `scripts/gameplay/heist.gd` (spawn one on the rack's slot `VAN_TOOLS.size()` when `level.vault_routes()` is non-empty; one hook), `scripts/gameplay/player.gd` (while `reading`: no interact/throw/fire/takedown, speed ×0.6, no sprint: one guarded early-return per action, read from the item), `docs/ASSET_MANIFEST.md` (the book)
- Test: `tests/unit/test_manual_item.gd`

**Interfaces:** Consumes `GBRouteTracker` synced state. Produces `ManualItem` (`item_kind == "manual"`, synced `reading: bool`), `static func reader_of(heist) -> int`, `const CHAPTERS: Array[String]` (spec section 6, exact titles), `const READ_SPEED := 0.6`.

- [ ] **Step 1: Failing tests**: `test_one_per_heist_on_grand_bank_only` (Grand Bank: exactly one manual on the rack; bank: none), `test_takes_the_hand` (carrying it, `heist.carried_item(peer)` is the manual and picking a tool is refused like any second item), `test_reading_blocks_actions` (reading: interact, throw, fire refused; speed factor 0.6; sprint off), `test_hit_shuts_and_drops` (a bonk on the reader -> `reading` false, item dropped), `test_page_lists_route` (`manual_view` text for a 10-step route with done [0,1], skipped [3], current 2: step 3 highlighted, 1-2 struck, 4 "(skipped)", the chapter of layer 2), `test_manual_drops_when_carrier_leaves`, `test_play_again_returns_it`, `test_chapters_exact` (the ten strings of spec section 6).
- [ ] **Step 2: Run, FAIL.**
- [ ] **Step 3: Implement.** Placeholder: yellow box 0.22 x 0.05 x 0.28 m, a black band, `Label3D` "HEISTING FOR DUMMIES". Hold `aim` toggles `reading` through an RPC to the host (host-authoritative), released or hit -> off. The page is a right-side panel, 45% of the width, only on the reader's screen.
- [ ] **Step 4: Run, PASS.** Real run with a window: `--level=grand_bank --seed=0 --start-heist --shot=.smoke/manual.png` after a scripted pick and read (add a `--dev-manual` sub-step to the route run if simpler).
- [ ] **Step 5: Commit** `Heisting for Dummies: a manual that costs a hand`.

### Task 10: Guards and the manual (issue #ISSUE-F10)

**Files:**
- Create: `scripts/gameplay/manual_watch.gd` (host node, child of heist when a manual exists)
- Modify: `scripts/gameplay/heist.gd` (`spot_factor`: an unmasked player reading the manual returns `TRESPASS_RATE` anywhere; one line), `scripts/gameplay/guard.gd` (`view_scale` multiplied by `heist.guard_view_boost()` if present: one line)
- Test: `tests/unit/test_manual_item.gd` (more tests)

**Interfaces:** Consumes `ManualItem`, `Guard.sees`, `Guard.investigate`. Produces `func guard_view_boost() -> float` on heist (1.2 while "on their toes", else 1.0), event `manual_confiscated {guard}`, banner `I18n.pack("A guard found a copy of Heisting for Dummies!")`. The tray point: `GBRoomRoles.spot(lvl, "SEC")` (the SEC room task puts the tray there; until then the manual lies on that spot).

- [ ] **Step 1: Failing tests**: `test_guard_takes_loose_manual` (manual on the floor 6 m in front of a calm guard -> within 30 s it is at the SEC spot, event fired, banner sent), `test_on_their_toes` (after confiscation `guard_view_boost() == 1.2` for 60 s, then 1.0), `test_ignores_carried_manual` (carried and shut: no confiscation), `test_reading_unmasked_is_trespass` (`spot_factor` of an unmasked reader in the public hall == `TRESPASS_RATE`; shut == 0), `test_no_confiscation_in_alarm` (alarm: guards chase, ignore books).
- [ ] **Step 2: Run, FAIL. Step 3: Implement** (host, 4 Hz: loose manual, nearest calm guard that `sees` it within 8 m -> investigate, 2 s pick-up, carry to the tray, put down). **Step 4: Run, PASS.**
- [ ] **Step 5: Commit** `Guards confiscate Heisting for Dummies`.

---

## Build order

1 -> 2 -> 3 (room tracks can start after 1-3) -> 4 and 5 in parallel -> 6 -> 7 -> 8 -> 9 -> 10. Tasks 4 and 9 touch `hud.gd` / `heist.gd` in different places; rebase rather than merge.

## Self-review notes

- Spec coverage: sections 1 (Task 1), 2 (Tasks 2-3), 4 (Task 4), 5 (Tasks 5-8), 6 (Tasks 9-10), 7 (every task syncs), 9 (Task 5's `Level.vault_routes()` default), 10 A1-A15 (tests named above; A14 in Task 7; A15 in CI). Section 3's rooms are the three room plans.
