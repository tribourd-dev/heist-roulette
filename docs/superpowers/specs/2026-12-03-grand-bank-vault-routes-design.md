# Grand Bank: every room serves the vault, the van's route board, and "Heisting for Dummies" (2026-12-03)

Design spec. Owner request, 2026-12-03, in the owner's words:

1. "A lot of the rooms on the map don't seem to tie back to the heist. All the major rooms should be significant to the heist one way or another." The owner saw the room-by-room proposal (Appendix A) and approved it: "let's do those".
2. "Add to the van an area that lets you pick from 1 of 3 routes into the vault as a main objective, to nudge the players in the right direction, with the steps needed to get out with the money."
3. "Players will need to memorize the path unless they chose to bring the manual with them, a new item that has a step-by-step guide on how to complete that heist. Call it Heisting for Dummies."

Design issue #460; epic #509 (48 task issues, one per plan task). Builds on `docs/superpowers/specs/2026-12-01-grand-bank-design.md` (the Grand Bank spec: sections 3 "The vault deep within", 5 "Set pieces", 6 "Population", 7 "Seeded variation"). Epic #357's family.

Plans (each task is its own GitHub issue, listed in the epic):

| Plan | Covers | Depends on |
|---|---|---|
| `docs/superpowers/plans/2026-12-03-vault-routes-framework.md` | room-roles data, notebook and key passes, levers and errands, prep board, route generator, van route board, the route as the main objective, the route run, Heisting for Dummies | nothing new |
| `docs/superpowers/plans/2026-12-03-room-roles-keys-codes.md` | KEY and CODE rooms | framework tasks 1-2 |
| `docs/superpowers/plans/2026-12-03-room-roles-levers.md` | LURE and POWER rooms | framework tasks 1 and 3 |
| `docs/superpowers/plans/2026-12-03-room-roles-routes-tools.md` | ROUTE and TOOL rooms | framework task 1 (and 2 for the cuff keys) |

---

## 0. The ten decisions

1. **Every one of the 62 major rooms gives at least one non-loot contribution** (KEY, CODE, POWER, LURE, ROUTE, TOOL, VAULT), recorded in one data table, `GBRoomRoles`. A test enforces it. Minor rooms (stairs, corridors, closets) are exempt.
2. **No room is mandatory.** Every layer keeps at least two answers on every seed. Rooms are shortcuts and insurance, and the seed moves the digits, the badge and the spare tools, so a crew that memorised last night's run still has to look.
3. **Keys and intel go in the crew's notebook**, an extension of the existing `GBKeyring` (keys) with `notes` (facts: digits, a locker number, a code, a time). Still a fictional abstraction: once anyone has it, the crew has it.
4. **Every lever (LURE, POWER) is one shared shape:** a window (s), a cost (a noise and a guard sent to check), a cooldown (s) and a use limit, host-authoritative, built on a new `GBLever` base. Guards pulled away still see; they are moved, not blinded.
5. **The van route board offers three routes per seed:** "The Smooth Talk" (social), "The Quiet Professional" (stealth and tools), "The Circus" (loud and goofy). Each is 8 to 14 ordered steps from the kerb to the van leaving. Generated from the room roles and the seed's choices; the same on every peer.
6. **Choosing: everyone votes, the host decides.** Each player presses E on a card (one vote each, changeable). The host holds E on a card for 1 s to lock it in; if the host never locks one, the van's departure locks the most-voted card (ties: the host's vote, then card 1).
7. **The route is the main objective, by name only.** The HUD shows one line, "Next: Get a staff badge from the lockers", and nothing else: no waypoint, no arrow, no room marker. The full list is readable only on the van's board while riding, or in the manual. Players may deviate: any answer that gets past a layer completes that layer's steps.
8. **Heisting for Dummies costs a hand.** It sits on the tool rack as its own slot; the item takes the carrier's one hand slot (tools and loot share that slot), so whoever brings it brings no tool and carries no loot while holding it. Reading it (hold the aim button) takes both hands: no interacting, no throwing, 60% speed.
9. **Guards hate the manual.** A guard who sees it lying loose walks over, takes it, puts every guard "on their toes" for 60 s, and hands it in at the security lobby's lost-property tray, where the crew can get it back. No soft-lock, a real cost, and a deniable saboteur lever.
10. **Grand Bank only, for now.** The Branch Office (the small bank) gets no route board: see section 9.

---

## 1. Room roles

### The categories

| Code | Meaning | Example |
|---|---|---|
| KEY | a key, badge, pass or credential (goes on the keyring) | the staff badge in a locker |
| CODE | a fact: a digit, a code, a time, a warning (goes in the notebook) | a VP's sticky note with a digit |
| POWER | switches a defence off for a window | the plant deck's breaker |
| LURE | pulls guards or staff away for a window | the canteen's lunch bell |
| ROUTE | a way in, a shortcut or a loot route | the Pigeon Court bag drop |
| TOOL | a tool or gear cache, picked up on site | the builders' kit |
| VAULT | a vault layer itself | the man-trap |

Loot alone is not a contribution. VAULT counts only for the layer rooms themselves.

### The data: `GBRoomRoles` (`scripts/levels/grand_bank/gb_room_roles.gd`)

One row per major room (62). A row:

```
"LOK": {"name": "Staff lockers", "storey": 0, "roles": [ROLE_KEY], "layers": [4],
        "gives": ["badge"],              # keyring key ids or note ids it can give
        "choice": ["badge_locker", 12],  # the seed choice that varies it, or []
        "spot": Vector3(..),             # unmirrored floor point of its interactable (reachability)
        "scripts": ["res://scripts/levels/grand_bank/roles/lok_lockers.gd"],  # its builders, or []
        "status": "N"},                  # before this work: T tied, W weak, N none
```

- The framework fills **all 62 rows**, including the `scripts` paths each room track will create, so the room tracks never edit this shared file. `GBRoomRoles.build(lvl)` loads each of a row's scripts if `ResourceLoader.exists(path)` and calls its `static func build(lvl: GrandBankLevel) -> void`. A room built later just appears.
- `GBRoomRoles.answers_for(layer: int) -> Array[String]` lists every key, note, lever and tool id that answers a layer (the prep board and the route generator read it).
- Keep rows (`status` T, no new mechanic) have `scripts` [] and point at the existing machine.

### Tests

- `test_grand_bank_room_roles.gd`: 62 rows; each has at least one role; every code is a room in `GrandBankRooms` on its storey; every `gives` id is defined in `GBKeyring.NAMES`, `GBKeyring.NOTES`, `GBRoomRoles.LEVERS` (lever ids) or `GBRoomRoles.ITEMS` (tools and items found on site: `Tools.DEFS` keys plus `pallet_jack`, `spare_radio`, `coffee_tray`, `donut_box`, `flare`); every `spot` is inside its room's rects.
- **Reachability:** every built row's interactable has a navmesh point within 0.6 m (`NavigationServer3D.map_get_closest_point`) on seeds 0, 1 (mirrored), 2 and 7, and the route run (section 7) walks to every step's spot with `ApproachCheck`.

