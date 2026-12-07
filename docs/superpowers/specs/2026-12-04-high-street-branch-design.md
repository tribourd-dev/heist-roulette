# The High Street Branch: the Branch Office, cleaned up and deeper

Owner request, 2026-12-04: "another map in between the size of the other two but still bank. Three different options to choose from for the heist [three routes to one vault]. Art up to scale with the Grand Bank but unique. Intuitive, but still effort to get to the vault, multiple steps to get there." On its identity: "just clean up the original Branch Office but make it more in depth."

So this is the Branch Office's building, grown up: the same bones a player already knows (the hall with its atrium and grand stair, the café next door, the alley and the back lane, the manager upstairs, the vault behind the antechamber, the skylight), rebuilt bigger, cleaner and deeper, to the Grand Bank's art standard, with the Grand Bank's three-routes structure on a smaller scale.

**The original Branch Office stays as it is** (level `bank`): it's the demo map, the 5-minute quick job and the target of most scripted test runs. The new map is a new level.

## 1. Identity and numbers

| | Branch Office (`bank`) | **High Street Branch (`high_street`)** | Grand Bank (`grand_bank`) |
|---|---|---|---|
| Footprint | 30 x 22 m + café | **44 x 34 m + café + yard** | 56 x 48 m island block |
| Storeys | B1, G, 1, roof | **B2, B1, G, 1, roof** | B2, B1, G, 1, 2, roof |
| Indoor floor | ~1,700 m2 | **~4,500 m2** | ~10,500 m2 |
| Vault depth | 1-2 gates | **4 layers** | 6 layers |
| Target run | ~5 min | **~9-10 min** (the average over its routes) | ~15 min |
| Routes into the vault | none (free-form) | **3, picked at the van** | 3, picked at the van |
| Guards / civilians / cameras | 6 / 8 / 8 | **10 / 12 / 11** | 15 / 15 / 15 |

Name on the job board: **"The Prosperous & Unassailable Bank: High Street"**. Same bank, same livery, a bigger branch: brass, green marble, the Founder's portrait. Unique against the Grand Bank by being *compact and vertical*: one big hall you can always see across, everything stacked round it, the vault two floors under your feet. The Grand Bank is a maze of districts; the High Street Branch is a stack you learn by looking up and down.

## 2. Layout (north is -z; the street and the van south)

```
                        back lane (z -38) . . . . . . . . . . . . . . . . . . . . .
z -34 +---------+-------------------------------------------+---------+   loading
      | CAFÉ    |  staff corridor  lockers  break  | cash   |  YARD   |   yard
      | kitchen |  ------------------------------- | office | (gates, |   (van
      | + cellar|  [manager stair]  security  | antechamber   | dock)   |    bay)
z -20 +--door---+                              |  (to vault  |         |
      | CAFÉ    |      THE HALL (double height, atrium)      +--door---+
      | front   |  tellers' line  | stair (west)  |  loans   | ALLEY   |
z  0  +--door---+--------- front door ---- revolving door -----+---------+
                               [statue]           [VAN]
```

