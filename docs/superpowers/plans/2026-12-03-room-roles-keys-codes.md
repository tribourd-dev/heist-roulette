# Room roles: KEY and CODE rooms Implementation Plan

> **For agentic workers:** REQUIRED SUB-SKILL: Use superpowers:subagent-driven-development (recommended) or superpowers:executing-plans to implement this plan task-by-task. Steps use checkbox (`- [ ]`) syntax for tracking. Each task is its own GitHub issue (number next to the title): claim it before you start (`gh issue edit N --add-assignee @me`), one PR per task, `Closes #N`. Tasks are independent of each other unless a task says "Blocked by".

**Goal:** the Grand Bank rooms that give the crew a key (onto the keyring) or a fact (into the notebook): the staff badge, the combination digits, the override code, the inspection, Mr Fennimore's hat and the rest of spec section 3a.

**Architecture:** each room is one script under `scripts/levels/grand_bank/roles/` with `static func build(lvl: GrandBankLevel) -> void`; `GBRoomRoles.build` loads it from the room's data row (the framework already lists the path). A room script adds its interactables with `lvl._add_scripted_obstacle` (an `Obstacle` subclass defined in the same file as an inner class, or a `KeyHook`) and gives keys and notes through `lvl.keyring`. It never edits framework files.

**Tech Stack:** Godot 4.7.2, typed GDScript, GUT 9.7.1.

**Spec:** `docs/superpowers/specs/2026-12-03-grand-bank-vault-routes-design.md`, section 3a (numbers), section 2 (notebook, passes), section 8 (saboteur).

## Dependencies on the framework

Every task here is **blocked by** framework Task 1 (`GBRoomRoles`, the room's row and script path) and Task 2 (`give_note`, `has_note`, `has_pass`, `PASSES`, `GBKeyLocks`). Consumed signatures:

```gdscript
GBRoomRoles.spot(lvl, code) -> Vector3; GBRoomRoles.available(lvl, code) -> bool; lvl.choice(name, count) -> int
lvl.keyring.give(id, by) -> bool; lvl.keyring.give_note(id, by) -> bool; lvl.keyring.has_note(id) -> bool
lvl._add_scripted_obstacle(body, id, node_name, center, size, color) -> StaticBody3D
heist.make_noise(point, radius); heist.heist_event.emit(kind, data); lvl.clock.elapsed (BankClock)
```

## Global Constraints

- The framework plan's global constraints apply (typed GDScript, tabs, `##` doc comments, host-authoritative, `tr()`/`I18n`, no assets, seeds 0, 1, 2, 7).
- Every position is unmirrored in the script and placed through `lvl._m()`.
- Every interactable's prompt is translatable; run `python3 tools/i18n/extract.py` after.
- Play again (`Obstacle.reset`) puts every key and note source back.
- Each task's real run: `--dev-vault-route-run` on seeds 0 and 2 shows the task's step `ok` (or, if no route uses it on those seeds, a `--log` run where `[keys] the crew has <id>` prints after a scripted `request_interact`).
- One test file per task: `tests/unit/test_gb_room_<code>.gd`.

## Review Focus

- Mirrored seeds: a room's interactable is inside its room on seed 1 and 7 (each task's `test_<code>_placed` runs seeds 0 and 1).
- Two players using the same source at once: the key or note is given once (`give` returns false the second time).
- Using a source during the alarm: keys and notes still work (they're not levers); the noise rules still apply.
- A client's prompt: built from synced state only (each task's test checks `get_interaction` on a non-host peer id).
- The wrong lock night: notes about the dial on a thermal or keys night say so and give nothing useful (VPO, PVU, RDG tests).

## Files this plan owns

`scripts/levels/grand_bank/roles/{vpo_digits,pvu_plaque,rdg_catalogue,csh_diary,lok_lockers,brk_rota,atm_card,loa_loan,mai_parcel,brd_box,scy_diary,cmp_seal,pvt_fennimore,plt_key,gbr_cabinet,pav_lookout}.gd`; edits to `vault_dial.gd` (Task 1), `gb_terminal.gd` (Task 3), `appointment_grille.gd` (Task 6), `gb_population.gd` (Task 11: Customer5 only), `man_trap_override.gd` (Task 13); tests `tests/unit/test_gb_room_*.gd`.