### Seed variety (new `choice()` names)

| `choice()` | Options | What moves |
|---|---|---|
| `digits` | 3 | Which two of the three VP desks hold a digit note (the third digit is always on the Founder's plaque) |
| `badge_locker` | 12 | Which staff locker holds the badge (the break-room rota names it) |
| `lost_property` | 3 | The confiscation tray's tool: lockpicks, bolt cutters or a jammer |
| `stores_cutters` | 2 | Bolt cutters on the stores' shelf, or an empty hook |
| `second_key` | 3 (was 2) | The cabinet's vault key: the armoury, the company secretary, **or the boardroom's ceremonial box** |
| `inspection` | 3 | When the president's vault inspection happens: bank second 300, 420 or 540 |
| `delivery` | 2 | Whether the armoured car docks this heist (always on the delivery night) |

`second_key` growing from 2 to 3 options changes which option some seeds pick: the layout seeds' other choices are unaffected (each name hashes alone), and seed 0 stays option 0.

---

## 2. Shared mechanics (the framework builds these once)

### The crew's notebook (extends `GBKeyring`)

- `keys` stays as is. New synced `notes: PackedStringArray` and `give_note(id: String, by := 0) -> bool`, `has_note(id) -> bool`, `NOTES` (id -> display name). Event `note_taken {by, note}`.
- Note ids: `digit_1`, `digit_2`, `digit_3`, `dial_manual`, `locker_no`, `timelock_code`, `inspection_time`, `inspection_order` is a KEY (below).
- New key ids: `engineer_card`, `appointment_slip`, `vip_pass`, `inspection_order`, `maintenance_key`, `override_key`, `cuff_keys`.
- **Key passes:** `GBKeyring.PASSES` maps a key to the gates it opens: `{"engineer_card": ["hoist_gate", "hoist_gate_b1"], "maintenance_key": ["booth_door"], "cuff_keys": ["clink_door"], "badge": ["man_trap"], "vip_pass": ["man_trap"], "inspection_order": ["man_trap"], "override_key": ["mantrap_override"]}`. `has_pass(gate_id) -> String` returns the first held key that opens it, or "".
- `ManTrap` asks `keyring.has_pass("man_trap")` instead of `has_key("badge")` (one line). A new interaction provider, `GBKeyLocks`, offers "Open with <key>" (1 s, quiet, event `key_used {by, key, gate}`) on any obstacle in `PASSES` that is shut, and opens it through the obstacle's own `_open()`.

### Levers: `GBLever` (`scripts/levels/grand_bank/gb_lever.gd`, extends `GBSetPiece`)

Every LURE and POWER room extends it and sets:

| Field | Meaning |
|---|---|
| `lever_id` | unique id, the `GBRoomRoles` `gives` entry |
| `use_time` | seconds of hold E to pull it |
| `window` | seconds the effect lasts |
| `cooldown` | seconds after the window before it can be pulled again |
| `uses` | per heist (0 = unlimited) |
| `noise` | metres: `heist.make_noise(at, noise)` when pulled |
| `checker` | the guard sent to look when the window ends (a `GBPopulation` guard name, or "" for the nearest on-duty guard) |

- Synced: `active_until`, `ready_at`, `used`. Host-only `_apply(by)` and `_end()` hooks. Optional `hazards() -> Array[Dictionary]` while active (in `SlipTrip`'s format): `GBSetPieces.hazards()` includes every active lever's, so the flood needs no SlipTrip change.
- Event `lever_pulled {by, lever}` and `lever_ended {lever}`. Only while the heist is quiet (`CASING`): in the alarm, levers do nothing and say so ("Nobody's falling for that now").
- **The check:** when a window ends, `checker` walks to the lever and investigates it (`guard.investigate(at)`). Someone still there is in his view. That is the cost every lever pays.

### Errands: `GBErrands` (`scripts/levels/grand_bank/gb_errands.gd`)

`send(names: Array[String], to: Vector3, seconds: float, why: String) -> void`: each named on-duty guard or staff member walks to `to`, stands there `seconds`, then resumes his route. Perception stays on: if he sees the crew, the errand ends at once. Host-only; built on `GBPopulation._set_route` plus a stand timer. A knocked-out or tied guard ignores errands.

### Blackouts (helpers on `GBLever`)

- `blind_cameras(seconds)`: `jam(seconds)` on every Grand Bank camera (the existing `SecurityCamera.jam`).
- `lasers_off(seconds)`: the cart hatch's `BlinkingLaser` stays unlit.
- Neither stacks: a second blackout extends to the later end, never adds.

---

## 3. What each room contributes

Numbers are the values to build; tuning is a playtest call (section 15). "Keep" rooms are already tied and only need their row. Where I deviated from the approved proposal (Appendix A), the row says **Deviation** and why.

### 3a. KEY and CODE rooms (plan: room-roles-keys-codes)

| Room | Contribution (as built) | Layer | Numbers | Saboteur and noticing |
|---|---|---|---|---|
| TLR Teller aisle | Keep: the head teller opens the east teller gate | 1 | existing | existing |
| MGR Manager's office | Keep: the manager knows the combination | 1, 5 | existing | existing |
| PRS President's office | Keep: the president's key | 5 | existing | existing |
| CNT Counting room | Keep: the clerk's cage key | 6 | existing | existing |
| ARC Archives | Keep: the Founder's ledger | 5 | existing | existing |
| **ATM** ATM lobby | **The engineer card.** The third thump in 20 s spits out a maintenance card: key `engineer_card`, opens both hoist gates | 2 | thump 1 s; 3 thumps; each thump noise 5 m; after the card, the ATM is out of order | Each thump is audible: a saboteur thumping it near the hall guard draws him. The card is on the keyring for everyone |
| **LOA** Loans hall | **The approved application.** Unmasked, chat with the loan officer (hold E 8 s at his desk while he's there): key `appointment_slip`. With it, the appointment grille's hold is 3 s instead of 12 s | 2 | 8 s chat; once | Unmasked only; a masked player can't. Nothing to sabotage beyond wasting 8 s |
| **MAI** Mail room | **The registered parcel.** At bank second 360 the mail clerk sorts a parcel at the belt's head for 30 s; grab it (hold E 2 s) before he does: key `clerk_key` (the clerk's spare). Missed, it goes to the counting room's pigeonhole (a KeyHook there, a second chance) | 6 | at 360 s; 30 s window; 2 s grab | Grabbing it in view of the mail clerk makes him report (civilian rules). Visible on every clock |
| **LOK** Staff lockers | **The staff badge.** Twelve lockers; one (`badge_locker`) holds key `badge`. Opening a locker: 2 s, a clang of 4 m. With note `locker_no`, the right locker shows its number in the prompt ("Locker 7: the rota said this one") | 4 | 12 lockers; 2 s; 4 m clang each | Searching all twelve is loud (12 clangs). The rota saves noise. The saboteur can clang lockers near the security desk guard |
| **BRK** Staff break room | **The rota board.** Read it (2 s): note `locker_no`, and the time of the next shift change (`shift` choice) is shown on the prep board | 4 | 2 s | Harmless; a reading player in a staff room is trespassing if unmasked |
| **CSH** Cash office | **The time-lock override code.** The cash officer's desk diary: note `timelock_code`. With it, the time-lock controller in the server room opens the gate with no laptop (hold E 6 s, silent) | 3 | 6 s at the controller | **Deviation:** the proposal had "which lock tonight uses", but the van's brief already says it (stage 6's rule: visible while casing). Layer 3 had no social answer; this gives it one |
| **VPO** VPs' offices | **The combination digits.** Two of the three desks (`digits`) have a sticky note: notes `digit_1` and `digit_2`. 2 s each, a drawer squeak (3 m) | 5 | 2 s each | Only on the "dial" lock does it matter; on other locks the notes say "Wrong vault, wrong night" (a joke, and a clear signal) |
| **PVU** Founder's Room | **The Founder's riddle.** The portrait's plaque (read 3 s): note `digit_3` | 5 | 3 s | **Deviation:** the proposal said "the wheel order for the two-person wheel", but the wheel has no wrong order. The plaque gives the third digit instead |
| **RDG** Reading room | **The maker's manual.** The card catalogue (hold E 4 s): note `dial_manual`. The dial needs one fewer tumbler | 5 | 4 s | Quiet room; the archivist wanders through |
| **The dial itself** (layer 5, "dial" nights) | Each known digit pre-sets one tumbler; `dial_manual` removes one more; all three digits known: "Dial it in" (hold E 3 s, no listening, no noise rules) | 5 | 3 tumblers; 3 s with all digits | The digits are crew knowledge: anyone can dial them in, the saboteur too, but it only ever helps |
| **BRD** Boardroom | **The ceremonial box.** On `second_key` option 2 the cabinet's vault key is in the box (hold E 3 s, a chime of 6 m) | 5 | 3 s; 6 m | The chime reaches the gallery guard's loop |
| **SCY** Secretary's room | **The president's diary.** Read it (3 s): note `inspection_time`; the prep board shows "Inspection at 4:5x". At that bank second (`inspection`), the booth guard holds the man-trap open for 60 s and faces the vault door | 4 | 60 s window; once | Happens whether or not anyone read it; only the diary says when. A crew in the man-trap during it is seen by nobody but the booth guard's back |
| **CMP** Company secretary | **The company seal.** Stamp the diary's inspection note (needs note `inspection_time`; hold E 4 s): key `inspection_order`, which cycles the man-trap like a badge, any time | 4 | 4 s; needs SCY first | A second badge-like pass: redundancy, not a new rule |
| **PVT** Private banking lounge | **Mr Fennimore's appointment.** A VIP dozes in the lounge (Customer5, the ATM-lobby wanderer, becomes Mr Fennimore, so the NPC budget stays 30). Take his bowler hat (hold E 3 s, unmasked or masked; he doesn't wake unless there's a noise within 6 m): key `vip_pass`, which cycles the man-trap | 4 | 3 s; wake radius 6 m | If he wakes he complains to the nearest guard (civilian report) |
| **PLT** Plant room | **The maintenance key.** On a hook: key `maintenance_key`, opens the booth's back door from outside (layer 4's physical answer no longer needs someone inside) | 4 | 1 s | **Deviation:** "resets a jammed man-trap" assumes a jam state the man-trap doesn't have; opening the booth door is the same help |
| **GBR** (key half) | **The override key** in the guards' key cabinet (hold E 2 s): key `override_key`. With it, the man-trap override holds both doors 30 s without holding up the booth guard | 4 | 30 s; once per key turn, 90 s cooldown | The booth guard sees the person at the override if he's at his post |
| **PAV** Pavilion room | **The lookout.** A crewmate standing at the window (a 1.5 m spot) makes the HUD show the armoured car's approach and, in the alarm, the police arrival 30 s early for everyone | escape | while someone stands there | Costs a player standing still; the saboteur as lookout can't fake it (the HUD line is computed) |

### 3b. LURE and POWER rooms (plan: room-roles-levers)

| Room | Lever | use / window / cooldown / uses | Cost | Effect |
|---|---|---|---|---|
| **HAL** Grand hall | Chandelier crash (existing drop) now also an errand | existing / 20 s / - / once | the crash's noise | GuardHall and GuardFront go to the crash and stand 20 s |
| **CAF** Penny's Cafe | **The decaf swap.** Swap the control room's coffee order (2 s) at the counter between bank seconds 240-300 (when the order is up, shown on the cafe's board); carry the tray (a carryable, one hand) to the control room or send it up the dumbwaiter, and put it on the desk (2 s) | 2 s / 60 s / - / once | the tray is suspicious if a guard sees it carried masked | GuardOperator dozes: `blind_cameras(60)` and `cameras_watched()` false |
| **CAN** Canteen | **The lunch bell.** Ring it (1 s) | 1 s / 90 s / 240 s / 2 | noise 15 m | Errand: GuardTea and the staff of G and 1 (teller, barista, loan officer, mail clerk, trader) to the canteen for 90 s. Checker: GuardTea |
| **TRD** Trading floor | The SELL! bell (existing stampede) | existing / 20 s / existing | existing | Adds: GuardTea and the operator's attention: the trading floor camera and the mezzanine camera look at the floor for 20 s (others blind for that time: `blind_cameras` on all but CamTrading) |
| **GBR** Guards' break room | **Donut time.** Carry the donut box (a carryable from the canteen counter) to the break room table (2 s) | 2 s / 30 s per guard / - / once | none | The next two guards whose route passes within 12 m stop at the table 30 s each (errands queued) |
| **LNG** Executive lounge | **The Founder's anthem.** Play the piano (hold E 5 s; the existing note gag stays for a tap) | 5 s / 40 s / 300 s / 2 | noise 12 m | Errand: GuardExec, the secretary and the president (if in) to the lounge, 40 s. Checker: GuardExec |
| **CLD** Cold store | **Cold storage.** Lure the rover into the freezer: throw something in (any item) while GuardRover is within 10 m; he goes to look (`investigate`); shut the door (existing) while he's inside | - / 120 s / - / once | shutting makes the existing slam | GuardRover shut in 120 s, then he bangs out (existing thaw), angry: he investigates the freezer's surroundings |
| **PMP** Pump room | **Flood the gate hall.** Open the valve (hold E 4 s) | 4 s / 45 s / - / once | noise 8 m (pipes) | The gate hall floor becomes a `SlipTrip` spill for 45 s (sprinting trips, players and guards); GuardBooth leaves his booth to mop (errand to the gate hall, 45 s) |
| **SRV** Server room | **Reboot the camera server** (hold E 5 s) | 5 s / 45 s / - / once | a loud click in the control room: noise 6 m there | `blind_cameras(45)`; GuardOperator checks the server room after |
| **CTL** Control room | **The laser switch** (toggle, 1 s) | 1 s / 30 s / 60 s / 0 | GuardOperator sees whoever is at the switch | `lasers_off(30)` on the cart hatch |
| **PLN** Plant deck | **The breaker** (hold E 3 s) | 3 s / 60 s / - / once | noise 10 m; GuardWing walks up to reset it (checker) | `blind_cameras(60)` and `lasers_off(60)`; emergency lighting (the level's lights dim to 40% while it lasts) |

### 3c. ROUTE and TOOL rooms (plan: room-roles-routes-tools)

| Room | Contribution | Numbers |
|---|---|---|
| MEZ, STC, BEL, LAU, TUN, SPR, DIN | Keep (existing ways and loot routes; DIN is the dumbwaiter's top stop) | existing |
| **PGC** Pigeon Court | **The bag drop.** A bag thrown or dropped down the court from the balconies (storeys 1 and 2) lands in a skip in the lane; the skip is 4 m from the van's back door, and a bag in it is "half secured": it counts if anyone carries it the last 4 m | skip AABB 2 x 1 x 1.2 m |
| **BAY** Armoured-car bay | **The delivery window.** On `delivery` heists (and the delivery night) the armoured car docks at bank second 420; both hoist gates stand open for 120 s | 120 s; once |
| **TUB** Tube Exchange | **Send it down.** A new tube station at the B1 vault lobby; the tubes carry the small tools (lockpicks, laptop, jammer, keycard cloner) and the manual, not just light loot | existing tube speed |
| **SDR** Safe-deposit reception | **The appointment desk.** Book a box viewing (unmasked, hold E 6 s): the vault clerk escorts the booker from the deposit hall to the day gate and opens it (a Teller-style keyholder walk, like the manager's) | 6 s; escort speed: the clerk's walk |
| **CEL** Cafe cellar | **The barrel ramp.** A new crawl from the cellar's back wall to the old tunnel (crouch, about 14 m): a quiet way into B2 that skips layers 1 and 2. Geometry change in `GrandBankRooms`/`GBWaysIn` | crawl only; hands empty |
| **GAL** Executive gallery | **The bridge rope.** Tie off on the bridge (hold E 3 s, once); then anyone can slide to the hall floor (2 s, one-way) | 3 s tie; 2 s slide; noise 4 m on landing |
| **HEL** Helipad | **The news chopper exit.** A flare on the helipad (hold E 3 s) calls a news chopper: it arrives 60 s later, hovers 45 s, and takes up to 4 bags loaded at its winch (2 s each); the crew still leaves in the van (bags only: a second way out for loot, not for people). Bags it takes are secured with a +10% style bonus; it can't come during the alarm's last 60 s | 60 s; 45 s; 4 bags; once |
| **COI** Coin store | **Counterweights.** Load 3 coin sacks onto the hoist's counterweight cage (2 s each): the hoist moves at 6 s a storey instead of 12 | 3 sacks; permanent for the heist |
| **SEC** Security lobby | **Lost property.** The confiscation tray holds one tool by `lost_property` (lockpicks, bolt cutters or a jammer), and it's where guards hand in a confiscated manual | take 1 s |
| **REN** Renovation wing | **The builders' kit.** A drill and a thermal charge lie on site (tool items, the van's kinds) | 2 items |
| **PLS** Pallet store | **The pallet jack.** A tool-like item: one player can push the gold cart with it (no pair needed) at 50% of the cart's speed, a clatter of 6 m every 2 s | 50%; 6 m / 2 s |
| **STR** Stores | **Bolt cutters on the shelf** when `stores_cutters` is 1 | 1 item |
| **ARM** Armoury | **The cuff keys** (key `cuff_keys`: opens the Clink's door quietly) and **the spare radio** (a tool-like item: its carrier gets captions of every guard's callout with his room's name, "Guard, server room: checking a noise") | 1 s each |

### 3d. VAULT rooms

SDH, CHK, VLB, LLB, GTH, MTR, BTH, CHT, ROT, VLT, BUL, CLK: keep. Rows only.

---

## 4. The prep board (HUD)

Owned by `scripts/ui/prep_board.gd`, hooked into `hud.gd` with one line.

- **Always on (Grand Bank, from CASING):** six pips under the stat chips, labelled 1-6. A pip is **grey** with no answer in hand, **gold** with at least one answer in hand, **green with a tick** once the layer is passed.
- **"An answer in hand"** for a layer: the crew's keyring holds a key or note in `GBRoomRoles.answers_for(layer)`, or a crew member carries a tool that answers it, or a lever for it is in its window.
- **Hold Tab (new input action `prep_board`, rebindable):** the full board, a panel with one row per layer: its name ("4 The man-trap"), the answers the crew holds now by name ("a staff badge", "the breaker: 41 s"), and "passed" once it is. It lists only what the crew holds, never the answers still out there: the board rewards errands, it doesn't spoil the search.
- **"Passed":** a crew member has stood beyond the layer (a per-layer set of rooms, from `GrandBankRooms`) once.
- Updates at 4 Hz from synced state; every peer computes it alone.

## 5. The van route board

### Where and what

- A board on the van's cargo wall (east wall, between the planning board and the tailgate; if the measured wall has no room, a flip chart hanging from the cargo roof at the bulkhead end). Three cards side by side, each: the route's name, its style icon, its step count, and its full numbered step list.
- Built by `scripts/gameplay/route_board.gd` (a child of heist.gd, like `Planning`), only when `level.vault_routes()` is non-empty (the Grand Bank).
- **The step lists are readable only while riding** (heist STAGING). On arrival the cards flip to their backs ("Memorised it? Good.") for the rest of the heist.

### Choosing

- Each player presses E on a card: their vote (a pip on the card in their crew colour). Pressing another card moves it.
- The host holds E on a card for 1 s: it's locked ("THIS ONE" stamp); votes stop.
- If the host never locks one, the van's departure locks the most-voted card; a tie goes to the host's vote, then to card 1.
- Synced: `votes {peer: card}`, `chosen` (-1 until locked). A late joiner sees the chosen card.
- Play again on the same layout keeps the chosen route; a new layout clears it.

### Generating the three routes: `GBVaultRoutes` (`scripts/levels/grand_bank/gb_vault_routes.gd`)

Pure, deterministic per layout: `routes(lvl: GrandBankLevel) -> Array[Dictionary]`, three of them, each `{id, style, name, steps: Array[Dictionary]}`. A step:

```
{"id": "lok_badge", "short": "Get a staff badge from the lockers", "long": "Staff lockers, ground floor, east: ...",
 "room": "LOK", "layer": 4, "done": {"kind": "key", "id": "badge"}}
```

`done` kinds: `key`, `note`, `event` (a heist_event kind, optional data match), `gate` (an obstacle open), `zone` (a crew member in a room code), `layer` (the layer passed), `lever` (a lever pulled), `loot` (N bags secured), `escaped`.

Templates (each step is used only if its room row is available on this seed; otherwise the template's listed fallback):

| Style | Name | Way in | Layers 1-6 (first choice, fallback) | Way out |
|---|---|---|---|---|
| social | The Smooth Talk | `front`, as customers | 1: head teller (TLR); prep: rota (BRK) then the badge (LOK); prep: loan (LOA); 2: appointment desk escort (SDR), fallback the day-gate key off the checkpoint guard; 3: override code (CSH) at the controller (SRV), fallback the schedule; 4: the badge, or the inspection (SCY) if it falls before minute 9; 5: by lock: manager walk (MGR) / the president's and cabinet's keys (PRS, BRD or wherever `second_key` is) / the builders' drill (REN); 6: the registered parcel (MAI), fallback frisk the clerk | the hoist to the car bay, the van |
| quiet | The Quiet Professional | `cellar` then the barrel ramp (CEL), fallback `subway` | 1-2: skipped by the tunnel; 3: the schedule's window (any wall clock), fallback wind the master clock; 4: the laser switch (CTL) or the breaker (PLN), then the cart hatch crawl; 5: by lock: digits (VPO, PVU) or the maker's manual (RDG), then dial by ear / the thermal drill / the spur wall from the tunnel; 6: bolt cutters (STR if there, else bring them) | the hoist to the car bay, with counterweights (COI) |
| loud | The Circus | `bay`, the roller door with the thermal charge | levers first: the lunch bell (CAN), then the chandelier (HAL); 2-3: the hoist shaft with the engineer card (ATM); 4: flood the gate hall (PMP), then the jammer on the panel; 5: the lock's tool answer, the two-person wheel; 6: through the bars, or bolt cutters | the news chopper (HEL), fallback the hoist and the bag drop (PGC) |

Rules every generated route must meet (tested): 8 to 14 steps; starts with a way in, ends with "Everyone in the van" (`escaped`); covers every layer 1-6 with a step or an explicit skip step ("The tunnel goes under layers 1 and 2"); its prep steps visit at least 3 different storeys (that is what makes rooms matter); any two routes share at most 40% of their step ids (Jaccard); every step's room row is available on this seed; every gate a step relies on is in `GBRoutes.layer_routes()` or `GBWaysIn.approaches()`.

### The route as the main objective: `GBRouteTracker` (`scripts/levels/grand_bank/gb_route_tracker.gd`)

- Host-authoritative; checks the chosen route's steps at 4 Hz and on heist events. Synced: `route_id`, `done: PackedInt32Array` (step indexes), `current` (the first step not done).
- **Out of order counts.** A step's `done` condition met at any time marks it done; the "current" step is the first undone one.
- **Deviation:** when a layer is passed (section 4), every step of that layer and its prep steps are marked done ("skipped": shown struck through in the manual and on the results). Other answers just work.
- Event `route_step_done {index, by, skipped}`.
- **The HUD route line** (`scripts/ui/route_line.gd`, under the mode badge): "Next: " + the current step's `short`. Nothing else: no room, no distance, no arrow. Hidden in staging (the board is there) and once escaped.
- **The Job stays.** The seed's job (`job.gd`) keeps its own chip; the route is the plan to the vault and out, the job is a side order.
- **"Stuck to the plan":** at the results, if every step was done (not skipped) and the van left, the crew gets +$1,000 (Results line "Stuck to the plan"). progression-balance should check it against the score line.

### The route run: `--dev-vault-route-run[=ROUTE]`

`scripts/levels/grand_bank/dev_vault_route_run.gd`, flag in `Network.parse_dev_args()`. Host, Grand Bank only. For each route (or the one given, 1-3): restart the heist on the same seed, pick the route, then for each step teleport the host's player to the step's spot, perform the step's action through real interaction requests (like `--dev-tools-run`), and wait for `route_step_done`. Prints `[vault-route] seed S route R step K <id> ok` and ends `[dev-vault-route] done: 3/3 routes completable`. Run on seeds 0, 1, 2, 7 before the framework's last PR, and by every room task that adds a step.

---

## 6. Heisting for Dummies

### The item

- `scripts/gameplay/manual_item.gd`, a carryable (extends `carryable.gd`): `item_kind = "manual"`, 1 kg, no value, never secured, never slows you. One per heist, on the tool rack in its own slot after the tools (only on levels with routes).
- **The trade-off:** it takes the carrier's one hand slot. The holder carries no tool and no loot while holding it. A crew of four that brings it brings three tools. Handing it over, throwing it and dropping it use the existing take, throw and drop rules; thrown, it bonks like light loot (`Bonk` at > 3 m/s) and lands with an impact noise.
- **The look:** a chunky yellow-and-black paperback (original design: a cartoon pigeon in a domino mask on the cover; no real book's logo, layout or trade dress). Placeholder: a yellow box with a black band and a `Label3D` "HEISTING FOR DUMMIES". Asset request in `docs/ASSET_MANIFEST.md`.

### Reading it

- **Hold the aim button** (`aim`) while holding the manual: the book opens in both hands. While reading: no interact, no throw, no fire, no takedown; walk speed 60%, no sprint, crouch allowed.
- **The page** (`scripts/ui/manual_view.gd`): a panel on the right 45% of the screen, the chapter title of the current step's layer, then the chosen route's steps numbered with the `long` text: done steps struck through, the current one highlighted, skipped ones in grey with "(skipped)". Only the reader sees it.
- Bonked, punched, knocked down, caught or tased: the book shuts and drops.
- **Chapter titles** (translatable, one per section of the route):
  - Cover: "Heisting for Dummies: The Complete Fictional Guide"
  - Way in: "Chapter 1: Getting In (Through the Door Is Fine)"
  - Layer 1: "Chapter 2: Staff Only, and Other Suggestions"
  - Layer 2: "Chapter 3: Gates, and Why They Are Locked"
  - Layer 3: "Chapter 4: Time Is a Lock"
  - Layer 4: "Chapter 5: Two Doors, One of You"
  - Layer 5: "Chapter 6: The Big Round Door"
  - Layer 6: "Chapter 7: Gold Is Heavy, Lift With Your Knees"
  - Way out: "Chapter 8: Leaving (The Important Part)"
  - Back cover blurb: "Over zero copies sold!"

### Without the manual

The HUD route line shows only the current step's short name. The rest is memory, the van board and voice chat. That is the point: the manual's reader becomes the crew's navigator, reading the steps aloud.

### Guards and the manual

- **Loose:** a guard who sees the manual lying loose within 8 m (`Guard.sees`) walks over (an `investigate`), picks it up (2 s), and the banner says "A guard found a copy of Heisting for Dummies!" (anonymous). Every guard is **on their toes** for 60 s: view range ×1.2. He then walks it to the security lobby desk and puts it on the lost-property tray (SEC), where the crew can take it back.
- **Read in public, unmasked:** reading it counts as trespassing for `spot_factor` (`TRESPASS_RATE`) wherever you stand: a customer reading Heisting for Dummies in the hall draws attention. Holding it shut does not.
- **Never lost:** out of reach (a shaft, a gap) it goes to the nearest walkable point (`Reach`, existing); confiscated, it is always on the tray; Play again puts it back on the rack.

---

## 7. Networking and authority

- Host-authoritative: the notebook, levers, errands, route choice, route progress, the manual's carrier and confiscation. Synced through `NetUtil.add_sync` like `GBKeyring`.
- Clients compute the prep board, the route line and the manual page from synced state; nothing per frame beyond 4 Hz checks.
- Late joiners (spectators mid-heist) see the chosen route's line like everyone else; they never get a vote.

## 8. The saboteur review

| Rule | How a saboteur can abuse it | How the crew notices |
|---|---|---|
| Levers' cost | Pull a lever when the crew is exposed at its spot, so the checker finds them | The lever's banner ("Lunch is served!") is public; who pulled it shows in the reveal |
| Lockers' clang | Clang lockers next to the security desk | Noise is heard; with the rota there's no reason to search |
| The vote | Vote for the hardest route | The host decides; votes are visible pips |
| The manual | Bring it and "lose" it near a guard, or read the wrong step aloud | The guard banner; the manual's last holder is in the reveal's log; the HUD line always shows the true current step |
| The digits | Nothing: notes only help | - |
| The bag drop | Throw a bag into the court with no one in the lane | The skip is in sight of the van |
| The chopper | Call it early so it leaves before the loot is up | Its countdown is on the prep board for everyone |

## 9. The Branch Office

**Grand Bank only for now.** The Branch Office is the five-minute quick job and the demo map: one storey, one vault, two or three answers per obstacle. Three routes there would differ by one or two steps, and a manual for a two-minute walk is a joke that costs a tool. The framework stays level-agnostic (`Level.vault_routes() -> Array[Dictionary]` returns [] by default; the route board and the manual appear only when it's non-empty), so a later level can opt in by implementing it.

## 10. Acceptance criteria

| # | Criterion | Proven by |
|---|---|---|
| A1 | All 62 major rooms have a `GBRoomRoles` row with at least one role; every `gives` id is defined | `test_grand_bank_room_roles.gd` |
| A2 | Every built room's interactable is within 0.6 m of the navmesh on seeds 0, 1, 2, 7 | `test_grand_bank_room_roles.gd` |
| A3 | Every layer has at least two answers available on every seed 0-19 | `test_grand_bank_room_roles.gd` |
| A4 | Three routes per seed, styles social, quiet, loud; 8-14 steps; pairwise Jaccard <= 0.4; prep steps on >= 3 storeys; every layer covered or skipped | `test_gb_vault_routes.gd`, seeds 0-19 |
| A5 | Every route is completable: the route run prints `done: 3/3` on seeds 0, 1, 2, 7 | `--dev-vault-route-run` |
| A6 | The route choice syncs to every peer within 0.5 s; the host lock wins; no lock: most votes, tie: host's vote, then card 1 | `test_route_board.gd`; a two-client session check |
| A7 | The HUD route line shows exactly one step's short text (<= 48 characters in English) and updates within 0.5 s of the step's condition | `test_gb_route_tracker.gd` |
| A8 | Passing a layer by another answer marks its steps skipped; the line moves on | `test_gb_route_tracker.gd` |
| A9 | The step lists are visible only in STAGING (board) and in the open manual | `test_route_board.gd`, `test_manual_item.gd` |
| A10 | The manual takes the hand slot; reading blocks interact, throw and fire and sets speed to 60% | `test_manual_item.gd`; a scenario |
| A11 | A guard who sees the loose manual takes it to the tray within 30 s on the bank's navmesh; it is never unreachable | `test_manual_item.gd`; the route run's manual step |
| A12 | Every lever has its window, cost, cooldown and uses as in section 3b, does nothing in the alarm, and its checker investigates when it ends | one test per lever task |
| A13 | The prep board's pips match the crew's state on host and client | `test_prep_board.gd` |
| A14 | No new per-frame host cost above 0.1 ms on the bank with four players (`--perf=30` before and after) | `--perf` |
| A15 | All new player-facing text goes through `tr()`/`I18n`; `python3 tools/i18n/extract.py --check` passes | CI |

## 11. Out of scope

- The Branch Office and the other targets (section 9).
- New art, models and audio (placeholders; requests in `docs/ASSET_MANIFEST.md`).
- Waypoints, arrows or minimap markers for the route: deliberately never.
- A choice of more than three routes, or players authoring their own.
- New guard AI states beyond errands and "on their toes".
- Rebalancing payouts beyond the one "Stuck to the plan" bonus.

## 12. Risks

| Risk | Mitigation |
|---|---|
| The level script grows: 40 new mechanics | Each room is its own script under `scripts/levels/grand_bank/roles/`, loaded from its data row; `grand_bank_level.gd` gains one line (`GBRoomRoles.build(self)`) |
| Levers stack into "guards always away" | Uses and cooldowns; errands end on sight; the alarm cancels them; a playtest metric: median seconds per heist with any lever active (target under 40% of CASING time) |
| Routes too long to remember | 8-14 steps; the short names are task-sized; the manual exists; human playtest judges (section 15) |
| A seed where a template has no fallback | The generator test runs seeds 0-19 and fails loudly; every template row has a fallback that always exists (a tool answer) |
| "For Dummies" is a registered trademark of a publisher | The owner chose the name; the design avoids the real series' logo, colours, layout and tagline. **A human must judge** before a commercial release; a drop-in rename is one translation key ("Heisting for Beginners") |
| Network load from new synced nodes | Synced fields are small and change rarely; no new NPC (Mr Fennimore replaces Customer5) |
| Many parallel PRs on one map | File ownership per issue (the plans list it); shared files are touched only by the framework |

## 13. What a human must judge

- Is choosing a route fun, or a chore? Do crews argue at the board (good) or skip it?
- Memorisation: without the manual, how many steps does a crew get in order? Target: at least 70% of steps done in order (`route_step_done` with `skipped` false) in a human playtest; if it's under 40%, the routes are too long; above 95%, the manual has no value.
- Does the manual's reader enjoy navigating, or feel benched?
- Do the levers' windows feel generous or stingy (20-120 s)?
- Is any room still pointless in play? Heatmap of visits per room across playtests (heist log).

## 14. What this replaces or removes

- `ManTrap`'s hard-coded badge check becomes `has_pass("man_trap")`.
- The ATM's $200 thump gag stays but its third thump now gives the card (the money stays on the first).
- The proposal's PVU "wheel order", CSH "which lock tonight", and PLT "reset a jammed man-trap" are replaced (section 3a, Deviation).
- Nothing else is removed: every existing answer still works.

## 15. Art and audio needed (for `docs/ASSET_MANIFEST.md`)

The manual (book, open and shut, cover art); the route board's three cards; the lockers (12); the decaf tray; the donut box; the flare and the news chopper; the pallet jack; the spare radio; the bowler hat; the barrel ramp's crawl; the skip in the lane. Sounds: locker clang, ATM card spit, lunch bell, breaker thunk and emergency hum, server click, chopper, piano anthem (an original tune), pages turning.

---

## Appendix A: the approved room table

The owner's approved proposal (2026-12-03), generated from the proposal's data. Sections 1-3 refine it; where they differ, they win.

| Room | Floor | Gives | Before | Approved contribution (owner, 2026-12-03) | Layer |
|---|---|---|---|---|---|
| **BEL** The belvedere | Roof | ROUTE | tied: A way in; the roof sign | Keep. | 0 |
| **HEL** Helipad | Roof | ROUTE | none: Helipad, nothing | **The news chopper exit.** Hoist loot to the roof: a second extraction point, worth a style bonus, but slower to load. | exit |
| **PLN** Plant deck | Roof | POWER | none: Plant deck, nothing | **The breaker.** Throw it: 60 s of emergency lighting. Cameras and the laser grid go dark, but a guard is sent up to reset it. | 4 |
| **BRD** Boardroom | Executive (2) | KEY | weak: The table jump (gag) | **The board's ceremonial box.** Holds the cabinet's vault key (one of the 'two keys' answer). | 5 |
| **CMP** Company secretary | Executive (2) | KEY | none: Company secretary, nothing | **The company seal.** Stamping the president's diary note with it makes a 'vault inspection' order: the booth guard opens the man-trap for the bearer. | 4 |
| **DIN** Executive dining | Executive (2) | ROUTE | none: Executive dining, nothing | Keep the dumbwaiter's top stop here: a loot route from the top floor to the kitchen. | exit |
| **GAL** Executive gallery | Executive (2) | ROUTE | weak: The gallery guard | **The bridge rope.** Tie off on the bridge and drop through the atrium to the hall: the fastest way down from the top floor. | 1 |
| **LNG** Executive lounge | Executive (2) | LURE | weak: The painting; the piano (gag) | **The Founder's anthem.** Play it on the piano: the executives and the gallery guard (G8) gather to sing for 40 s, clearing the top floor. | 5 (the president's key) |
| **PRS** President's office | Executive (2) | KEY | tied: The president's safe, the signet job, his vault key | Keep. | 5 |
| **PVU** The Founder's Room | Executive (2) | CODE | none: The Founder's Room, nothing | **The Founder's riddle.** The portrait's plaque gives the wheel order for the two-person vault wheel (fewer failed spins). | 5 |
| **SCY** Secretary's room | Executive (2) | CODE | none: Secretary's room, nothing | **The president's diary.** Shows when he does his vault inspection: a 60 s window when the man-trap is open for him and the booth guard looks away. | 4 |
| **VPO** Vice-presidents' offices | Executive (2) | CODE | none: Vice-presidents' offices, nothing | **The combination digits.** Each VP's desk holds a sticky note with one digit, by seed (two desks of three have one). | 5 |
| **ARM** Armoury | First (1) | TOOL | none: Armoury, nothing | **The cuff keys.** Free a crewmate from the Clink or from cuffs anywhere. The guards' spare radio lets the holder hear every guard's callout (patrols shown on the minimap). | rescue |
| **BRK** Staff break room | First (1) | CODE | none: Staff break room, nothing | **The rota board.** Shows which guard carries the checkpoint key today and the staff-badge locker's number. | 2, 4 |
| **CLK** The Clink | First (1) | VAULT | tied: The Clink (busted players) | Keep. | rescue |
| **CTL** Security control room | First (1) | POWER | tied: The camera operator; the cameras | Keep. Add: the vault's laser grid switch (layer 4's crawl) is here, not in the booth. | 4 |
| **GBR** Guards' break room | First (1) | LURE | none: Guards' break room, nothing | **Donut time.** Leave the box from the canteen on the table: the next two guards on the tea round stop for 30 s each. The key cabinet holds the booth's override key. | 4 |
| **MEZ** Mezzanine gallery | First (1) | ROUTE | tied: The mezzanine drop (layer 1) | Keep. | 1 |
| **MGR** Branch manager's office | First (1) | CODE | tied: The branch manager (keyholder); the staff stair | Keep: the manager knows the combination (social answer, layer 5). | 1, 5 |
| **PAV** Pavilion room | First (1) | CODE | none: Pavilion room, nothing | **The lookout.** A crewmate posted at the pavilion window sees the street: everyone's HUD shows the police arrival 30 s early and the armoured car's approach. | escape |
| **PVT** Private banking lounge | First (1) | KEY | none: Private banking lounge, nothing | **Mr Fennimore's appointment.** A VIP with a vault box waits here. Borrow his bowler hat and bona fides: the booth waves 'him' through the man-trap. | 4 |
| **REN** Wing under renovation | First (1) | TOOL | none: Wing under renovation, nothing | **The builders' kit.** The contractors left a thermal lance and a heavy drill: the tool answers for the time-lock gate and the vault door, picked up on site. | 3, 5 |
| **SRV** Server room | First (1) | POWER | tied: The time-lock tape (a job) | Keep the job. Also: reboot the camera server, cameras down 45 s, once per heist, loud click in the control room. | 3, 4 |
| **TRD** Trading floor | First (1) | LURE | weak: Bearer bonds; the SELL! bell | Keep the bell. Its stampede now pulls the tea-round guard and the operator's attention (cameras watch the floor for 20 s). | 1–2 |
| **TUB** Tube Exchange | First (1) | ROUTE | weak: Pneumatic tubes (set piece) | **Send it down.** Small items (keys, the time-lock tape, the badge) go by tube to the B1 vault lobby station, so one runner can supply the vault team. | any |
| **ATM** ATM lobby | Ground (G) | KEY | weak: Thump it for $200 (gag) | **The engineer card.** Thump the ATM three times: it spits out an engineer's maintenance card that opens the cash-hoist gate. | 2 (the hoist shaft) |
| **BAY** Armoured-car bay | Ground (G) | ROUTE | weak: The day's cash on some nights; the armoured-car night | **The delivery window.** When the armoured car docks, the cash-hoist gate stands open for 2 minutes: loot goes straight down or up the hoist. | 2, exit |
| **CAF** Penny's Cafe | Ground (G) | LURE | none: Customers and the barista only | **The decaf swap.** Penny makes the control room's coffee order at the quarter hour. Swap it for decaf and carry the tray up the dumbwaiter: the camera operator dozes, cameras blind for 60 s. | 4 (crawl past the laser unseen) |
| **CAN** Canteen and kitchen | Ground (G) | LURE | none: Canteen and kitchen, no heist link | **The lunch bell.** Ring it: staff and the tea-round guard (G3) go to lunch for 90 s, so the west side and the trading floor are clear. | 1–2 |
| **CSH** Cash office | Ground (G) | CODE | weak: The day's cash (by seed) | **Tonight's vault lock.** The vault-door ledger on the cash officer's desk says which of the three locks tonight's seed uses (combination, drill or two keys), so the crew stops guessing. | 5 |
| **HAL** Grand hall | Ground (G) | LURE | tied: Layer 1 (vault the counter, drop from the mezzanine); the statue; chandelier drop | Keep. Dropping the chandelier now also pulls both hall guards to the crash for 20 s. | 1 |
| **LOA** Loans hall | Ground (G) | KEY | none: The loan officer and a camera only | **The approved application.** Get a loan approved (an unmasked chat beat with the loan officer): his stamp makes an appointment slip the vault clerk accepts, so the appointment grille opens without the wait. | 2 (appointment way in) |
| **LOK** Staff lockers | Ground (G) | KEY | none: Staff lockers, nothing | **The staff badge.** One locker by seed holds a staff badge: the social answer for the man-trap. The locker number is on the break-room rota. | 4 |
| **MAI** Mail room | Ground (G) | KEY | weak: The mail conveyor (moves loot) | **The registered parcel.** At 10:30 on the bank clock the internal mail brings the vault clerk's spare cage key. Intercept the sack before the mail clerk sorts it. | 6 (bullion cage) |
| **PGC** Pigeon Court | Ground (G) | ROUTE | weak: Pigeons, the plank between balconies | **The bag drop.** Bags thrown down the court land in the lane's skip by the van's back door: a loot route out from floors 1 and 2. | exit |
| **PLS** Pallet store | Ground (G) | TOOL | none: Pallet store, nothing | **The pallet jack.** One player can move the gold cart with it (no pair needed), but slowly and loudly. | 6, exit |
| **SDR** Safe-deposit reception | Ground (G) | ROUTE | none: No heist link | **The appointment desk.** Book a box viewing here (unmasked) and the clerk escorts you down past the day gate, as a customer. | 2 |
| **SEC** Security lobby | Ground (G) | TOOL | weak: The metal detector (gag) | **Lost property.** The confiscation tray behind the desk holds one tool by seed (a drill bit, lockpicks or bolt cutters), so a crew that brought the wrong tool can recover. | 3, 5 or 6 |
| **TLR** Teller aisle | Ground (G) | KEY | tied: Layer 1 staff line; the head teller (a keyholder); teller drawers | Keep: the head teller's lanyard opens the staff line. | 1 |
| **ARC** Archives | Lower ground (B1) | CODE | tied: The Founder's ledger job; rolling stacks | Keep. The ledger also names the vault's maker (see the reading room). | 5 |
| **CEL** Cafe cellar | Lower ground (B1) | ROUTE | none: Cafe cellar, nothing | **The barrel ramp.** A delivery hatch from the street into the cellar and a crawl through to the old tunnel: a quiet way in to B2. | 0, 2 |
| **CHK** Checkpoint | Lower ground (B1) | VAULT | tied: The day gate (layer 2) | Keep. | 2 |
| **CLD** Cold store | Lower ground (B1) | LURE | weak: The walk-in freezer (set piece) | **Cold storage.** Lure the B1/B2 rover (G12) into the freezer and shut it: he's out of the vault level for 2 minutes. | 3–5 |
| **CNT** Counting room | Lower ground (B1) | KEY | tied: Counting-room cash; the clerk's cage key; the misprint job | Keep. | 6 |
| **COI** Coin store | Lower ground (B1) | ROUTE | weak: Coin sacks (loot) | **Counterweights.** Load the coin sacks on the cash hoist's counterweight: the hoist carries gold twice as fast. | exit |
| **LAU** Laundry | Lower ground (B1) | ROUTE | tied: The laundry vent (layer 2); the laundry cart | Keep. | 2 |
| **RDG** Reading room | Lower ground (B1) | CODE | none: Reading room, nothing | **The maker's manual.** The card catalogue finds the vault door's manual: dial-by-ear gets one fewer tumbler to find. | 5 |
| **SDH** Safe-deposit hall | Lower ground (B1) | VAULT | tied: Deposit roulette; Box 404 job; the appointment grille | Keep. | 2 |
| **STR** Stores | Lower ground (B1) | TOOL | none: Stores, nothing | **Bolt cutters on the shelf** (by seed), the answer for the bullion cage if nobody brought them. | 6 |
| **VLB** Vault lobby | Lower ground (B1) | VAULT | tied: Vault lobby | Keep. | 2–3 |
| **BTH** Control booth | Vault level (B2) | VAULT | tied: The control booth | Keep. | 4 |
| **BUL** Bullion passage | Vault level (B2) | VAULT | tied: Bullion passage | Keep. | 6, exit |
| **CHT** Cart hatch | Vault level (B2) | VAULT | tied: The cart hatch crawl | Keep. | 4 |
| **GTH** Gate hall | Vault level (B2) | VAULT | tied: Gate hall: the time-lock gate | Keep. | 3 |
| **LLB** Lower lobby | Vault level (B2) | VAULT | tied: Lower lobby | Keep. | 3 |
| **MTR** Man-trap | Vault level (B2) | VAULT | tied: The man-trap | Keep. | 4 |
| **PLT** Plant room | Vault level (B2) | KEY | none: Plant room, the plant engineer | **The engineer's key.** His maintenance key resets the man-trap after a fault, so a jammed man-trap is no longer a dead end. | 4 |
| **PMP** Pump room | Vault level (B2) | LURE | none: Pump room, nothing | **Flood the gate hall** ankle-deep: guards slip (the existing slip-and-trip), and the booth guard leaves to mop. | 3–4 |
| **ROT** The rotunda | Vault level (B2) | VAULT | tied: The rotunda | Keep. | 5 |
| **SPR** The spur | Vault level (B2) | ROUTE | tied: The spur's drill wall | Keep. | 5 |
| **TUN** The old bullion tunnel | Vault level (B2) | ROUTE | tied: The old bullion tunnel | Keep. | 2, 5 |
| **VLT** The vault | Vault level (B2) | VAULT | tied: The vault | Keep. | 5–6 |