- **Ground (G):** the hall (double height, the mezzanine round it upstairs), the tellers' line with its staff gate, loans, the café next door (front, a small working kitchen, the walk-in freezer with its floor hatch, the bin yard out the back; #823), behind the tellers the staff corridor (lockers, break room, cash office), the antechamber at the back with the vault stair down, the yard and loading dock to the east, the alley.
- **First floor (1):** the mezzanine (public) over the hall; behind a staff door the manager's office, the records room, the security room (the tapes and the camera console), the meeting room; the light-well down to the antechamber.
- **B1, cash services:** the deposit hall (public by appointment), the counting room, the archive, the boiler room under the yard, the café's old wine cellar under the freezer, the forgotten coal workings behind its boarded doorway and the old coal tunnel from them (#823), the checkpoint at the vault stair's foot.
- **B2, the vault level:** the vault lobby, the time-lock gate, the vault door, the vault (loot), the bullion cage, the deposit-box room; and, on its own lines beside the vault, the old mine's landing gallery between its two inclines (#830).
- **B3, the old mine:** the drift and the old working right under the vault (#830; see "The mine under the vault").
- **Roof:** the skylight over the records room, the plant room, the alley fire escape down to the yard.

Intuitive by design: from the hall you can see every floor's edge (the atrium and the mezzanine); every stair is lit and signed (WorldSign storey signs); the vault stair is visible through the antechamber's glass door from the hall, so the goal is in sight from minute one and the effort is in the getting there.

## 3. The vault: four layers

| Layer | What | Answers (at least two each, every seed) |
|---|---|---|
| 1 | The staff side (the tellers' gate, the staff corridor door) | the head teller walked over; the staff badge (lockers); lockpicks |
| 2 | The checkpoint at the vault stair's foot (B1) | the day-gate key (the checkpoint guard, frisked); the appointment (the deposit hall's clerk); (the forgotten mine goes under all of layers 2-4, up through the vault's floor, #830) |
| 3 | The time-lock gate (B2) | its window (wall clocks); the override code (cash office) keyed in at the security room's console; the drill, loud |
| 4 | The vault door | the combination (two digits upstairs + one in the records); the manager walked down; the thermal lock drilled |

Inside: cash on shelves, the bullion cage (bolt cutters or the counting room's key), the deposit boxes.

## 4. The three routes (picked on the van's route board, as on the Grand Bank)

Each 7-10 steps, prep on at least three storeys, two routes sharing at most 40 % of their steps.

- **The Customer (social):** walk in as customers -> read the staff rota in the break room -> the badge from the lockers -> the head teller opens the staff gate -> book a deposit viewing, the clerk walks you past the checkpoint -> the override code from the cash office -> key it in at the security console -> walk the manager to the vault -> the cage with the counting room's key -> out by the yard.
- **The Night Shift (quiet; #830):** in through the café kitchen to the walk-in freezer, shift the boxes off its floor hatch, down the ladder into the old wine cellar (bring the van's drill: it rides in a pocket) -> find the boarded doorway behind the wine rack (follow the draught) and pull the boards off -> through the forgotten coal workings, crawl the old tunnel and go down the mine's two inclines to the old working under the vault -> climb the crates and drill up through the vault's floor (a long, hot, heard-upstairs job) and climb the rope ladder in -> bolt cutters (the builders' pair in the old drift some nights, else the van's) through the cage -> bags down the hole, back up the mine and up the old coal shaft's hoist to the café's bin yard -> out by the back lane. Seven steps. The time lock, the dial, the breaker and the digits are this route's no longer: it goes under them (they stay on the board as other answers).
- **The Fire Drill (loud):** thermal charge on the yard gate -> pull the fire alarm (the staff file out to the street) -> jam the checkpoint -> drill the time-lock gate -> drill the vault door -> loot through the cage -> the news van out front takes a bag -> out by the alley.

Heisting for Dummies, the map item, the prep board and the route line work here as on the Grand Bank.

### The café's back, rebuilt (#823, 2026-12-06)

The owner: the café's back had stairs up and down instead of a hatch, didn't look like a kitchen and was too big. Now (greybox; `hs_cafe_back.gd`, `hs_mine.gd`; art list in `docs/ASSET_MANIFEST.md`):

- **G:** the kitchen `CAK` is 10 x 8 m (x -32..-22, z -22..-14) plus a 7 x 4 m back passage, laid out as a working kitchen: the cooking line (range, fryer, hood) on the west wall, a prep island, the sink run on the bank's wall, a fridge, the serving pass and a pinned-open swing door to the café (-27, -14). The walk-in freezer `FRZ` (3 x 4 m, x -25..-22, z -26..-22; staff only, cold blue light, a heavy door at (-24, -22)) is at the back. The kitchen's back door (-29, -26) opens on the café's bin yard `BIN` (the freed space, open air, x -32..-22, z -34..-26), which is the route's way out to the lane.
- **The hatch:** a 1.4 m steel hatch in the freezer's floor (x -24.2..-22.8, z -25.9..-24.5) under five boxes of frozen peas. The boxes are `HSCafeCrate` furniture (the shared carry and physics: pick one up, put it down, a stacked box falls when the one under it goes). `HSFreezerHatch` (a `Hatch`) offers only "Boxes on the hatch" while any loose item rests on its leaf; clear, it heaves open (a hold, a noise, `freezer_hatch_opened`). A ladder goes down to B1. No softlock: the boxes don't collide with players or NPCs (layer 64), so nothing can be wedged against a way, the hatch never closes again once open, and Play again puts the boxes back and shuts it (host-authoritative `open`, synced like every obstacle).
- **B1:** the old wine cellar `CEL` (8 x 7 m under the kitchen's back, x -30..-22, z -26..-19): racks, barrels (one toppled), broken bottles, cobwebs, one dead bulb. In its north wall a boarded-up doorway (-28, -26) hides behind a free-standing wine rack and two barrels (the same movable furniture). `HSCellarBoards` offers nothing while they stand in front; moved, it offers "Pull the boards off" (one step, a noise, `cellar_boards_pulled`). Tells: a cobweb swaying in the draught, coal dust and scrape marks on the floor in front. Behind: the forgotten coal workings `MIN` (x -29..-22, z -34..-26; timber sets, a rusted cart on a short rail, a collapsed dead-end side gallery, dim lamps (two flicker), dust, a "KEEP OUT / WORKINGS CLOSED 1931" notice), whose mouth (-25, -34) leads into the old tunnel `TUN` (on down under the vault since #830).
- **Storey 1:** the café's upper storey (`CFU`, was `CST1`) is a sealed shell: walls and a roof, no stair, no way in. Its street front keeps its dressing.

### The mine under the vault (#830, 2026-12-06)

The owner: "i was picturing the coal mine going under the vault and being able to drill up into the vault". The story: **an old coal mine, forgotten when the bank was built on top of it.** So the mine keeps its own lines, not the bank's grid; the bank's foundations cut across it (a footing you squeeze round, a pier stood square on the old rail); the chamber at the end is an old working right under the vault, with the vault's underside in its roof; and the boarded doorway in the café's cellar is where a builder walled it off. The manual's margin says it in one line ("Old mine, older than the bank. Mind your head.", translatable). Greybox; `hs_mine_breach.gd`, `hs_vault_floor.gd`, `hs_mine.gd`; art list in `docs/ASSET_MANIFEST.md`.

The plan (plan metres, unmirrored; storey floors G 0, B1 -3.7, B2 -7.4, B3 -11.1):

| Room | Code | Storey | Rect(s) (x, z, w, d) | What |
|---|---|---|---|---|
| Old coal tunnel | `TUN` | B1 | (-27, -38, 14, 4) | the crawl (1.3 m lid), x -27..-13, from the workings' mouth (-25, -34); the first incline starts in it |
| Old incline | `INC` | B2 | (-19, -38, 17, 4) | the first incline (x -18 at B1 down to -10 at B2, 3.6 m wide), a landing gallery (x -10..-8), the head of the second |
| Old drift | `DRF` | B3 | (-9, -38, 12, 4) + (-1, -34, 4, 6) | the second incline (x -8 at B2 down to 0 at B3), then the drift turns south past the bank's footing (2.05 x 2 m, at x 0.8..2.85, z -32.5..-30.5): squeeze round its west side; the builders' bolt cutters some nights (2.4, -33) |
| Under the vault | `UVL` | B3 | (-15, -32, 14, 6) | the old working under the vault (x -15..-1, z -32..-26), door from the drift at (-1, -30); the bank's pier on the old rail (-4, -27.5); the crates under the mark |

- **The chamber's roof** is the vault's underside, lowered to -8.4 (a metre of floor under the vault). The mark (a red X, `drill_target`) is at (-11, -29), right under the vault's floor at a clear spot (away from the cage, the shelves and the door). The crate platform (2.4 x 2.4 m, 0.7 m high, a 0.3 m step) stands under it: its top is 2 m under the underside.
- **The walk** from the boards to the platform measures 55.4 m along the ways-in path (18.6 m of it crouched: the crawl and the first incline under its lid), `test_the_walk_from_the_boards_to_the_crates`: through the workings to the mouth, the crawl, the two inclines (8.8 m each, 3.7 m down each), the landing between, the turn round the footing, 8 m across the chamber, up the crates. The mine needs no navmesh: no guard knows it's there.
- **Removed:** the coal store `CST` over the vault lobby, its hatch and ladder (`CoalHatchLadder`) down to the vault lobby, the TUN-CST door and its cutters spot; the guards' and crew run's references to it. Nothing in the mine joins a bank room but the hole in the vault's floor.

#### The mineshaft (#863, 2026-12-07)

The owner: "i want the coal mine to be more like a mineshaft, it should look closer to the photos provided. you can add tight squeezes or whatever you see fit down there, but make it make sense". The mine keeps its story, its route and everything a heist touches; what changed is its shape and all of its dressing. `hs_mineshaft.gd` (`HSMineshaft`) owns it: the linings (a plain collider box off every wall of a mine room, the rock drawn inside it), the solid things, the lamps and the kit's placement; `hs_mine.gd` keeps the notice and the dust. Where the table above and this one differ, this one is the game.

| Room | Code | Storey | Rect(s) (x, z, w, d) | What |
|---|---|---|---|---|
| Old coal workings (the pit bottom) | `MIN` | B1 | (-29, -34, 7, 8) + (-32, -31, 3, 2) + (-27, -38, 5, 4) | the cellar's doorway in the south wall; the old winding shaft's timber collar at (-23, -29.5) with cold daylight down it (the coal hoist runs in it, its panel on the bank's foundation concrete, which is the east wall); the haulage road from a buffer at z -27.9 north along x -25.5 and round to the east at z -36.4; a branch curving into a caved-in side gallery (west); a barrier with the KEEP OUT notice; a tub on the road, a tipped one by the shaft, two crib packs |
| Old coal tunnel (the squeeze) | `TUN` | B1 | (-22, -38, 4, 4) | a crawl (1.3 m): a roof fall fills its south side (x -21.5..-18.5), leaving 1.45 m along the buckled rail under low sets, one snapped; a blue safety lamp left burning |
| Old incline head | `HED` | B1 | (-18, -38, 8, 4) | new: the top of the first incline, its whole floor the incline's opening; a full-height shaft with A-frame sets every 2 m, rail and haulage rope down the road |
| Old incline | `INC` | B2 | (-19, -38, 19, 4) | the incline's foot, a 2 m landing (x -10..-8) with a guard rail, then the head of the trestle; from x -8 the room is the top of the stope |
| Old drift | `DRF` | B3 | as before | the stope: the second incline is a 1.8 m timber trestle (z -37.3..-35.5) down an open working two storeys high, a guard on its open side, lamp posts, the stockpile under its low end, a stall beside it; then the drift turns south past the bank's footing as before (the cutters at (2.32, -33)) |
| Under the vault | `UVL` | B3 | as before | thin rock on its walls, the stubs of sawn-off props, a crib; the pier, the crates, the mark and round 9's roof as they were |

- **Sizes:** a lined gallery is 2.6 m between the rock (4 m room, 0.15 m half-walls, 0.55 m linings) and 2.35 m under a square set's cap (2.94 m under an A-frame's ridge); the squeeze is 1.45 m wide and 1.3 m high; the trestle's deck is 1.8 m.
- **The walk** from the boards to the crates is 55.7 m, 8.2 m of it crouched (`test_the_walk_from_the_boards_to_the_crates`); it was 55.4 m with 18.6 m crouched.
- **Colliders** are the linings (`MineLining`), `HSMineshaft.SOLIDS` (tubs, cribs, the falls, the barrier, the posts by the road and the trestle, the stockpile) and the trestle's sloped guard; nothing drawn is finer than its box. The landing has no tub: it left no room to pass.
- **Light:** eleven warm lanterns on the sets (four throw shadows), the cold daylight down the winding shaft, two blue safety lamps; the fills keep the road readable.
- **Unchanged:** the Night Shift's seven steps and their ids, the tool spots, the drill job, the hole, the hoist (gold still too heavy), the guards never pathing into the mine, mirrored layouts.
- **Checked on foot:** `--scenario=hs_mine_walk` (hosted on the level) plays the freezer's hatch, the ladder, the cellar, the whole mine, the rope ladder and a bag back to the hoist with real input.

**The drill job** (`HSVaultFloor`, a `DrillWall`, id `vault_floor`): the game's own drill (DrillHeat: heat, red zone, jump-off, brace), reached only standing on the platform (`in_reach`: 1.7 m flat from the mark, feet within -0.3/+0.6 m of the platform's top; from the vault it's just floor). `WORK` 30 s of drilling (the thermal lock is 7.5). Heard upstairs (host only):

| Constant | Value | Meaning |
|---|---|---|
| `NOISE_EVERY` | 1 s | a noise on the vault's floor over the mark each second of drilling |
| `ABOVE_HUM_RADIUS` / `ABOVE_RED_RADIUS` | 10 / 22 m | its radius running cool / bucking (the red reaches the vault lobby's round; the archive's round, a floor up, hears it run) |
| `LISTEN_RADIUS`, `LISTEN_DY` | 22 m, 4.5 m | a guard on duty this near on the flat, on the vault level or the floor above, feeds the rumble |
| `RUMBLE_HUM` / `RUMBLE_RED` / `RUMBLE_COOL` | 1/60, 1/8, 1/90 per s | the rumble rises drilling cool / in the red with a listener, falls at rest |
| `RUMBLE_WARN` | 0.5 | the drill's prompt warns "they can hear it upstairs" |

Full rumble while somebody drills: the alarm ("A guard heard drilling under the vault floor"). A careful driller (short bursts, a brace) finishes at about 0.4-0.5 even with a guard on the round above; holding it through its bucking doesn't.

**The breach:** through, the plug's collision goes and its box hides: a real 1.6 x 1.6 m hole in the vault's floor (`HSLinks.holes_on(-2)` cuts the floor slab and the underside round it from the start; the plug fills it until then). The broken rim (`breach_rim`) shows round it on the vault's floor, rubble (`breach_rubble`) on the crates and the floor below, and the rope ladder (`rope_ladder`, a `Ladder` live only once through) hangs from the rim to the crates. All from the plug's synced `open` (`rumble` is synced too), so clients and late joiners see the same; Play again shuts it (Obstacle.reset) and zeroes the rumble. No softlock: the hole never closes in a heist; from the vault anybody can drop down it (3 m onto the crates) or climb the ladder; from the chamber the ladder goes up and the mine goes back to the cellar and the freezer's ladder.

**Loot out:** nobody climbs with full hands, so bags are dropped (or thrown) down the hole and land on the crates (the drop finds the floor below through the opening). Carried back up the inclines and the crawl (crouching with a bag is fine) to the workings, where the old coal shaft (`CoalHoist`, a non-physical `LootLift` like the dumbwaiter, one bag at a time, 8 s a storey) lifts them to the café's bin yard. Gold is too heavy for it ("A gold bar is too heavy for the coal hoist"): gold goes out through the bank or stays. Then out the bin yard's lane to the van.

**What the route skips and still needs:** it goes under the checkpoint (2), the time lock (3) and the vault door (4), and takes no keyholder, code, window or digit. It still needs: the freezer's boxes and hatch, the cellar's boards, the van's drill carried down, 30 s of careful drilling under a guard's round, bolt cutters for the cage (the drift's some nights, else the van's), and every bag carried back up the mine one at a time. The Customer and the Fire Drill are unchanged.

### Layout pass 2 (#847, 2026-12-06)

- **The hall has an axis.** The tellers' counter stands at z -14, under the mezzanine's edge: the atrium (`ATR`) stops at the counter's wall, so nothing hangs over the queue, and the walk from the front door (x -5) to the tellers' gate (x -3) is open floor. The grand stair runs along the west side, its foot at (-8, -8), and lands on the mezzanine through a notch in its railing at (-19, -8); it is 3.5 m off the counter's front and 2.4 m off the door's axis. A closed stone base fills its underside and six columns carry the walks' corners (`HSHall.COLUMNS`). Every main path in the hall is at least 3 m clear (`test_high_street_layout_pass2.gd`).
- **Thresholds at the back and upstairs** (`HSDoors`, all `GBDoor`s: they push open from inside and swing open for guards and staff on their rounds, `HSPopulation.staff_doors()`):

| Door | Between | From outside |
|---|---|---|
| the dock door | the yard, the staff stair | force only (loud) |
| the alley gate | the alley, the yard | lockpicks; force |
| the office door | the mezzanine, the office corridor | the staff badge; lockpicks |
| the lounge door | the mezzanine, the executive lounge | the staff badge; lockpicks |
| the security room's door | the office corridor, the security room | the staff badge; lockpicks |
| the deposit hall's staff door | the deposit hall, the service corridor | the staff badge; lockpicks; the clerk, for a booked viewing |

  Unmasked, a customer may push a bar or use the badge at them and nothing else (The Customer's errands). The fire alarm props the upstairs and deposit doors open with the staff side's.
- **The ways in, truthfully:** the dock ("up the alley and force the loading dock's door") and the yard gate ("then force the loading dock's door") are loud; the roof stays quiet (the alley gate picks quietly); the deposit way passes the staff door with the clerk.
- **The security room is shut off from the light-well** by a wall (`HSShell.WALLED_VOIDS`); its only way in is its door on the office corridor.
- **The Founder's Statue** is the bank's (`--one-more-thing` loads the bank on layout 0), so High Street has no place for it.
- **Left for a later pass:** the light-well's face of the security room's wall is plain greybox.

### 4.3 The idle and sparse rooms (#855)

The ten rooms the props pass called sparse (MTG, CAF, LOA, BOI, PLT, LOK, CSH, MGR, CNT1, REC) are furnished by hand (`HSRoomLayouts`, `scripts/levels/high_street/hs_room_layouts.gd`) instead of by the dressing's grid, which put its islands in a room's middle, dropped them wherever a round or a customer's wander crossed, and borrowed Grand Bank lists that did not fit (coin sacks in the records, a mail cage in the lockers). Every room keeps its role (`HSRoomRoles`); only the boiler room shrinks.

| Room | Size | Furnished as |
|---|---|---|
| CAF café | 10 x 14 | the counter on the west wall with the barista behind it, back counter and fridge, seven café tables (four down the east wall, clear of its pilaster, one by the window, two in the middle east of the door-to-kitchen walk), a fern in the corner; the staff rota on the window table |
| LOA loans | 10 x 18 | three loan desks with a customer's chair each on the north wall (either side of its pilaster), two waiting sofas and tables on the west wall, the brochures' plinth by the hall door, files, a back-office desk and a copier on the east wall (clear of its east door), ferns in the south corners, a notice board; the south strip is the deposit way in, the middle east the deposit stair |
| BOI boiler room | **11 x 16** (was 15 x 16) | two boilers either side of the cutters' spot, a pump, racks, a switchboard and the generator under a pipe run, the workbench, tool chest, pallets and stepladder on the south wall, crates, drums and the deliveries' parcel cage on the west, a notice board |
| PLT plant room | 5 x 8 | two pumps, the generator, a tool chest by the breaker, a drum |
| MTG meeting room | 6 x 12 | a 3.2 m board table (two meeting tables) with eight chairs, credenza and copier on the north wall (the minutes' drawer between them some nights), sideboard, cooler, coat stand, a notice board |
| LOK staff lockers | 8 x 12 | lockers down both walls with a bench before each run, the aisle (the back door's way in) clear, a gap at the badge hook |
| CSH cash office | 8 x 12 | three desks, the counting table and its trolley, the cash cage, a safe box and the coin sacks either side of the safe book, two filing cabinets, a notice board |
| MGR manager's office | 10 x 12 | his desk across the north end with the writing table (the first number) beside it, drinks cabinet and files behind, bookcases and a writing desk on the west wall, a lounge corner, lamp, globe, a fern and a plant, a notice board |
| CNT1 staff canteen | 5 x 12 | three tables with benches on the west wall, the serving counter and two vending machines on the east, the kitchenette and the notice board's drawer on the north wall |
| REC records | 10 x 12 | twelve record shelves down both walls (a filing cabinet in the middle of each, under the room's name plate), filing rows either side of the card index (the third number) on the north wall, a reading table and map drawers either side of the aisle, a notice board by the door |

The route's things moved to walls where they stood mid-floor: the card index, the meeting room's minutes and the canteen's drawer to their rooms' north walls (`HSLayers`); the staff rota from a box on the café floor onto a table (`HSRouteProps.STAFF_ROTA`). The offices' guard looks into the meeting room and the canteen from inside the door instead of walking to the back wall, the barista works behind her counter.

The rules a layout is held to are code (`HSRoomLayouts.problems`, `test_high_street_room_layouts`): inside the walls; no two pieces crossing; each door's square and each stair's keep-clear clear; 1.2 m off every way in; 0.6 m off every person's spot and 0.3 m off every walk inside the room; standing room at each route's thing; every piece against a wall, within 1.5 m of another or a route's thing, or a table group; at least 7 pieces per 100 m2 and 8 % of the floor. The room's wall pieces (posters, switch boxes) slide along their wall to where its tall pieces leave it bare, and its notice board is placed with the layout. Elsewhere the dressing's corner pieces (a fern, a lamp, a bust) now stand in a room's real corner, against both walls, where they stood 1.4 m out on the grid's inset corner (`HSDressing._fit_corner`, the inset corner when no real one is free).

## 5. Art: up to the Grand Bank's standard, its own look

Reused as is: the Grand Bank's surface materials and textures (GBSurfaces), the furniture and polish kits, WorldSign signage (no floating text, #574), the toon NPC bodies, lighting rig and the bank-night system. Unique: the Branch Office's green-and-brass palette carried through (not the Grand Bank's cream stone), a **double-height hall with a glass atrium roof** you see from the street, the café's red awning and the yard's corrugated loading dock; dressing density matched to the Grand Bank per room (the polish pass's counts are the bar). Placeholder art needs go in `docs/ASSET_MANIFEST.md`; nothing generated here.

## 6. Architecture

- `scripts/levels/high_street/`: `high_street_level.gd` (extends `Level`), a room table like `GrandBankRooms` but its own (`hs_rooms.gd`), shell, links, layers, population, dressing; `Levels.ALL` gets `high_street` (behind `--all-levels` until it's done, then on the launch board between the two).
- **The route framework off the Grand Bank:** the route board, the tracker, the prep board, the manual and the map item ask a level interface (`vault_routes()`, room roles, answers per layer, room plan for the map) instead of `GrandBankLevel`/`GBRoomRoles` directly. The Grand Bank keeps its behaviour exactly; its tests prove it.
- Districts only if the frame budget needs them (a level this size may not); if used, they hide by visibility range (#584).

## 7. Stages (each its own issue; screenshots to the owner before each push)

1. **Greybox:** the shell, every room and door, every stair and way in; the navmesh; walkable on seeds 0 and 1; screenshots.
2. **The vault layers and the loot**, with their answers; `--dev-route-run` proves every way in.
3. **Route framework off the Grand Bank** (refactor, no behaviour change there), then the three routes, the board, the tracker, the manual, the map item and the prep board on this level; `--dev-vault-route-run` 3/3.
4. **Population:** guards, staff, customers, cameras; patrols that cover the routes.
5. **Art pass:** materials, dressing, lighting, signage, the atrium roof, the street front; screenshot set.
6. **Tuning and the board:** run length 9-10 min (bot runs), payouts between the two banks, bank nights, on the launch board.

## 8. Acceptance

- A run takes 9-10 minutes for a crew of 3 bots on Normal, on seeds 0, 1, 2 and 7, read as the average over the three routes. The routes stay distinct (owner's decision, #621, `docs/DECISIONS.md` 2026-12-06): The Customer quick, The Night Shift slow, The Fire Drill in between.
- `--dev-vault-route-run` prints `done: 3/3` on those seeds; every layer has two answers on seeds 0-19.
- The vault stair is visible from the hall; every storey has a sign at every stair; a new player reaches the vault lobby with the map item in under 3 minutes (playtest).
- Host frame cost with four players under the Grand Bank's; no floating text; `extract.py --check` passes.
- The Branch Office (`bank`) is unchanged: every scripted run on it still passes.