---

### Task 1: The combination hunt: the dial and the VPs' digits (issue #471)

**Files:** Create `roles/vpo_digits.gd`; Modify `scripts/levels/grand_bank/vault_dial.gd`; Test `tests/unit/test_gb_room_vpo.gd`.
**Interfaces:** Produces `VaultDial.tumblers_needed(notes: PackedStringArray) -> int` (static: 3 minus known digits minus 1 for `dial_manual`, floor 0) and the "Dial it in" prompt (3 s, no SafeEar) when it's 0.

- [ ] **Step 1: Failing tests**: `test_tumblers_needed` (`[]` -> 3; `["digit_1"]` -> 2; `["digit_1","dial_manual"]` -> 1; all three digits -> 0), `test_dial_it_in` (seed with `vault_lock` "dial", all digits given: the dial offers "Dial in the combination" with time 3.0 and unlocks the door on use; no `safe_click` events), `test_vpo_desks_by_seed` (`digits` choice 0..2: exactly two of the three desks offer a note; the two give `digit_1` and `digit_2`), `test_wrong_night` (thermal night: the desk's note prompt says "Wrong vault, wrong night" and gives nothing), `test_vpo_placed` (seeds 0, 1).
- [ ] **Step 2: Run, FAIL.** `"$G" --headless --path . -s addons/gut/gut_cmdln.gd -gdir=res://tests/unit -gselect=test_gb_room_vpo.gd -gexit`
- [ ] **Step 3: Implement.** Three desk drawers (2 s, squeak 3 m) at the three VP desks; `vault_dial.gd` pre-sets `3 - tumblers_needed` tumblers when listening starts.
- [ ] **Step 4: Run, PASS.** Real run: the quiet route's digit steps `ok` on seed 0.
- [ ] **Step 5: Commit** `Grand Bank VPs' offices: the combination digits`.

### Task 2: The Founder's plaque and the maker's manual (issue #472)

**Files:** Create `roles/pvu_plaque.gd`, `roles/rdg_catalogue.gd`; Test `tests/unit/test_gb_room_pvu_rdg.gd`. **Blocked by** Task 1 (the dial uses the notes).
- [ ] **Step 1: Failing tests**: `test_plaque_gives_digit_3` (read 3 s -> `digit_3`), `test_catalogue_gives_manual` (4 s -> `dial_manual`), `test_wrong_night_plaque` (keys night: "The Founder's motto: 'Never trust a lock with no numbers'", no note), placement on seeds 0 and 1.
- [ ] **Step 2-4:** run FAIL, implement (two `Obstacle`s), run PASS.
- [ ] **Step 5: Commit** `Grand Bank: the Founder's plaque and the maker's manual`.

### Task 3: The cash office's time-lock code (issue #473)

**Files:** Create `roles/csh_diary.gd`; Modify `scripts/levels/grand_bank/gb_terminal.gd` (`var note_id := ""`: with that note held, no tool needed, `time` 6.0, silent); Test `tests/unit/test_gb_room_csh.gd`.
- [ ] **Step 1: Failing tests**: `test_diary_gives_code` (2 s -> `timelock_code`), `test_controller_with_code` (no laptop, code held: the time-lock controller offers 6 s and forces the gate; no noise), `test_controller_without_code` (unchanged: needs the laptop), placement.
- [ ] **Step 2-4.** Set `note_id = "timelock_code"` on the `timelock_controller` terminal from `csh_diary.build` (look it up in `lvl.obstacles`).
- [ ] **Step 5: Commit** `Grand Bank cash office: the time-lock override code`.

### Task 4: The staff lockers and the rota (issue #474)

**Files:** Create `roles/lok_lockers.gd`, `roles/brk_rota.gd`; Test `tests/unit/test_gb_room_lok_brk.gd`.
- [ ] **Step 1: Failing tests**: `test_twelve_lockers` (12 lockers, numbered 1-12), `test_badge_locker_by_seed` (`badge_locker` choice k: locker k+1 gives `badge`; the others give nothing and say "Gym socks"), `test_locker_clang` (each open: noise 4 m, 2 s), `test_rota` (2 s -> `locker_no`; then the right locker's prompt reads "Locker N: the rota said this one"), placement.
- [ ] **Step 2-4.** Lockers are one obstacle per locker (`lok_locker_1..12`).
- [ ] **Step 5: Commit** `Grand Bank: the staff badge in the lockers, the rota in the break room`.

### Task 5: The ATM's engineer card (issue #475)

**Files:** Create `roles/atm_card.gd` (listens to `atm_thumped`, no edit to `gb_gags.gd`); Test `tests/unit/test_gb_room_atm.gd`.
- [ ] **Step 1: Failing tests**: `test_three_thumps_give_card` (3 `atm_thumped` events within 20 s -> `engineer_card` given, event `atm_card`), `test_slow_thumps_dont` (three thumps 11 s apart -> nothing), `test_card_opens_hoist_gate` (via `GBKeyLocks`), `test_out_of_order_after` (a label "OUT OF ORDER" appears, and the card is given once).
- [ ] **Step 2-4. Step 5: Commit** `Grand Bank ATM: three thumps and out comes an engineer's card`.

### Task 6: The loans hall's approved application (issue #476)

**Files:** Create `roles/loa_loan.gd`; Modify `scripts/levels/grand_bank/appointment_grille.gd` (`APPOINTMENT_TIME` 12.0 becomes `func appointment_time() -> float`: 3.0 with `appointment_slip`); Test `tests/unit/test_gb_room_loa.gd`.
- [ ] **Step 1: Failing tests**: `test_loan_chat_unmasked_only` (unmasked, officer at work: 8 s -> `appointment_slip`; masked: no offer), `test_officer_away` (the loan officer knocked out or more than 4 m from his desk: no offer), `test_grille_faster` (slip held: appointment prompt time 3.0, else 12.0).
- [ ] **Step 2-4. Step 5: Commit** `Grand Bank loans hall: an approved loan speeds the appointment`.

### Task 7: The mail room's registered parcel (issue #477)

**Files:** Create `roles/mai_parcel.gd`; Test `tests/unit/test_gb_room_mai.gd`.
- [ ] **Step 1: Failing tests**: `test_parcel_window` (before bank second 360: nothing; 360-390: "Grab the registered parcel", 2 s -> `clerk_key`), `test_missed_goes_to_pigeonhole` (after 390 untaken: a `KeyHook` for `clerk_key` in the counting room's pigeonhole), `test_seen_by_mail_clerk` (grabbing in the mail clerk's view counts as a witnessed crime: event `witnessed`), `test_clock_face` (the parcel's label shows the face time from `BankClock.face(360.0)`).
- [ ] **Step 2-4. Step 5: Commit** `Grand Bank mail room: the clerk's spare key in the post`.

### Task 8: The boardroom's ceremonial box (issue #478)

**Files:** Create `roles/brd_box.gd`; Test `tests/unit/test_gb_room_brd.gd`. (`second_key` already has 3 options from framework Task 1.)
- [ ] **Step 1: Failing tests**: `test_box_holds_key_on_option_2` (keys night, `second_key` 2: open 3 s -> `cabinet_key`, chime noise 6 m), `test_box_empty_otherwise` ("A ceremonial ribbon. Very ceremonial."), placement.
- [ ] **Step 2-4. Step 5: Commit** `Grand Bank boardroom: the cabinet's key in the ceremonial box`.

### Task 9: The president's diary and the inspection (issue #479)

(Also needs framework Task 4, #464, for the prep board line; the rest works without it.)

**Files:** Create `roles/scy_diary.gd` (also runs the inspection: a host node); Test `tests/unit/test_gb_room_scy.gd`.
**Interfaces:** Uses `lvl.man_trap.hold_both("inspection", 0)` (existing), `lvl.population.booth_guard`. Produces note `inspection_time`, event `inspection {at}`.
- [ ] **Step 1: Failing tests**: `test_diary` (3 s -> `inspection_time`; the prep board row 4 text includes the face time), `test_inspection_happens` (`inspection` choice k: at bank second [300, 420, 540][k] the man-trap holds both doors 60 s and the booth guard faces the vault door), `test_once`, `test_not_in_alarm` (the alarm cancels it).
- [ ] **Step 2-4. Step 5: Commit** `Grand Bank: the president's vault inspection`.

### Task 10: The company seal (issue #480)

**Files:** Create `roles/cmp_seal.gd`; Test `tests/unit/test_gb_room_cmp.gd`. **Blocked by** Task 9.
- [ ] **Step 1: Failing tests**: `test_needs_the_diary` (without `inspection_time`: "Stamp what? You need the president's diary note"), `test_stamp_gives_order` (with it: 4 s -> `inspection_order`), `test_order_cycles_man_trap` (`has_pass("man_trap") == "inspection_order"`).
- [ ] **Step 2-4. Step 5: Commit** `Grand Bank company secretary: a stamped inspection order`.

### Task 11: Mr Fennimore's bowler hat (issue #481)

**Files:** Create `roles/pvt_fennimore.gd`; Modify `scripts/levels/grand_bank/gb_population.gd` (Customer5 becomes "MrFennimore" seated asleep in the private banking lounge; the budget stays 30); Test `tests/unit/test_gb_room_pvt.gd`.
- [ ] **Step 1: Failing tests**: `test_budget_unchanged` (`planned_count` for Normal 4 players still 30), `test_take_hat` (3 s -> `vip_pass`; he keeps sleeping), `test_noise_wakes_him` (a `make_noise` within 6 m while asleep -> he wakes; if his hat is gone he reports to the nearest guard: event `civilian_report`), `test_hat_cycles_man_trap`.
- [ ] **Step 2-4. Step 5: Commit** `Grand Bank private lounge: borrow Mr Fennimore's hat`.

### Task 12: The plant room's maintenance key (issue #482)

**Files:** Create `roles/plt_key.gd`; Test `tests/unit/test_gb_room_plt.gd`.
- [ ] **Step 1: Failing tests**: `test_hook_gives_key` (`maintenance_key`), `test_opens_booth_door_from_outside` (via `GBKeyLocks` on `booth_door`), placement.
- [ ] **Step 2-4. Step 5: Commit** `Grand Bank plant room: the booth's maintenance key`.

### Task 13: The guards' key cabinet (override key) (issue #483)

**Files:** Create `roles/gbr_cabinet.gd`; Modify `scripts/levels/grand_bank/man_trap_override.gd` (with `override_key`: hold both doors 30 s without the booth guard held up; 90 s cooldown); Test `tests/unit/test_gb_room_gbr_cabinet.gd`.
- [ ] **Step 1: Failing tests**: `test_cabinet_gives_override_key` (2 s), `test_override_with_key` (30 s hold, then 90 s cooldown), `test_override_without_key_unchanged`.
- [ ] **Step 2-4. Step 5: Commit** `Grand Bank guards' break room: the override key`.

### Task 14: The pavilion lookout (issue #484)

**Files:** Create `roles/pav_lookout.gd` (host node); Test `tests/unit/test_gb_room_pav.gd`.
**Interfaces:** Uses the heist banner (`I18n.pack`), `heist.time_left` in the alarm, the armoured car's arrival (bank nights' delivery or BAY's `delivery`).
- [ ] **Step 1: Failing tests**: `test_lookout_spot` (a crew member within 1.5 m of the window spot -> `lookout_by` set; leaves -> cleared), `test_police_early` (alarm with a lookout: the banner "Lookout: police in 30 s!" fires when `time_left` crosses 30 s more than without), `test_car_approach` (a lookout during a delivery heist: banner 30 s before the car docks).
- [ ] **Step 2-4. Step 5: Commit** `Grand Bank pavilion: a lookout sees trouble coming`.

## Build order

All tasks after framework Tasks 1-2. Within this plan: Task 2 after Task 1, Task 10 after Task 9; the rest in any order.

## Self-review notes

Spec section 3a rows map to tasks: VPO (1), PVU and RDG (2), CSH (3), LOK and BRK (4), ATM (5), LOA (6), MAI (7), BRD (8), SCY (9), CMP (10), PVT (11), PLT (12), GBR key half (13), PAV (14). TLR, MGR, PRS, CNT, ARC are Keep rows (framework Task 1 data only).
