# The Grand Bank (2026-12-01)

> Design spec only: no gameplay code. Builds on `2026-11-29-big-maps-design.md` (the framework and "Revision 2: multi-storey").

## Intent

The owner, 2026-12-01:

> "let's make the bank map probably a good 20x bigger and more intricate, levels should take about 15 minutes and the vault should be deep within, spare no detail on this build it's crucial"

The game's direction is goofy co-op for friends: quick decisions, questionable bets, friends egging each other on, consequences everyone can see, physical slapstick, and failure that is funny and cheap. Launch is the bank only, so this map is the game.

**What this spec decides:**

- A new target, **The Prosperous & Unassailable Bank: Head Office** (renamed in stage 3: "First National Bank" is the name of real banks) (level id `grand_bank`): one city block, five indoor storeys plus terraces and a roof, 14 districts, about 85 rooms.
- **About 10,500 m² of indoor floor** (7.4 times today's bank), not a literal 20 times. Section 2 says why, with numbers.
- The vault is on the lowest storey, under the middle of the block, behind **six security layers**. Each layer has a tool answer, a social answer and a physical answer.
- **12 ways in** across 5 storeys, 20 vertical links, 12 placed set pieces.
- A run is paced by a **bank-day clock** that everyone can read on the walls, not only by the police timer.
- It is built in six mergeable stages. The existing bank (`bank`) is not touched until the last one.

**What I measured and what I didn't:** today's sizes come from reading the rectangles in `scripts/levels/bank_level.gd`, not from a running game. The `tools-personality` and `blooper-reel` branches had no commits I could read (their work is uncommitted in other worktrees), so this spec designs for them from their one-line descriptions. Stage 2 and stage 4 must re-check against the real code.

## Anti-goals (a failure even if it "works")

- **Empty square metres.** A room with nothing to decide, nothing to knock over and nobody in it gets cut.
- **A maze.** A new player must be able to say where they are and which way the street is, from any room, in five seconds.
- **Spread-out friends.** If the crew can't see or hear each other's disasters, the map has failed the direction. The atrium and the pipes exist so that they can.
- **All or nothing.** A 15-minute run that pays nothing for one mistake at minute 14 is exhausting, not funny.
- **Real-world method.** Every lock, clock and gate here is a game abstraction (meters, holds, prompts). No real procedures.

---

## 1. The experience

A 15-minute run for 3 friends on Normal. The bank's clocks start at **4:45**; the bank closes at **5:00** (minute 12).

| Clock | Beat | What happens | Where the laughs and bets come from |
|---|---|---|---|
| 0:00–2:00 | **Casing** | Unmasked, as customers. One reads the hall from the mezzanine. One books a visit to the safe-deposit hall downstairs (the only public way to the lower floors). One buys a coffee and looks at the alley. They find tonight's event, where the day's cash is, and when the time lock next opens (it's on every clock). | Trespass warnings in STAFF ONLY corridors. The metal detector beeps at whoever kept a tool. Someone thumps the ATM. |
| 2:00–4:30 | **The way in** | Masks on. The crew splits: one goes for the security wing upstairs (cameras, tapes, the one false-alarm call-off), the others pick a way through the staff line. | The revolving door. The floor polisher. Somebody takes the laundry chute "to save time" and lands two storeys under their friends. |
| 4:30–8:00 | **The deep push** | The day gate on the lower ground floor, the vault stair, the time-lock gate, the man-trap. Each is a small co-op problem with a visible countdown. | Waiting for the time-lock window against cranking the master clock in front of the whole hall. The man-trap takes one person at a time, and someone is always on the wrong side. |
| 8:00–10:00 | **The vault** | The lock (it differs by seed), then the two-person wheel. Inside: cash pallets and a bullion cage. | The door shoves whoever stood in its arc. "We came for six bars, the cart holds six, there are eight." |
| 10:00–14:00 | **The long way out** | Bags up the hoist, down the chute, along the mail conveyor, out of windows to a friend below. The gold cart can't climb stairs, so it goes the long way: hoist, car bay, 60 m of open street. The van can do a **banking run** (section 4). | Loot arriving in the wrong room by tube. A cart rolling away. The van gone when the alarm goes. Closing time at 12:00 changes the doors and the guards. |
| 14:00–15:00 | **One more thing** | The score is made. The Founder's Statue is 12 m from the van. The chandelier is right there. The time lock seals at 5:04. | All of it. |

**Where "one more thing" comes from.** The map is laid out so the exit always passes one more temptation, and each has a visible price:

- the statue by the front door (PR #331), worth three bags, 3 m wide, in front of a revolving door;
- the deposit boxes (each one more is 4 s and a roll of the dice);
- the last two gold bars that don't fit the cart;
- the time-lock window closing with someone still inside;
- the president's safe when the clock says 4:58;
- sending the van away to bank the haul, with friends still inside.

**Solo.** One player gets fewer guards and a lower score line (section 4). Every two-person device has a slower, louder one-person way. The job alone (one of six, section 7) is an 8-minute solo run that never needs the vault. The vault solo is possible and is meant to be a boast.

---

## 2. Scale, honestly

### Today (from `bank_level.gd`)

| Thing | Size |
|---|---|
| Bank building footprint | x −15..15, z −22..0: 30 × 22 m = **660 m²** |
| Whole site (bank, cafe, alley, back lane) | x −27..21, z −26..0: 48 × 26 m = **1,248 m²** |
| Indoor floor: ground 660 + basement 252 + executive floor 506 (660 less the 144 m² atrium and two small holes) | **1,418 m²** |
| Plus the walkable roof 660, the cafe 264, the alley and lane 276 | **about 2,620 m² walkable in all** |
| Rooms | 12 |
| Shortest path, van to the middle of the vault (the `inside` approach) | **29 m**: 6 s at a walk |
| Locks between the street and the loot on that path | 1 (the vault door) |
| NPCs | at most 12: one per 118 m² of indoor floor |
| A run | about 5 minutes (`GAME_DESIGN.md`) |

The vault is six seconds from the van. That, more than the area, is what the owner is reacting to.

### Why not a literal 20 times

Twenty times the indoor floor is about **28,400 m²**. Four things break:

1. **Time.** The run grows 3 times (5 to 15 minutes), not 20. A crew of three moves for about 40 % of a run at a mixed 3.3 m/s (crouch 2.2, carry 3.4, walk 4.5, sprint 7.0): about 1,200 m each, 3,600 m together. Sweeping a 4 m wide strip, and allowing that half of it is the same corridor twice, a crew *experiences* about 7,000 m² in a run. A 28,400 m² map would be three-quarters unseen every time, and all of it would still have to be built, dressed and proven.
2. **Life.** The NPC budget is about 30 (section 6). At 28,400 m² that is one NPC per 950 m², eight times emptier than today. Stealth against nobody is walking.
3. **Friends.** Proximity voice and line of sight are the game. On a block 134 × 98 m per floor, the crew can't hear each other's disasters.
4. **Cost.** Today's maps are about 1,300 lines of level and architecture script per 3,000 m². Nodes, draw calls and the navmesh bake scale with area (section 8).

### The recommendation

**About 10,500 m² of indoor floor on a 56 × 48 m block, five indoor storeys, plus about 3,500 m² of terraces, roof and lanes.**

| Measure | Today | Grand Bank | Factor |
|---|---|---|---|
| Indoor floor | 1,418 m² | **10,500 m²** | 7.4× |
| All walkable | 2,620 m² | 14,000 m² | 5.3× |
| Building footprint | 660 m² | 2,688 m² | 4.1× |
| Indoor storeys | 3 | 5 (plus terraces and roof) | |
| Rooms | 12 | about 85 | 7× |
| Shortest path, van to vault | 29 m | **135 m** (other routes 160–240 m) | 4.6× |
| Security layers on that path | 1 | 6, with 3 answers each | |
| Ways in | 7 | 12 | |
| Links between storeys | 6 | 20 | 3.3× |
| Loot on the map | $36,750 | about $156,000 | 4.2× |
| Run length | about 5 min | about 15 min | 3× |

**Why this size:**

- **It fits the walking.** A crew sees about two-thirds of the map in a run, so there is always a wing you didn't use, and the 20th run has somewhere new to go, without most of the build going unseen.
- **It fits the vault.** 135 m with six layers is 4 to 6.5 minutes from masks on to the vault open. A bag round trip, vault to van and back, is about 70 s (135 m at 3.4 m/s out, 4.5 m/s back). With 18 heavy pieces in the vault that is 20 crew-minutes of carrying by hand: which is exactly why the hoist, the chutes, the cart and the banking run exist.
- **It fits the population.** 29 NPCs on 10,500 m² is one per 360 m², close to the existing big maps (they cap at 12 NPCs on ground planes of 76 × 65 m and up; I did not measure their indoor floor). This is the upper limit: I would not go bigger without more NPCs, and the NPC budget is the hard constraint.
- **It keeps friends in earshot.** No two points on a floor are more than 75 m apart, and the atrium joins three storeys by sight and sound.

**"Feels 20 times bigger" comes from depth and decisions, not floor.** One lock with two answers becomes six layers with three answers each, 12 ways in, 12 set pieces, three stashes and a van bet. That is where the factor of 20 is, and it is the part players feel.

**If playtests say it's too small:** the block has a free side. An annex across the east lane (a parking structure or the bank's old wing, about 1,500 m²) can be added as a 15th district without redesign. Decide that after stage 3, from timed runs, not now.

---

## 3. The layout

> **Addendum (#373): the silhouette.** The block above ground stops being a 56 × 48 m box: an angled north-east side with a loading notch, a rounded colonnaded south-west corner, a domed entrance pavilion, two courts and a yard, a rotunda under a great dome, and a playable roofscape. B1 and B2 don't change. Where they disagree, [`2026-12-01-grand-bank-silhouette.md`](2026-12-01-grand-bank-silhouette.md) replaces this section's plans for G, 1, 2 and the roof, and section 2's area figures. It is built in stage 2b, after stage 2.

### Conventions

- North is −z. The street, the van and the green zone are south (+z), as on every map. The van zone stays at x −2.5..2.5, z 4..7.6.
- **The block:** x −28..28, z −48..0. Outdoors round it: the **west alley** x −34..−28, the **east lane** x 28..36 (wide enough for an armoured car), the **back lane** z −54..−48.
- `ground()`: `AABB(Vector3(-52, -0.5, -66), Vector3(104, 0.5, 86))`.
- **Storeys** (`Storey.y(k)`, 3.7 m apart): **B2** k −2 (y −7.4), **B1** k −1 (y −3.7), **G** k 0, **1** k 1 (y 3.7), **2** k 2 (y 7.4), **roof** k 3 (y 11.1).
- **The grid.** Every room is a union of 4 × 4 m cells. In the plans below each cell is one 3-letter code; a row is labelled with its **north edge** (row `-48` is z −48..−44); columns start at x −28. `###` is solid. `.` is open air (the atrium). Features smaller than a cell are in the tables.
- **Metrics every placement must respect** (from `player.gd`, `guard.gd`, `security_camera.gd`, `level.gd`):
  - Doors are at least 1.8 m wide (a guard's navmesh agent needs 1.7 m). Double doors 2.4 m. Corridors 4 m.
  - Stairs at most 38° (`MAX_STAIRS_DEG`). Every stair here is 32° or less.
  - Vents 1.1 × 1.05 m: players crouch (1.0 m), guards (1.75 m agent) can't enter.
  - Railings and parapets 1.25 m (`EDGE_H`): a running jump clears 1.0 m.
  - A one-storey drop (3.7 m) is safe. No drop in this map is more than one storey except the chute, which ends in a laundry cart.
  - Guards see 11 m in an 80° cone, track at 18 m; cameras 13 m in a 52° cone sweeping ±40°; civilians 9 m.
  - **Cover rule:** no straight corridor runs more than 10 m without an alcove, a pillar or a door, so a guard's 11 m view never owns a whole corridor.
  - **Bolt-hole rule:** from any point on a main route, something a chasing guard can't follow (a vent, a drop, a chute) is within 25 m: 3.6 s at a sprint, against a guard's 5.4 m/s chase.
  - The statue is 3 m wide and passes a 2.1 m door sideways. The cart is 1.0 m wide and never takes stairs (like `HandTruck`).

### The districts

| # | District | Storey | Identity | Colour band on the walls |
|---|---|---|---|---|
| D1 | Street and portico | G | Columns, steps, the revolving door, the van | stone |
| D2 | Grand hall and atrium | G, 1, 2 | Marble, the teller line, the statue, the chandelier, the tube pipes | cream and brass |
| D3 | West public | G | The tenant cafe, the ATM lobby, the loans hall | warm wood |
| D4 | Staff west | G | Mail room, canteen and kitchen | green |
| D5 | Core | all | Two stairwells, the dead lift shaft, the cash office, lockers | grey |
| D6 | East ground | G | Safe-deposit reception, the staff entrance, the armoured-car bay, the loading dock | blue |
| D7 | Trading floor | 1 | Desks, tickers, the Tube Exchange, a wing under renovation | orange |
| D8 | Security wing | 1 | The control room, the armoury, the guards' break room, the Clink | red |
| D9 | Executive floor | 2 | Boardroom, the president's office, dining, the bridge | plum and gold |
| D10 | Roof and terraces | 2, roof | Skylights, the helipad, the dome, the sign | zinc |
| D11 | Lower ground | B1 | Archives, the safe-deposit hall, the counting room, the day gate | yellow |
| D12 | Vault level | B2 | Lower lobby, time-lock gate, man-trap, rotunda, the vault | steel |
| D13 | Plant and tunnel | B2 | Boilers, pumps, the old bullion tunnel | rust |
| D14 | Lanes | G | Alley, east lane, back lane, scaffolding, the fire escape | brick |

**Wayfinding:** the colour bands; a storey number on every stair door; a "you are here" directory board by each stair (it doubles as casing intel); the atrium, visible from every public floor; and the rule that the street is always south.

### Ground floor (G, y 0): 2,688 m²

```
  x:     -28 -24 -20 -16 -12  -8  -4   0   4   8  12  16  20  24  28
 z -54   . . . . . . . . . . back lane (D14) . . . . . . . . . . . .
 z -48 a |CAN CAN CAN WCO RIS LOK LOK LOK LOK STO ECO DOK DOK DOK| e e
 z -44 a |CAN CAN CAN WCO STA LOK LOK LOK LOK STB ECO DOK DOK DOK| e e
 z -40 a |CAN CAN CAN WCO STA JAN LFT NPS WC  STB ECO BAY BAY BAY| e e
 z -36 a |MAI MAI MAI WCO STA COR COR COR COR STB ECO BAY BAY BAY= e e
 z -32 a =MAI MAI MAI WCO CSH CSH CSH CSH CSH CSH ECO BAY BAY BAY= e e
 z -28 a |MAI MAI MAI WCO CSH CSH CSH CSH CSH CSH ECO BAY BAY BAY| e e
 z -24 a |LOA LOA LOA LOA TLR TLR TLR TLR TLR TLR SEC SEC SEC SEC| e e
 z -20 a |LOA LOA LOA LOA HAL HAL HAL HAL HAL HAL SEC SEC SEC SEC= e e
 z -16 a |LOA LOA LOA LOA HAL HAL HAL HAL HAL HAL SEC SEC SEC SEC| e e
 z -12 a |CAF CAF CAF ATM HAL HAL HAL HAL HAL HAL SDR SDR SDR SDR| e e
 z  -8 a |CAF CAF CAF ATM HAL HAL HAL HAL HAL HAL SDR SDR SDR SDR| e e
 z  -4 a |CAF CAF CAF ATM HAL HAL HAL (S) HAL HAL SDR SDR SDR SDR| e e
 z   0   +--door-----door-----door-(O)-door--------door---------+
            [subway kiosk]      portico  [VAN]              street (D1)
```
`a` west alley, `e` east lane, `=` an outside door, `(O)` the revolving door, `(S)` the statue.

| Code | Room | Rect (x, z) | m² | Access | What's in it |
|---|---|---|---|---|---|
| HAL | Grand hall | −12..12, −20..0 | 480 | public | Triple-height atrium over x −8..8, z −20..−4. The Founder's Statue on its plinth at (0, −5). Two grand stairs. Writing desks, queue ropes, pillars at (±10, −8) and (±10, −16). A pay phone on the east wall |
| TLR | Teller aisle | −12..12, −24..−20 | 96 | staff | Behind the counter and brass grille (counter at z −19.5, x −10..10). Six drawers. A tube station. The hostage area |
| CAF | Penny's Cafe (tenant) | −28..−16, −12..0 | 144 | public | Counter, tables. A stockroom in its north-west corner (x −28..−24, z −12..−8) with a trapdoor to the cellar |
| ATM | ATM lobby | −16..−12, −12..0 | 48 | public | Two cash machines, its own street door |
| LOA | Loans hall | −28..−12, −24..−12 | 192 | public | Open desks, a loan officer, potted plants, a water cooler |
| MAI | Mail room | −28..−16, −36..−24 | 144 | staff | The conveyor, the mail chute's foot, a tube station, parcel shelves |
| CAN | Canteen and kitchen | −28..−16, −48..−36 | 144 | staff | Tables; the kitchen is the north 4 m. The dumbwaiter at (−19, −43). A pay phone |
| WCO | West corridor | −16..−12, −48..−24 | 96 | staff | Alcoves at z −30 and z −42 |
| CSH | Cash office | −12..12, −32..−24 | 192 | staff, keyed | Counting desks, the day's cash (by seed), the tube terminal |
| STA | Stair A | −12..−8, −44..−32 | 48 | staff | B2 to the roof. Landing at the south end (z −36..−32), two flights north of it |
| STB | Stair B | 8..12, −44..−32 | 48 | staff | B1 to storey 2 |
| COR | Core corridor | −8..8, −36..−32 | 64 | staff | Joins both stair landings |
| JAN | Janitor's closet | −8..−4, −40..−36 | 16 | staff | The floor polisher's home. A vent to the cash office. The laundry chute passes through it, boxed in |
| LFT | Dead lift shaft | −4..0, −40..−36 | 16 | — | "OUT OF ORDER". A ladder, B1 to the roof |
| NPS | North passage | 0..4, −40..−36 | 16 | staff | The corridor to the lockers |
| WC | Toilets | 4..8, −40..−36 | 16 | staff | |
| LOK | Staff lockers | −8..8, −48..−40 | 128 | staff | Lockers (two hold key cards), benches, the staff door to the back lane |
| RIS, STO | Riser, cleaning store | −12..−8 and 8..12, −48..−44 | 32 | — | The riser is solid; the store is a hiding place |
| SDR | Safe-deposit reception | 12..28, −12..0 | 192 | public | A desk, a clerk, the marble stair down to B1, its own street door |
| SEC | Security lobby | 12..28, −24..−12 | 192 | staff | The staff entrance from the east lane, a guard desk, the metal detector arch, an alarm box |
| ECO | East corridor | 12..16, −48..−24 | 96 | staff | Alcoves at z −30 and z −42 |
| BAY | Armoured-car bay | 16..28, −40..−24 | 192 | staff | A parked armoured truck, a cash cage, the **cash hoist** at x 16..18, z −40..−38, the roller door |
| DOK | Loading dock | 16..28, −48..−40 | 96 | staff | Pallets, a parked hand cart, the dock door, a dumpster outside (a stash) |

**Key doors and openings (centre x, z):**

| Door | At | Width | Kind |
|---|---|---|---|
| Revolving door | (0, 0) | 3.2 m drum | public; a set piece |
| Hall side doors | (±6.5, 0) | 2.1 m | public; locked at closing time |
| Cafe, ATM lobby and reception street doors | (−22, 0), (−14, 0), (20, 0) | 1.8 m | public |
| Hall to ATM lobby, to loans, to reception | (−12, −6), (−12, −16), (12, −6) | 3 m arches | open |
| Hall to security lobby | (12, −16) | 1.8 m | STAFF ONLY: lockpicks, a key card, or force |
| Teller aisle gates | (±11, −20) | 1.2 m flap in the counter | a hold; vaultable (a jump clears the 1.0 m counter) |
| Teller aisle to cash office | (±10, −24) | 1.8 m | keyed (the head teller is the keyholder) |
| Cash office to the corridors and the core | (−12, −28), (12, −28), (0, −32) | 1.8 m | keyed; the core door is a key card |
| Mail door (alley) | (−28, −30) | 1.8 m | lockpicks or force |
| Conveyor hatch (alley) | (−28, −34) | 1.1 × 0.9 m flap | one way out, crouched |
| Kitchen door (back lane) | (−22, −48) | 1.8 m | propped open on some seeds |
| Staff door (back lane, into the lockers) | (0, −48) | 1.8 m | key card |
| Staff entrance (east lane) | (28, −18) | 1.8 m | key card; the metal detector is 3 m inside |
| Roller door (east lane) | (28, −32) | 8 m | thermal charge, drill, or the chain wheel inside (6 s, loud) |
| Dock door (back lane) | (22, −48) | 4 m | chained: bolt cutters or force |
| Reception to security lobby | (26, −12) | 1.8 m | staff, keyed |
| Corridor doors: WCO–MAI, WCO–CAN, WCO–STA, STA–COR, COR–STB, STB–ECO, ECO–BAY, ECO–DOK, SEC–ECO, BAY–DOK | (−16, −30), (−16, −42), (−12, −34), (−8, −34), (8, −34), (12, −34), (16, −28), (16, −44), (14, −24), (24, −40) | 1.8 m (bay doors 2.4 m) | swing doors, unlocked |

**The grand stairs:** two flights along the atrium's edges, from (±6.9, 0, −12) up to (±6.9, 3.7, −4), 2.2 m wide, 8 m run (25°). You walk in, pass the statue, and climb back towards the front: the landing looks down on the door.

### First floor (1, y 3.7): 2,400 m² walkable

```
  x:     -28 -24 -20 -16 -12  -8  -4   0   4   8  12  16  20  24  28
 z -48   |REN REN REN WCO RIS SRV SRV SRV SRV STO ECO CLK CLK CLK|
 z -44   |REN REN REN WCO STA SRV SRV SRV SRV STB ECO CLK CLK CLK|
 z -40   |REN REN REN WCO STA JAN LFT NPS WC  STB ECO GBR GBR GBR|
 z -36   |TUB TUB TUB WCO STA COR COR COR COR STB ECO GBR GBR GBR|
 z -32   |TUB TUB TUB WCO MGR MGR MGR BRK BRK BRK ECO ARM ARM ARM|
 z -28   |TUB TUB TUB WCO MGR MGR MGR BRK BRK BRK ECO ARM ARM ARM|
 z -24   |TRD TRD TRD TRD MEZ MEZ MEZ MEZ MEZ MEZ ECO CTL CTL CTL|
 z -20   |TRD TRD TRD TRD MEZ  .   .   .   .  MEZ ECO CTL CTL CTL=
 z -16   |TRD TRD TRD TRD MEZ  .   .   .   .  MEZ ECO CTL CTL CTL|
 z -12   |TRD TRD TRD TRD MEZ  .   .   .   .  MEZ PVT PVT PVT PVT|
 z  -8   |TRD TRD TRD TRD MEZ  .   .   .   .  MEZ PVT PVT PVT PVT|
 z  -4   |TRD TRD TRD TRD MEZ MEZ MEZ MEZ MEZ MEZ PVT PVT PVT PVT|
```

| Code | Room | Rect (x, z) | m² | Access | What's in it |
|---|---|---|---|---|---|
| MEZ | Mezzanine gallery | −12..12, −24..0 less the void −8..8, −20..−4 | 320 | public | Railed (1.25 m) round the atrium. Benches. The **master clock** on the north wall at (−4, −23.85). The gallery stair up at x 1..7 along the north wall, behind a velvet rope |
| TRD | Trading floor | −28..−12, −24..0 | 384 | staff | 12 desks in rows, ticker boards, phones, bearer bonds in three desk trays, windows over the west alley, a skylight above (−24, −12), a tube station, the mail chute's mouth |
| TUB | Tube Exchange and telephone room | −28..−16, −36..−24 | 144 | staff | The tube system's switch dial; the telephone frame (cut it and every phone in the bank is dead) |
| REN | Wing under renovation | −28..−16, −48..−36 | 144 | staff | By seed (section 7). Plastic sheets, ladders, paint cans to kick over, no camera; a hole in the floor into the canteen |
| MGR | Branch manager's office | −12..0, −32..−24 | 96 | staff | The manager (the day gate's keyholder), his desk, a window onto the mezzanine |
| BRK | Staff break room | 0..12, −32..−24 | 96 | staff | Sofas, a kettle, a vending machine to tip over |
| SRV | Server room | −8..8, −48..−40 | 128 | key card | Racks, the time-lock controller, the tape job item |
| PVT | Private banking lounge | 12..28, −12..0 | 192 | public by appointment | Armchairs, a drinks trolley; the president's private stair comes down into its north-east corner |
| CTL | Security control room | 16..28, −24..−12 | 144 | key card | The monitor wall, the camera panel, the tapes, the alarm call-off desk. A skylight above (24, −18). A window onto the fire escape |
| ARM | Armoury and key cabinet | 16..28, −32..−24 | 96 | key card | Taser lockers, the key cabinet (the vault's second key on some seeds) |
| GBR | Guards' break room | 16..28, −40..−32 | 96 | staff | Where guards go at shift change. A dartboard, mugs to throw |
| CLK | The Clink | 16..28, −48..−40 | 96 | staff | A holding cell (x 22..28) and an evidence shelf (confiscated tools end up here) |
| ECO | East corridor | 12..16, −48..−12 | 144 | key card at z −12 | The security wing's spine |
| WCO, STA, STB, COR, JAN, NPS, WC, LFT | as on the ground floor | | 320 | staff | JAN here holds a laundry chute hatch. The shaft's lift doors can be pried open from inside |

**Key doors:** mezzanine to trading floor (−12, −12), key card or lockpicks; mezzanine to manager's office (−6, −24), keyed; mezzanine to break room (6, −24), staff; mezzanine to private banking (12, −6), a rope and a receptionist; mezzanine to the security wing (12, −14), a key card; fire escape door (28, −18), opens from inside only; trading floor to Tube Exchange (−22, −24); WCO doors as below.

### Executive floor (2, y 7.4): 1,520 m² indoors, 928 m² of terraces

```
  x:     -28 -24 -20 -16 -12  -8  -4   0   4   8  12  16  20  24  28
 z -48   |ter ter ter ter ter ter ter ter ter ter ter ter ter ter|
 z -44   |ter ter DIN DIN STA CMP CMP CMP CMP STB VPO VPO ter ter|
 z -40   |ter ter DIN DIN STA EXW LFT CLO CLO STB VPO VPO ter ter|
 z -36   |ter ter DIN DIN STA COR COR COR COR STB VPO VPO ter ter|
 z -32   |ter ter DIN DIN PAN LNG LNG LNG LNG TRO VPO VPO ter ter|
 z -28   |ter ter DIN DIN PAN LNG LNG LNG LNG TRO VPO VPO ter ter|
 z -24   |ter ter BRD BRD GAL GAL GAL GAL GAL GAL PRS PRS ter ter|
 z -20   |ter ter BRD BRD GAL  .   .   .   .  GAL PRS PRS ter ter|
 z -16   |ter ter BRD BRD GAL  .   .   .   .  GAL PRS PRS ter ter|
 z -12   |ter ter BRD BRD GAL BRG BRG BRG BRG GAL PRS PRS ter ter|
 z  -8   |ter ter BRD BRD GAL  .   .   .   .  GAL SCY SCY ter ter|
 z  -4   |ter ter BRD BRD GAL GAL GAL GAL GAL GAL SCY SCY ter ter|
```

| Code | Room | Rect (x, z) | m² | What's in it |
|---|---|---|---|---|
| GAL | Executive gallery | −12..12, −24..0 less the void | 320 | Portraits of dead chairmen, a railing, the long view down |
| BRG | The bridge | −8..8, −12..−10 | 32 | 2 m wide, across the atrium. The **chandelier** hangs beside it at (0, −14). The dome's hatch is over it |
| BRD | Boardroom | −20..−12, −24..0 | 192 | A 14 m table to run along, 16 chairs, French windows onto the west terrace |
| PRS | President's office | 12..20, −24..−8 | 128 | His desk, his **safe** (cracked by ear), a tube station, his private stair down to the lounge (opens from this side) |
| SCY | Secretary's room | 12..20, −8..0 | 64 | The secretary, an intercom, the president's diary (it says where he is tonight) |
| LNG | Executive lounge | −8..8, −32..−24 | 128 | A bar, a grand piano (loud if bumped), a 1.8 m painting worth taking |
| PAN, TRO | Pantry; trophy nook | −12..−8 and 8..12, −32..−24 | 64 | Glass cases with small light loot |
| DIN | Executive dining | −20..−12, −44..−24 | 160 | The dumbwaiter's top at (−19, −43). A laid table, a dessert trolley |
| VPO | Vice-presidents' offices | 12..20, −44..−24 | 160 | Two offices; one may be the renovated wing |
| CMP | Company secretary | −8..8, −44..−40 | 64 | The company seal, the vault's second key on some seeds |
| EXW | Executive washroom | −8..−4, −40..−36 | 16 | The **laundry chute**'s top hatch |
| CLO | Cloakroom | 0..8, −40..−36 | 32 | The way through to CMP. Coats to hide behind |
| ter | Terraces | x −28..−20 and 20..28, z −48..0; x −20..20, z −48..−44 | 928 | The lower wings' roofs. Skylights over the trading floor, the control room and the renovated wing. Air handlers for cover. The scaffolding and the fire escape come up here. Parapets 1.25 m |

**Key doors:** the gallery stair's head at (7, −22.5); gallery to boardroom (−12, −12); gallery to secretary (12, −4), then secretary to president (16, −8); gallery to lounge (0, −24), an open arch; terrace doors from the boardroom (−20, −12), dining (−20, −34) and the vice-presidents' offices (20, −34): glass, the glass cutter or a smash.

### Roof (3, y 11.1): about 1,450 m²

```
  x:             -20 -16 -12  -8  -4   0   4   8  12  16  20
 z -44           |PLN PLN BLK rf  rf  rf  rf  HEL HEL HEL|
 z -40           |PLN PLN BLK rf  LMR rf  rf  HEL HEL HEL|
 z -36           |PLN PLN BLK rf  rf  rf  rf  HEL HEL HEL|
 z -32           |PLN PLN rf  rf  rf  rf  rf  rf  rf  rf |
 z -28           |PLN PLN rf  rf  rf  rf  rf  rf  rf  rf |
 z -24           |rf  rf  rf  rf  rf  rf  rf  rf  rf  rf |
 z -20           |rf  rf  rf  DOM DOM DOM DOM rf  rf  rf |
 z -16           |rf  rf  rf  DOM DOM DOM DOM rf  rf  rf |
 z -12           |rf  rf  rf  DOM DOM DOM DOM rf  rf  rf |
 z  -8           |rf  rf  rf  DOM DOM DOM DOM rf  rf  rf |
 z  -4           |rf  SGN SGN SGN SGN SGN SGN SGN SGN rf |
```

- **BLK:** Stair A's bulkhead, a key-card door (propped open on some seeds).
- **LMR:** the lift machine room over the dead shaft, with a floor hatch onto the ladder.
- **DOM:** the glass dome over the atrium (solid, not walkable). A maintenance hatch at (0, −11) drops onto the bridge: one way.
- **HEL:** the helipad, x 8..20, z −44..−32. On Hard the last police wave ropes down here.
- **PLN:** chillers and a water tank: cover, and a valve (section 5).
- **SGN:** the bank's name in 1.6 m letters along the south parapet.
- A fixed ladder at (20, −24) climbs from the east terrace; another at (−20, −24) from the west.

### Lower ground (B1, y −3.7): about 2,400 m²

```
  x:     -28 -24 -20 -16 -12  -8  -4   0   4   8  12  16  20  24  28
 z -48   |CLD CLD CLD CLD RIS VLB VLB VLB VLB GCP ECO COI COI COI|
 z -44   |CLD CLD CLD CLD STA VLB VLB VLB VLB STB ECO COI COI COI|
 z -40   |CLD CLD CLD CLD STA LAU PIT CHK CHK STB ECO CNT CNT CNT|
 z -36   |STR STR STR STR STA COR COR COR COR STB ECO CNT CNT CNT|
 z -32   |STR STR STR STR RDG RDG RDG RDG RDG RDG ECO CNT CNT CNT|
 z -28   |STR STR STR STR RDG RDG RDG RDG RDG RDG ECO CNT CNT CNT|
 z -24   |### ### ### ### ARC ARC ARC ARC ARC ARC SDH SDH SDH SDH|
 z -20   |### ### ### ### ARC ARC ARC ARC ARC ARC SDH SDH SDH SDH|
 z -16   |### ### ### ### ARC ARC ARC ARC ARC ARC SDH SDH SDH SDH|
 z -12   |### CEL CEL CEL ARC ARC ARC ARC ARC ARC SDH SDH SDH SDH|
 z  -8   |### CEL CEL CEL ARC ARC ARC ARC ARC ARC SDH SDH SDH SDH|
 z  -4   |### CEL CEL CEL ARC ARC ARC ARC ARC ARC SDH SDH SDH SDH|
```

| Code | Room | Rect (x, z) | m² | Access | What's in it |
|---|---|---|---|---|---|
| SDH | Safe-deposit hall | 12..28, −24..0 | 384 | public by appointment | 40 deposit boxes in four banks, two viewing booths, a clerk's desk with the ledger, a guard, a pay phone. The marble stair lands at (24, −9) |
| ARC | Archives | −12..12, −24..0 | 576 | staff | Eight rolling shelf stacks on rails (crank them to open and close aisles), 3 m apart; ledgers; dim |
| RDG | Reading room | −12..12, −32..−24 | 192 | staff | The archivist's desk, map drawers (the tunnel plan), reading lamps |
| CEL | Cafe cellar | −24..−12, −12..0 | 144 | — | Coffee sacks, a ladder up to the trapdoor. A thin wall to the archives at (−12, −6): the drill |
| STR | Stores and the janitor's depot | −28..−12, −36..−24 | 192 | staff | Paint, wet-floor signs, spare ropes and posts, a second polisher on some seeds |
| CLD | Cold store and kitchen cellar | −28..−12, −48..−36 | 192 | staff | The **walk-in freezer** (x −28..−22, z −48..−42), the dumbwaiter's foot at (−19, −43) |
| LAU | Laundry | −8..−4, −40..−36 | 16 | staff | The chute lands in a **laundry cart**. A vent north into the vault lobby |
| PIT | Lift pit | −4..0, −40..−36 | 16 | — | The ladder's foot; a maintenance door from the laundry |
| CHK | Checkpoint | 0..8, −40..−36 | 32 | staff | A guard at a desk, an alarm box, a terminal, the **day gate** in its north wall at (4, −40) |
| VLB | Vault lobby | −8..8, −48..−40 | 128 | behind the day gate | The **vault stair** down: (−5, −41) to (−5, −47), 1.8 m wide, 32° |
| GCP | Guard's cupboard | 8..12, −48..−44 | 16 | — | Spare uniforms on hooks; a hiding place |
| CNT | Counting room | 16..28, −40..−24 | 192 | key card | Counting machines, a tube station, the day's cash on some seeds, the hoist's middle stop |
| COI | Coin store | 16..28, −48..−40 | 96 | key card | Coin sacks: heavy, low value, very throwable |
| ECO | East corridor | 12..16, −48..−24 | 96 | staff | |

**Key doors:** safe-deposit hall to archives (12, −18), a steel grille (bolt cutters, or the clerk's key); safe-deposit hall to the east corridor (14, −24), staff, keyed; reading room to archives (0, −24), an arch past the archivist's desk; reading room to core corridor (±4, −32); core corridor to laundry (−6, −36) and to checkpoint (4, −36); Stair A's landing to the stores (−12, −34); Stair A's flight down to B2 has a chained gate at its head.

### Vault level (B2, y −7.4): about 1,520 m²

```
  x:     -28 -24 -20 -16 -12  -8  -4   0   4   8  12  16  20  24  28
 z -48   |### ### PMP PMP PAS LLB LLB LLB LLB PAS PLT PLT PLT PLT|
 z -44   |### TUN PMP PMP STA LLB LLB LLB LLB PAS PLT PLT PLT PLT|
 z -40   |### TUN PMP PMP STA GTH GTH GTH GTH BUL BUL PLT PLT PLT|
 z -36   |### TUN PMP PMP STA BTH MTR MTR CHT ### PLT PLT PLT PLT|
 z -32   |### TUN ### ### ### ROT ROT ROT ROT ### PLT PLT PLT PLT|
 z -28   |### TUN ### ### ### ROT ROT ROT ROT ### PLT PLT PLT PLT|
 z -24   |### TUN ### ### ### VLT VLT VLT VLT ### ### ### ### ###|
 z -20   |### TUN ### ### ### VLT VLT VLT VLT ### ### ### ### ###|
 z -16   |### TUN SPR SPR SPR VLT VLT VLT VLT ### ### ### ### ###|
 z -12   |### TUN ### ### ### VLT VLT VLT VLT ### ### ### ### ###|
 z  -8   |### TUN ### ### ### ### ### ### ### ### ### ### ### ###|
 z  -4   |### TUN ### ### ### ### ### ### ### ### ### ### ### ###|
 z   0        TUN  (on under the pavement: stairs up to the subway kiosk at (-22, 6))
```

| Code | Room | Rect (x, z) | m² | What's in it |
|---|---|---|---|---|
| LLB | Lower lobby | −8..8, −48..−40 | 128 | The vault stair's foot. A wall clock. The **time-lock gate** in its south wall at (0, −40), 3 m wide |
| GTH | Gate hall | −8..8, −40..−36 | 64 | Between the gate and the man-trap. A camera. The hoist shutter at (8, −38) |
| MTR | Man-trap | −2..2, −36..−32 | 16 | Two doors, never both open |
| BTH | Control booth | −8..−2, −36..−32 | 24 | A guard, a window onto the man-trap, the override button, a back door to Stair A's landing (opens from inside) |
| CHT | Cart hatch | 2..8, −36..−32 | 24 | A roller pass-through for bullion: 1.1 × 1.05 m, crouch only, with a blinking laser |
| ROT | The rotunda | −8..8, −32..−24 | 128 | The antechamber. The round **vault door** in its south wall at (0, −24), with the two-person wheel |
| VLT | The vault | −8..8, −24..−8 | 256 | Ten cash bags on pallets. The **bullion cage** (x −6..6, z −12..−8): eight gold bars and a cart. An inside release for the door |
| BUL | Bullion passage | 8..16, −40..−36 | 32 | From the gate hall to the hoist's foot (x 16..18, z −40..−38) |
| PLT | Plant room | 12..28, −48..−24 less BUL | 368 | Two boilers, a generator, the camera breaker, steam valves, pipes to crouch under |
| PAS | Passages | −12..−8, −48..−44 and 8..12, −48..−40 | 48 | Lobby to pump room; lobby to plant |
| PMP | Pump room | −20..−12, −48..−32 | 128 | Sump pumps (loud: they mask noise), a rusted grille to the tunnel at (−20, −42) |
| TUN | The old bullion tunnel | −24..−20, −44..+2 | 184 | Brick, ankle-deep water (0.7 × speed, splashes are quiet), from 1894. Stairs up under the pavement to the subway kiosk |
| SPR | The spur | −20..−8, −16..−12 | 48 | Ends at the vault's west wall (−8, −14): a thick drill wall. Collapsed on some seeds |
| STA | Stair A's foot | −12..−8, −44..−32 | 48 | Landing doors: west to the pump room, east the booth's back door |

### The vault deep within: six layers

Each layer has a **tool** answer, a **social** answer and a **physical or goofy** answer. No layer needs a second player; several are faster with one.

| # | Layer | Where | Tool | Social | Physical or goofy |
|---|---|---|---|---|---|
| 0 | **The perimeter** | the block's walls | lockpicks, bolt cutters, glass cutter, thermal charge | walk in as a customer | 12 ways in (below) |
| 1 | **The staff line** | every STAFF ONLY door on G and 1 | lockpicks, or a cloned key card | follow a member of staff through a swing door; the head teller opens the cash office | the janitor's vent; vault the teller counter; drop from the mezzanine behind the counter |
| 2 | **The day gate** | B1 checkpoint (4, −40) | the laptop on the checkpoint terminal; lockpicks on the gate (pins) | walk the **branch manager** down from his first-floor office (a long escort); or frisk the checkpoint guard's key | the laundry vent into the lobby; or miss the gate out by Stair A's chained flight, the hoist shaft or the tunnel |
| 3 | **The time-lock gate** | B2 (0, −40) | the laptop on the controller in the server room (storey 1); the thermal charge on the gate (bright); the drill (loud) | none: it's a clock. It opens by itself on a schedule shown on every clock (section 7) | **wind the master clock** on the mezzanine, in front of the hall (section 5); or climb down the hoist shaft, which comes out inside the gate |
| 4 | **The man-trap** | B2 (0, −34) | the jammer or laptop on the booth panel holds both doors for 60 s | a frisked staff badge cycles it one person (or one cart) at a time, 6 s each; or hold up the booth guard and keep a hand on the override | crawl the cart hatch, timing the laser; or the booth's back door from Stair A, if someone inside opens it |
| 5 | **The vault door** | B2 (0, −24) | by seed: a combination cracked by ear, a thermal lock for the drill (heat meter), or two keys turned together | the branch manager knows the combination; the president carries one key | the **two-person wheel** opens it once unlocked (one person: three times as long, and it clanks). Or drill the spur's wall from the tunnel: long, hot, and you arrive with no cart |
| 6 | **The bullion cage** | in the vault | bolt cutters on its padlock | the vault clerk's key is in the counting room | pass bars through the bars, one at a time, hand to hand |

**Layers are not strictly in series.** Three routes skip some: Stair A's chained flight (skips 2), the hoist shaft (skips 2 and 3), the tunnel (skips 1 and 2, or with the spur everything but the cage). Each skip costs something the main route doesn't: no way back with loot, no cart, a long loud drill, or hands that must be empty.

**No soft-locks:** every gate that can shut behind you has an inside release (the time-lock gate, both man-trap doors, the vault door, the freezer, the Clink's vent). Stage 2 tests each.

### Loops, not corridors: the 20 links

| # | Link | Joins | Who and what can use it |
|---|---|---|---|
| 1 | Grand stairs (two) | G hall ↔ mezzanine | everyone; the statue fits |
| 2 | Gallery stair | mezzanine ↔ executive gallery | everyone |
| 3 | Stair A | B2 ↔ roof, every storey | everyone; a chained gate B1→B2, a key-card bulkhead at the roof |
| 4 | Stair B | B1 ↔ storey 2 | everyone; the guards' own stair |
| 5 | Marble stair | reception ↔ safe-deposit hall | everyone; public |
| 6 | Vault stair | B1 vault lobby ↔ B2 lower lobby | everyone; behind the day gate |
| 7 | President's private stair | his office ↔ the lounge | opens from the top only, then stays open |
| 8 | Tunnel stairs | B2 tunnel ↔ the subway kiosk on the street | everyone; a chained gate at the kiosk |
| 9 | Dead lift shaft (a ladder) | B1 pit ↔ roof, a door on every storey | hands empty; the doors pry open from inside the shaft only |
| 10 | Cash hoist | B2 ↔ B1 counting room ↔ G car bay | loot and the cart: 12 s a storey, a bell on arrival. With the platform away, the shaft's rungs are a climb (hands empty) |
| 11 | Dumbwaiter | B1 cold store ↔ kitchen ↔ storey 1 ↔ executive dining | bags only, one at a time, 8 s a storey |
| 12 | Laundry chute | storey 2 and 1 → B1 laundry | one way down: players and bags |
| 13 | Mail chute | trading floor → mail room conveyor | one way down: bags and small things |
| 14 | Pneumatic tubes | 7 stations, switched at the Tube Exchange | light loot only |
| 15 | Atrium | executive gallery → mezzanine → hall | drops of one storey; thrown bags |
| 16 | Skylights (three) | terraces → trading floor, control room, renovated wing | one-way drops; glass cutter or a smash |
| 17 | Dome hatch | roof → the bridge | a one-way drop |
| 18 | Renovation hole | storey 1 → canteen | a one-way drop; by seed |
| 19 | Scaffolding | alley or lane ↔ terrace (storey 2) | everyone: two flights and a landing. Where it stands depends on the seed |
| 20 | Fire escape | east lane ↔ control room door ↔ east terrace | the bottom flight is retracted: lower it from the landing above (it then stays down) |

**Every storey joins the next in at least four places.** Shortcuts that open from the inside: the fire escape, the president's stair, the lift shaft's doors, the booth's back door, the roof bulkhead, the roller door, and every outside door's push-bar.

### The 12 ways in

| # | Way in (`approaches()` id) | Kind | Enters at | Gates | Then |
|---|---|---|---|---|---|
| 1 | `front`: the revolving door | social | G | — | the hall, as a customer |
| 2 | `deposit`: a safe-deposit appointment | social | G → B1 | the clerk (chat) | the only public route below ground; the grille to the archives |
| 3 | `cellar`: the cafe's cellar | quiet | B1 | trapdoor, the thin wall (drill) | the archives |
| 4 | `mail`: the mail door | quiet | G | lockpicks | the mail room, the west corridor |
| 5 | `kitchen`: the kitchen door | social or quiet | G | propped open, or lockpicks | the canteen, in among the staff |
| 6 | `staff`: the staff entrance | social | G | a cloned key card | the metal detector, then the security lobby |
| 7 | `bay`: the armoured-car bay | loud | G | the roller door (thermal charge or drill) | the hoist, straight down |
| 8 | `dock`: the loading dock | quiet | G | bolt cutters | the east corridor |
| 9 | `escape`: the fire escape | quiet | 1 | climb from the armoured truck's roof on the delivery night, or lower it from above; glass cutter on the window | the control room |
| 10 | `scaffold`: scaffolding to the terrace | quiet | 2 | glass cutter on a skylight or a terrace door | the trading floor or the executive floor |
| 11 | `roof`: the dome and the lift shaft | quiet | roof | the bulkhead card, or the machine-room hatch | the ladder to any storey |
| 12 | `subway`: the old tunnel | quiet | B2 | bolt cutters (kiosk gate), then the grille | the pump room, outside the time-lock gate |

Three social, eight quiet, one loud, plus "loud" as an option on every door that can be forced. Five storeys have an entrance.

### The long way out

Loot is where the comedy is, so each kind of loot has a route built for it.

| Loot | Carried how | The route designed for it | What goes wrong |
|---|---|---|---|
| **Vault cash bags** (10 × $5,000) | one hand, 3.4 m/s | By hand: 135 m and three flights. Or: hoist to the car bay, then the lane. Or: up Stair A to the trading floor and out of a window to a friend in the alley | the hoist bell; a bag on someone's head |
| **Gold bars** (8 × $5,000) | by hand at a crawl (1.7 m/s, like the drum), or six on the **cart** (3.9 m/s, no stairs) | rotunda → man-trap (the cart goes through alone: someone must be on the far side) → gate hall → bullion passage → hoist → car bay → roller door → east lane → 60 m of street | the cart left in the man-trap; the hoist sent back down; civilians on the street |
| **The Founder's Statue** ($7,500) | PR #331's rules: 2.4 m/s, 3 m wide | 12 m: the plinth, the revolving door (it jams) or a side door sideways, the portico columns | everything #331 already does, plus the door |
| **The lounge's painting** ($4,000) | two hands, 1.8 m wide | gallery stair and grand stair; or over the gallery railing to a friend in the hall (uncaught: −$1,500) | the chandelier is in the way |
| **Light loot** (deposit boxes, bonds, trophies, the president's safe) | pockets: no slowdown | the tubes, to wherever the dial points | the dial |
| **Day's cash and drawers** | one hand | mail chute and conveyor to the alley; or the laundry chute and the laundry cart | the conveyor in reverse |

**Stashes: risk and reward.** Loot isn't safe until it's in the van. Three containers hide it on the way:

| Stash | Where | Fed by | The risk |
|---|---|---|---|
| The mail cage | west alley (−31, −34) | the conveyor hatch; trading-floor windows above | on the "mail day" event a van empties it at minute 10 |
| The laundry cart | B1 laundry; it can be wheeled | the laundry chute | a guard within 3 m looks in it; it won't take stairs |
| The dumpster | back lane (26, −51) | the dock and kitchen doors | the lane guard's route passes it on some seeds |

- Loose loot in sight is evidence: a guard who sees a bag on the floor reacts as he does to a body (notice, walk over, call it in after about 3 s) and the bag goes back to the bank.
- Loot in a stash is hidden unless a guard is within 3 m.
- During the police assault, officers recover any bag they walk past.

---

## 4. Pacing for 15 minutes

### Where the time goes

Per player, for a full run by a crew of three:

| Activity | Seconds | Note |
|---|---|---|
| Moving | 330 | about 1,100 m at a mixed 3.3 m/s |
| Gates and holds | 150 | six layers, a way in, the cage, a safe |
| Waiting, hiding, timing | 150 | patrols, the time-lock window, the man-trap |
| Carrying | 180 | about 2.5 round trips, or one cart run |
| Set pieces and "one more thing" | 90 | |
| **Total** | **900** | |

### The bank-day clock (new: `bank_clock.gd`)

Today the only clock is the police timer, and it starts at the alarm. On a 15-minute map a quiet crew would have no clock at all, and a crew that trips the alarm at minute 2 would be finished by minute 5. So the bank itself keeps time, on wall clocks in every district:

| Bank time | Minute | Phase | What changes |
|---|---|---|---|
| 4:45 | 0 | **Open** | Customers, tellers, public doors open |
| 5:00 | 12 | **Closing** | A chime. Customers leave. The side doors and the revolving door lock (push-bars still open them from inside). Tellers carry their drawers to the cash office. Two night guards arrive at the staff entrance and start patrols |
| 5:04 | 16 | **Night** | The time lock seals for the night: the gate needs a tool from now on. The public floors are restricted |

- The clock is host-authoritative, synced once, and drawn by every wall clock.
- **Winding the master clock** (section 5) moves it forward: the time lock opens now, and closing time comes sooner.
- The phase is what makes minute 12 feel different from minute 2 without anyone having made a mistake.

### The alarm, the police and the assault

The rules stay as they are (`heist.gd`, `police.gd`). The numbers come from the level through a new `Level.pacing()`, so the small maps don't change:

| | Small maps (today) | Grand Bank |
|---|---|---|
| Police timer (Easy / Normal / Hard) | 120 / 90 / 70 s | **240 / 180 / 140 s** |
| Assault clock | 75 / 60 / 45 s | **150 / 120 / 90 s** |
| Wave interval | 20 s | 30 s |
| Officers per wave | 2 / 2 / 3 | 2 / 2 / 3, at most **8 alive** |
| Police entries | 2 | 6: the cafe door, the reception door, the staff entrance, the dock, the mail door; on Hard the helipad |
| Flooded engine | 5 s | 5 s (unchanged) |
| Hostage and negotiator time | as today | as today, same cap |

- **An alarm at minute 8** (the usual case: it goes off deep inside) gives 3 minutes of alarm and 2 of assault: the run ends by minute 13. That is the designed loud ending, and the long way out happens under it.
- **An alarm at minute 2** ends the run by minute 7. That is the cheap failure: short, and the day's cash and the job are still reachable in that time.
- **One false alarm per run.** Within 40 s of the alarm, a 4 s hold at the control room's desk calls it off ("Sorry, wrong button"). The police timer stops, guards stay suspicious for 60 s, and the desk can't do it again. This reuses the alarm call-off the tutorial already has; stage 3 checks it on a real target. It makes the security wing worth a player's time before anything goes wrong.
- **District alarm boxes.** A guard who confirms an intruder still raises the alarm as today. Nothing changes there; the boxes are the visible thing he runs to if he found a body rather than a person, so the crew can see the alarm coming and stop it (a takedown, a thrown mug).
- **Civilians evacuate at the alarm:** they run to the street and are removed there, which frees the rig budget for officers.

### Not all or nothing

**The banking run (new rule; needs the owner's yes, section 10).**

- Hold E on the van's dashboard for 2 s with at least the score line aboard: the van honks for 3 s, then leaves with the loot **and without the crew**. It is back in 75 s.
- What it took is **banked**: it pays in full even if the crew is later busted, and it counts toward the score line.
- While it is away there is no getaway and no tool rack.
- Once per phase (once while open, once after closing).
- The saboteur can do it too. That is the point: everyone hears the honk.

**The Clink (new; builds on PR #330).** A cuffed player on a map this size would spectate for ten minutes. Instead:

- 15 s after the cuffs close, an unrescued player is "hauled off" to the cell in the security wing (a fade and a caption, no escort AI).
- A teammate opens the cell (the key on its hook, or lockpicks, 4 s).
- Alone, the player can wriggle out through the cell's vent (45 s of mashing), **once**. The second time the vent is shut.
- Tools they carried are on the evidence shelf.
- Everyone cuffed or in the cell at once is still a bust, as today.

**Short runs are real runs.** The job alone clears the score line (today's rule), and four of the six jobs are outside the vault.

### The score line and payouts

Starting numbers for the progression-balance pass; the rules are today's (#322, #327):

| | Today (bank) | Grand Bank |
|---|---|---|
| Score line | the job, or 25 % of the loot ($9,000) | the job, or a **fixed** $25,000 for 3–4 players, $20,000 for 2, $15,000 solo (25 % of $156,000 would be $39,000: a wall, not a line) |
| Job bonus | $1,500 × tier each | $4,000 × tier each |
| Pro-rata threshold | 120 s | 360 s |
| Quiet bonus | +25 % | +25 %, and it survives a called-off alarm only if nobody is on the tapes (as today) |
| Banked loot | — | paid in full, whatever happens after |
| Short getaway | a quarter of your cut | the same |

**Target:** a careful Grand Bank run should pay at least 1.2 times per hour what the small bank's careful loop pays ($88k an hour in #327's table), or nobody will choose the long job.

**Loot on the map (Normal):**

| Loot | Where | Pieces × value | Total |
|---|---|---|---|
| Vault cash | VLT | 10 × $5,000 | $50,000 |
| Gold bars | the bullion cage | 8 × $5,000 | $40,000 |
| The day's cash | by seed | 6 × $2,000 | $12,000 |
| Deposit boxes | SDH | up to 12 opened, about $1,000 each | about $12,000 |
| Counting room | CNT | 4 × $2,500 | $10,000 |
| President's safe | PRS | 2 × $4,000 | $8,000 |
| The statue | HAL | 1 | $7,500 |
| Bearer bonds | TRD | 3 × $1,500 | $4,500 |
| The painting | LNG | 1 | $4,000 |
| Teller drawers | TLR | 6 × $500 | $3,000 |
| Trophies, chandelier crystals, coin sacks | TRO, HAL, COI | small | about $5,000 |
| **Total** | | | **about $156,000** |

---

## 5. Set pieces

Twelve, each placed, physical and voluntary, each in its own script like `founder_statue.gd`, each host-authoritative, each emitting a `heist_event` for the blooper reel. **The first eight are the must-ship set.**

| # | Set piece | Where | What you can do | The price | Blooper event |
|---|---|---|---|---|---|
| 1 | **The revolving door** | (0, 0), G | Walk through, one person with one bag per quarter. Sprint through and it spins: the next person in is flung out the other side | Two people in one quarter, or anything wide (the statue, the painting), jams it for 5 s with a clunk guards hear at 9 m. Whoever is inside is on show in a glass box | `door_jammed`, `door_flung` |
| 2 | **The pneumatic tubes** | stations: TLR, CSH, MAI, TRD, PRS, CNT, plus the Exchange dial in TUB | Post light loot into any station. The capsule is visible in glass pipes that cross the atrium. It arrives where the Exchange's dial points (default: the cash office) | A thunk on arrival (5 m). A capsule landing beside a guard makes him curious. Anyone can turn the dial | `tube_sent`, `tube_wrong_room` |
| 3 | **The floor polisher** | parked in JAN; the hall | Switch it on and hold on: it pulls you at 3.5 m/s and steers badly. Its drone is expected noise: within 8 m it covers footsteps and picks | It leaves a wet trail for 20 s. Anyone sprinting on it (guard, officer, friend) slips, tumbles and drops what they carry. Let go and it wanders off by itself | `polisher_runaway`, `slipped` |
| 4 | **The mail conveyor** | MAI, from the chute's foot (−18, −34) to the alley hatch (−28, −34) | Bags, parcels and crouched players ride it out through the flap into the mail cage | A wall switch reverses it. A pile-up at the hatch rings a jam bell (9 m) | `conveyor_rode`, `conveyor_reversed` |
| 5 | **The vault wheel** | ROT (0, −24) | Two handles, 2.4 m apart. Both held for 4 s: the door swings | Alone: 12 s and clanking (12 m). The door sweeps a 3 m arc and shoves whoever is in it | `wheel_solo`, `door_bonk` |
| 6 | **The chandelier** | the atrium, hung at (0, −14), reachable from the bridge | Jump onto it. It swings | Three seconds or a second person and the chain goes: it lands in the hall (18 m of noise, every guard within earshot comes to look), stuns whoever is under it, and scatters four crystals worth taking. One of the great distractions, once | `chandelier_fell` |
| 7 | **Deposit-box roulette** | SDH, 40 boxes | Open one: lockpicks 4 s, drill 6 s. Each is a roll from the seed: cash $500–$4,000; junk (false teeth, a sandwich: shown on the results); a dye pack (guards recognise you at twice the distance for 60 s); a bell (12 m) | The clerk's ledger (a 2 s read) marks the three best boxes for everyone. Without it, it's a gamble, and each box is another 4 s | `box_opened` (with what was in it) |
| 8 | **The master clock** | MEZ north wall (−4, −23.85) | Crank its hands forward (8 s, in view of the hall). Every clock in the bank jumps: the time-lock window opens now, tellers go to lunch, and closing time comes sooner | Once. Any guard who sees you at it warns at once. For 60 s, guards who look at a clock get suspicious | `clock_wound` |
| 9 | **The man-trap** | MTR | One person, or one cart, per cycle | Two people in it and neither door opens; a buzzer sounds (6 m) | `mantrap_squeezed` |
| 10 | **The cash hoist** | BAY, CNT, BUL | Call it, load it, send it. It goes without you | A bell where it arrives. Anyone on any storey can call it away | `hoist_stolen` |
| 11 | **The walk-in freezer** | CLD | Its door latches from outside. Shut a guard in: he's out of the run, thumping (4 m) | Shut a friend in: they shiver, their view frosts, and someone has to come | `freezer_friend`, `freezer_guard` |
| 12 | **The sign** | the roof's south parapet | Each letter can be shoved off. It lands on the pavement (15 m, civilians scatter) | The results screen shows what the sign says now | `sign_edited` |

**Smaller gags** (no script of their own; props and existing systems): the metal detector in the security lobby (beeps at a carried tool, 6 m: throw tools round it to a friend); the ATM (thump it: one time in three it pays $200, otherwise it chirps); the boardroom table (a run-up for a jump to the terrace door); the grand piano; the rolling archive stacks (close an aisle on yourself to hide); the laundry cart.

**How they serve the features that just landed:**

- **Grab, then cuff (PR #330).** A thrown item within 1 m of a guard's chest rescues a friend, so every district has throwables within reach: mugs, staplers, parcels, coin sacks, paint cans. A floor between you and the guard breaks a grab, so a railing, a chute or a skylight is an escape (at the cost of heat). Corridors are 4 m so a second player can get round a grab.
- **Chase speeds and the flooded engine (#327).** A guard jogs at 5.4 m/s, faster than a walk and far faster than a carry: hence the bolt-hole rule, and doors on every corridor to break sight. The flooded engine's 5 s is unchanged; the banking run is the new way to be caught without a van.
- **The score line and the saboteur (#322).** Every set piece is usable by anyone, so each is a deniable lever: the tube dial, the hoist call, the conveyor switch, the clock, the vault door's inside lever, the freezer latch, the banking run. The two real levers still work: the van's hood, and four pay phones (hall, canteen, safe-deposit hall, the kiosk). Cutting the telephone frame in the Tube Exchange kills every phone at once: civilians' calls and the saboteur's tips.
- **Tools with personality (branch `tools-personality`).** The drill's heat meter gets long drills where heat matters (the thermal vault lock, the spur wall) and a cooling prop nearby in each (a fire-hose reel in the rotunda, tunnel water at the spur). Safes cracked by ear (the president's, the combination vault) sit near things that make noise, so a friend has to quieten the room: the piano, the pump room, the clock's chime. For the charge-only plug, each tool room (server room, checkpoint, control room) has two wall sockets with visibly different plates; which is which is a seed choice. I have not read that branch's code: stage 2 confirms the hooks.
- **The blooper reel (branch `blooper-reel`).** The event names above are the map's contribution. The atrium is where reels come from: three storeys of people who can see the same thing go wrong.
- **Bonk-and-tumble (planned).** Placed for it: the wet floor, the grand stairs (a tumble with a bag in hand), the chute, the revolving door's fling, the conveyor, the vault door's sweep, the chandelier.

---

## 6. Population and security

### The budget

| Thing | Budget | Why |
|---|---|---|
| NPCs simulated (4 players, Normal) | **at most 30**; Hard 32 | host budget 4 ms (`docs/qa/performance.md`); today 12 NPCs idle at about 1.4 ms |
| NPCs fully awake at once | at most 14 | the rest sleep on rails (section 8) |
| Rigged bodies drawn at once | at most 14 (about 196k triangles at 14k each) | district visibility |
| Officers alive | at most 8 | civilians have left by then |
| Cameras | 14 | |

### Who is where (Normal, 4 players)

| District | Guards | Staff | Customers | Cameras |
|---|---|---|---|---|
| D1–D2 hall and portico | G1 hall floor; G2 front (portico, hall, reception, ATM lobby) | 2 tellers (one is the head teller) | 4 | teller line; entrance |
| D3 west public | — | barista, loan officer | 1 | ATM lobby; loans |
| D4 staff west | G3 "the tea round" (canteen → Stair A → trading floor → Tube Exchange → back) | mail clerk, cook | — | the mail door |
| D6 east ground | G4 desk (security lobby); G5 bay (bay → dock → Stair B → counting room) | — | — | security lobby; bay; dock |
| D7 trading floor | (G3 passes) | 1 trader | — | trading floor |
| D8 security wing | G6 the operator (at the monitors; a round every 3 min); G7 wing (wing → mezzanine → private banking) | — | — | mezzanine north |
| D9 executive | G8 (gallery → bridge → corridor; the roof on some seeds) | secretary; the president on some seeds; the branch manager (storey 1) | — | gallery |
| D11 lower ground | G9 safe-deposit hall; G10 checkpoint | deposit clerk, archivist | 1 | deposit hall; vault lobby |
| D12–D13 vault and plant | G11 booth; G12 rover (lower lobby → plant → pump room → Stair A → reading room) | plant engineer | — | gate hall; rotunda |
| D14 lanes | G13: alley, back lane or terraces, by seed | — | — | — |
| **Total** | **13** | **11–12** | **6** | **14** |

That is 30–31. Normal drops the president on seeds where the total would be 31.

- **Hard** adds a sentry in the rotunda and a second hall guard, and takes the trader and one customer out.
- **Fewer players, fewer guards:** with 3 players G13 stays home; with 1 or 2, G5, G8 and G13 do. Solo is 10 guards.
- **Patrols cross storeys** on purpose: G3 (G ↔ 1), G5 (G ↔ B1), G8 (2 ↔ roof), G12 (B2 ↔ B1). A stairwell is never safe for long, and no storey is sealed off from the rest.
- **Shift change** (by seed, minute 5 or 7): G4 and G10 walk to the guards' break room and two others walk back. For 40 s the desk and the checkpoint are empty, and four guards are on the stairs.
- **The operator is the cameras' brain.** With him out, cameras still record (the tapes still matter) but nobody is watching: a camera's warning never becomes an alarm. Two answers to the cameras, then: him, or the breaker in the plant room.
- **Keyholders:** the head teller (the cash office), the branch manager (the day gate, and the combination on that seed), the president (a vault key on that seed).

### Bank nights

One on-map event per run, picked from the seed, shown as one line on the brief ("TONIGHT: the armoured car is due"). It replaces `Surprises` on this map. Each is a set of anchors the level provides (`Level.night_slots()`), so events are data, not layout:

| Night | What changes | The opportunity | The cost |
|---|---|---|---|
| **Delivery day** | An armoured truck backs into the bay at minute 3; the roller door is open for 60 s; the day's cash is in the truck | An open door and a truck roof under the fire escape | Two crew guards with it |
| **Fire drill** | At minute 5 everyone files out to the street for 90 s | An empty building | Every guard is on a stair, and the street is full of witnesses |
| **Founder's Day** | A reception in the hall: 4 more customers, a champagne tower by the statue | Crowds are cover; the executive floor is empty | The statue has an audience |
| **Night shift** | Workmen in the renovated wing; the scaffolding is lit; power tools cover noise there | Free noise | Two more staff upstairs |
| **Audit** | From minute 4 to 6 the vault door stands open for the auditors | Layer 5 is free | Two auditors and a guard are inside |
| **Mail day** | A mail van empties the cage at minute 10 | Its driver has a key card | Don't stash there |
| **The president is in** | He walks a route with a bodyguard | His key is on him | The bodyguard |
| **Pest control** | The east wing's ground floor is tented: no staff, cameras off, a haze like smoke | A dead zone | You can't see either |

---

## 7. Seeded variation

Seed 0 is the reference layout (option 0 of everything); odd seeds mirror. Everything else comes from `choice()`:

| `choice()` name | Options | What it changes |
|---|---|---|
| mirror | 2 | left and right |
| `reno` | 3 | Which wing is being renovated: the first-floor north-west wing (a hole to the canteen, scaffolding in the west alley); the vice-presidents' offices (scaffolding in the east lane, a tarp for a skylight); or half the safe-deposit hall (a stud wall through to the counting room). The scaffolding, a skylight and one shortcut move with it |
| `cash` | 4 | The day's cash: the cash office; the counting room; the armoured truck; or still in the tellers' drawers until they carry it at closing |
| `vault_lock` | 3 | Combination (by ear); thermal (the drill and its heat); two keys (the president's and the cabinet's) |
| `timelock` | 3 | The window: 45 s every 4 min; 30 s every 3 min; or one 90 s window at minute 6 |
| `shortcuts` | 20 | Which 3 of 6 inside-opening shortcuts are already open: the roof bulkhead, the kitchen door, Stair A's chained flight, the booth's back door, the fire escape, the executive staff door |
| `shift` | 2 | The guards' route set, and when the shift changes |
| `lane` | 3 | G13's post |
| `tunnel` | 2 | The spur to the vault wall: open or collapsed |
| `tubes` | 2 | Where the dial points at the start |
| `cams_down` | 6 | Which two cameras are out of order |
| `boxes` | the seed | Every deposit box's contents |
| `second_key` | 2 | The armoury cabinet or the company secretary's office |
| the job | 6 | Box 404 (deposit hall); the Founder's ledger (archives); the president's signet stamp (frisk him or his desk); the time-lock tape (server room); the misprinted banknote sheet (counting room); the bond plate (the bullion cage) |
| the night | 8 | Section 6 |

That is over a million combinations before mirroring. More usefully, the five that change the plan (`reno`, `cash`, `vault_lock`, `timelock`, the night) give 864, and each is visible while casing: the scaffolding from the street, the cash from the mezzanine, the lock type on the brief, the window on every clock, the night on the brief.

**The rule for a variant:** it must change which route is best, and a casing crew must be able to find it out. A variant nobody notices is cut.

---

## 8. Technical plan

### Building it in the existing systems

- **A new level, not an edit.** `scripts/levels/grand_bank/` with `class_name GrandBankLevel extends Level`, registered in `levels.gd` as `grand_bank`. `bank_level.gd` and everything that knows its coordinates (four dev runs, the scenarios, the tutorial's references, many test files) stay untouched until stage 6. The rollback path is a one-line change to the job board.
- **Rooms as data.** One table, `GrandBankRooms.ROOMS`: `{code, name, storey, rects: [Rect2], district, access, surface}`, which is the tables in section 3. From it the level generates floors and footstep surfaces, restricted areas, district boxes, ceilings and light fittings; and a test proves the rooms tile each storey with no gap or overlap. The plan in this spec and the plan in the game can't drift.
- **One file per district group**, each a static builder taking the level, like `BankArchitecture.build(lvl)`: `gb_shell.gd` (slabs, outer walls, stairs), `gb_public.gd`, `gb_staff.gd`, `gb_upper.gd`, `gb_lower.gd`, `gb_vault.gd`, `gb_outdoors.gd`, `gb_population.gd`, `gb_variants.gd`, `grand_bank_architecture.gd`. No file over about 600 lines.
- **Existing blocks cover most of it:** `_wall_x/_wall_z` with a base, `_slab` with holes, `_add_stairs`, `_add_vent`, `_add_skylight`, `_add_drill_wall`, `_add_railing`, `_add_parapet`, `_add_breach`, `KeycardDoor`, `ChainedGate`, `Safe`, `LaserGrid`, `HandTruck` (the cart), `_add_restricted`, `ground()`, `ground_holes()`, `approaches()`, `jobs()`, `police_entries()`.
- **`approaches()`** keeps its meaning (street to the prize) for the 12 ways in. A new `layer_routes()` returns each layer's alternative answers as paths in the same format, and `ApproachCheck` sweeps those too.

### New building blocks (each small, each with a test)

| Block | What | Why it's new |
|---|---|---|
| `_add_ladder(n, foot, top)` | A climb volume: hands empty, 2 m/s, guards can't | the lift shaft, the hoist's rungs, the roof ladders |
| `_add_chute(n, points)` | A one-way slide for players and bags | laundry and mail chutes |
| `_add_hoist(id, stops)` | A platform that carries loot (not players) between stops, host-moved | the cash hoist, the dumbwaiter |
| `_add_timed_gate(id, at)` | A gate driven by `bank_clock.gd` | the time-lock gate |
| `_add_district(id, boxes)` | Names a set of boxes for visibility, NPC sleep and network relevance | below |
| `Level.pacing()`, `Level.score_line_override()`, `Level.night_slots()`, `Level.layer_routes()` | Data hooks with defaults that change nothing for other levels | sections 4, 6, 3 |
| `--start-at=X,Z,K` | The storey for `--start-at` | screenshots and perf at fixed viewpoints on five storeys |
| `--dev-walk-run` | Walks each approach at real speeds and prints metres and seconds | proves the 15-minute arithmetic |

**Deliberately not built:** players riding moving platforms. The hoist and dumbwaiter carry loot only, so there is no moving-platform netcode with client-owned movement. A rideable dumbwaiter is a later prototype.

### What must change, and how

| Problem | Today | Plan |
|---|---|---|
| **Node count** | The dressed bank is 1,843 nodes on 1,418 m². The budget is 2,000 a level. Each `_box` is three nodes (body, shape, mesh). A naive Grand Bank is 10,000 or more | A wall builder that adds collision shapes to **one `StaticBody3D` per district** and leaves visuals to the batcher. Target: at most **4,500 nodes**, and the budget in `docs/qa/performance.md` is revised to "4,500 total, 2,000 processing" for this level |
| **Draw calls** | 650–1,240 on current maps; the budget is 1,500 on Low after art | `Arch.batch_static` already merges by material and 16 m cell. Add the district (and so the storey) to the batch key. Then **district visibility**: a hand-written table of which districts can see which (the atrium sees D2 on three storeys; the vault level sees only itself). Districts out of the set are hidden. Target: at most 1,100 from the worst viewpoint (the bridge, looking down) |
| **Occlusion** | None | The district table does most of it for free. If the atrium is still over budget, add `BoxOccluder3D`s generated from the slabs and outer walls in the room table. Measure before adding |
| **Lights** | Lights ignore walls; basement work lights are always on | Lights belong to a district and are off with it. No shadows below ground |
| **Navmesh** | One region, baked synchronously in `Level.build()`; about 15–19 ms on today's maps | **One region per district**, baked from the district's own box (`filter_baking_aabb`), joined by edge connections at doors and stairs. Bake time is the first thing to measure (stage 0). If it's over a second, bake on a thread behind a loading card |
| **NPC cost** | Every guard runs full sight and navigation every tick | **Sleep on rails:** an NPC in a district that isn't a player's or next to one moves along its patrol polyline at walk speed with no navigation agent and no sight checks, at 4 Hz. It wakes when a player enters a neighbouring district or a noise reaches it. `Storey` rules already stop cross-floor sight |
| **Rigged bodies** | 14k triangles each, always drawn | Hidden with their district. No LOD meshes needed if at most 14 are drawn |
| **Level build time** | Tens of milliseconds, in one frame | Budget 2 s on the dev machine. Build district by district over several frames behind the loading card, so no single frame breaks the 33 ms rule during play (the build isn't play) |
| **Network** | Every synchronizer is `REPLICATION_MODE_ALWAYS` (T3). 12 NPCs, about 14 bags | With 30 NPCs, about 90 loot pieces and about 70 obstacles: loot at rest and obstacles go to on-change; NPC state stays at its rate but uses a per-peer visibility filter by district. Target: at most 64 kbit/s host to each client. Measure first: T3 says "watch", not "broken" |
| **Late joiners and Play again** | The level is rebuilt and acked | The same, but the build takes longer: the ack waits for the last district |
| **Getting lost** | Not a problem at 30 m | Section 3's wayfinding, plus a floor plan on the brief panel at the van |

### The performance budget

| Measure | Budget | How to measure |
|---|---|---|
| Host simulation, 4 players, Hard, idle | ≤ 4 ms process + physics (the existing budget) | headless, `--level=grand_bank --seed=0 --difficulty=hard --perf=10`, with three `--join --bot` clients |
| Host simulation, alarm and 8 officers | ≤ 6 ms, no frame over 12 ms | `--dev-assault-run --level=grand_bank` with `--perf` |
| Windowed frame, dev machine, High | 60 fps; 1 % low no worse than today's bank (34–42 fps, T7) | `--perf=12` at six viewpoints with `--start-at=X,Z,K`: the hall floor, the bridge, the trading floor, the archives, the rotunda, the east terrace. Once with vsync on, once with the vsync-off profile |
| Draw calls | ≤ 1,100 at the worst viewpoint (greybox); ≤ 1,500 on Low after art. **Reported, not gating (owner, 2026-12-02)** | the same captures |
| Nodes | ≤ 4,500 total. **Reported, not gating (owner, 2026-12-02)** | `--perf` prints nodes |
| Level build | ≤ 2 s on the dev machine (**reported, not gating, owner 2026-12-02; the floor is a load under about 5 s**), no orphan nodes, no leak over 12 swaps | a build timer in the log; the `level_soak` scenario with the Grand Bank in its cycle |
| Memory | ≤ 400 MB RAM greybox (today 111 MB); the 2 GB ceiling stands | `--perf` |
| Network | ≤ 64 kbit/s host to client | Godot's network profiler in a two-instance run; a number in the PR |

`tools/bench.sh` gets the Grand Bank as a target in stage 1, so every later stage is compared with the one before.

**T7 (frame pacing) is unresolved** and is not this map's to fix, but this map is where it would hurt most. Stage 0 measures the shell with vsync off; if the frame is still about 2 ms of work, T7 remains a pacing problem and the map doesn't make it worse.

### Risks, and what to prototype first

| # | Risk | Likelihood | Prototype or mitigation |
|---|---|---|---|
| 1 | **The navmesh bake** for five storeys and 10,500 m² is slow, or regions don't join at stairs | high | **Stage 0, first.** Slabs, walls and stairs only; bake per district; walk a guard from the roof to the vault |
| 2 | **Node and draw-call counts** blow the budget in the atrium | medium | Stage 0 measures the shell from the bridge with the merged-collider wall builder |
| 3 | **15 minutes isn't fun**: too much walking, or the early alarm ends most runs | medium | `--dev-walk-run` in stage 1 gives the arithmetic; a human playtest on the grey shell with gates in stage 2, before any dressing. Sizes are cheap to change until stage 5 |
| 4 | **Players get lost** | medium | The same stage 2 playtest: ask each player to point at the street |
| 5 | **Scope**: about 5,000 lines of level script and 12 set-piece scripts | high | The stages are mergeable alone. The must-ship set is eight set pieces. The map is playable after stage 3 |
| 6 | **The hoist** (host-moved loot between storeys) desyncs | low | Loot only; reuse `HandTruck`'s parked-position sync |
| 7 | **Solo** can't finish | medium | The solo scripted run in stage 6 must reach the score line; crew-size scaling is data |
| 8 | **Steam Deck**: 30 NPCs and three storeys of atrium on a handheld | medium | Unknown until measured. If it fails: the population scales down by a graphics setting before the map shrinks |
| 9 | **New rules** (the banking run, the Clink, the bank clock) are system changes hiding in a level spec | medium | Each gets its own short spec and PR, and the map works without each: no banking run means today's rules; no Clink means today's cuffs; no clock means the police timer only |
| 10 | **In-flight features move**: #330 and #331 are open; two branches are unpushed | medium | Nothing here depends on their internals, only on their events and metrics. Re-read them at stages 2 and 4 |

---

## 9. The staged build

Each stage is one or a few PRs, mergeable alone, with `tools/check.sh` printing `CHECK PASSED`. Until stage 6 the level is reachable only with `--level=grand_bank`; the job board doesn't list it.

### Stage 0: the measuring prototype (a draft PR; may be thrown away)

- **Build:** the room table, slabs, outer and room walls (merged colliders), the two stairwells. No doors, no NPCs.
- **Accept:**
  - Bake time and node count are measured and written into `docs/PERFORMANCE.md`.
  - A test guard paths from the roof to the lower lobby.
  - The bridge viewpoint is under 1,100 draw calls with batching on.
- **Verify:** headless `--perf`; one windowed capture.
- **Gate:** if the bake is over 5 s or the nodes over 6,000, stop and re-plan section 8 before stage 1.
- **Result (2026-12-01): go.** The bake took 94 ms (47 zones), the level has 1,107 nodes, and every pair of storeys joins. The worst viewpoint has 613 draw calls and the bridge 211–543. The van-to-vault shortest path is 114.8 m. Full numbers are in `docs/PERFORMANCE.md`, "Grand Bank stage 0". Stage 0 changed the plan in three places:
  - **The vault stair turns.** It now runs along x, from (1, B1, −44) down west to (−5, B2, −44). As drawn, from (−5, −41) to (−5, −47), each end was 0.85 m from a wall, too little to turn onto: no path used it.
  - **The teller gates are 1.8 m, at x ±10.8.** At 1.2 m no guard can path through them. A player still vaults the counter.
  - **The 135 m is really 115–124 m.** The shortest path, through the security lobby and Stair B, is 114.8 m. The main route through the cash office is 123.9 m. Before stage 1, either accept about 120 m (about 27 s at a walk), or lengthen the deep end, for instance by moving the day gate or the vault stair further from the core. Stage 1's "125–145 m" check needs the same decision.

### Stage 1: the shell and circulation

- **Build:** every room, door gap, stair, ladder, chute, drop, vent and outdoor lane; `ground()`; `approaches()` with the 12 ways in, gates as plain placeholders; district boxes; `--start-at=X,Z,K`; `--dev-walk-run`.
- **Accept:**
  - `test_grand_bank_rooms.gd`: the rooms tile every storey with no gap or overlap, and the areas match section 2 within 2 %.
  - `test_map_approaches.gd` passes for `grand_bank` on seeds 0, 1 and 2.
  - Every storey joins the next in at least four places (a test over the links table).
  - The cover rule and the bolt-hole rule hold (a test samples the main routes).
  - `--dev-walk-run` prints the shortest van-to-vault path as 125–145 m and each approach's time.
- **Verify:** `--dev-route-run --level=grand_bank` on seeds 0, 1, 2 and 7 prints `12/12 ways in clear`; six windowed screenshots, one per storey.
- **Result (2026-12-01, #351):** built; `12/12 ways in clear` on seeds 0, 1, 2 and 7; the shortest van-to-vault walk is **120.4 m** on seed 0 and **124.9 m** on its mirror (27–28 s at a walk), inside the owner's 115–145 m. Measurements are in `docs/PERFORMANCE.md`, "Grand Bank stage 1". What stage 1 changed in the plan, and what it leaves for later:
  - **The vault stair turned round** again: its top is at the west end of the vault lobby (−6, B1, −45) and it goes down eastwards to (0, B2, −45). From the day gate you now cross the lobby first. That alone moved the shortest walk from 114.8 m to 120–125 m.
  - **The secretary-to-president door is at x 13, not 16:** at 16 it opened straight onto the railing of the president's stair.
  - **The president's stair** runs along x inside its own small lobby (PST, x 14..22, z −12..−9) carved from the private banking lounge; its foot door opens from the stair side only. The east corridor's door into the lounge was dropped (it would have led into that lobby).
  - **The bridge** has 2 m openings at both ends (stage 0 had walled it off from the gallery), and the cold store a door from the stores.
  - **The tunnel's stairs** are two flights with a landing under the pavement (B2 → B1 → the kiosk at (−21, 2)); a single 12 m flight had no headroom under the cellar.
  - **The janitor's vent to the cash office is not built:** a floor duct would cut the core corridor in two. Stage 2 decides it (an overhead duct with a ladder, or a different room). The laundry vent and the cart hatch's crawl are built.
  - **Gates are placeholders** built from existing obstacles: a chained gate where the spec has lockpicks or a chain, a keycard door where it has a card, the roll-up door, hatches, the drill's thin wall, skylight glass for windows and terrace doors, and a new push-bar door for the shortcuts that open from inside. Every door in the outer walls is public or gated (a test). The staff line inside (layer 1) and the vault's layers (2–6) are still open gaps: stage 2.
  - **Ladders** are climb volumes (`Ladder`): W up, S down at 2 m/s, hands free of loot (a tool rides in a pocket), only when facing the rungs. The dumbwaiter and the mail chute are shells; stage 2 makes them carry bags. The hoist's doors have a chained placeholder until its platform exists.
  - **`--start-at=X,Z,K`** wasn't added: the existing `--start-at=X,Y,Z` takes the floor height (Y = 3.7 × K).
  - **Not tested yet:** the cover rule and the bolt-hole rule (they need guards: stage 3).

### Stage 2: the vault layers, the loot and the job

- **Build:** the six layers with every answer; the bank clock and the time-lock gate; the man-trap; the vault door and wheel; the cage and the cart; the hoist and dumbwaiter; all loot; the six jobs; `Level.pacing()` and the fixed score line; `layer_routes()`.
- **Accept:**
  - `test_grand_bank_layers.gd`: for each layer, each answer alone opens it.
  - Every gate that can shut has an inside release (the soft-lock test).
  - All six jobs are reachable by at least two approaches.
  - The job board's small maps are unchanged (their tests pass untouched).
- **Verify:** `--dev-tools-run --level=grand_bank` plays one answer per layer to the vault and out by the hoist, and prints the take; `--dev-job-run` covers the six jobs. Then **the first human playtest**, on the grey shell: timed, with the "point at the street" question. Record it in `docs/PLAYTEST_REPORT.md`.
- **Result (2026-12-01, #352):** built. `--dev-tools-run --level=grand_bank` opens one answer per layer and comes out by the hoist with six bars, `take=$30000` against the solo line of $15,000, on seeds 0, 1 and 2; `--dev-job-run` does 6/6 jobs on seeds 0 and 1; `--dev-route-run` gives 12/12 ways in and 19/19 layer answers on seeds 0, 1, 2 and 7. Measurements are in `docs/PERFORMANCE.md`, "Grand Bank stage 2". The human playtest is a checklist in `docs/PLAYTEST_REPORT.md`, **pending: human**. Each layer's answers and where they live:

  | # | Layer (script) | Tool | Social | Physical or goofy |
  |---|---|---|---|---|
  | 1 | Staff line: 8 `GBDoor`s (the two teller gates are counter-high) | lockpicks (pins), a cloned card; force, loud | the head teller (a placed stand-in keyholder) opens the east teller gate; `open_for_staff()` swings a door open behind staff for 3 s (**stage 3** calls it) | the janitor's vent (below); vault the counter; drop from the mezzanine onto it |
  | 2 | Day gate (`GBDoor`, steel: no forcing) | the checkpoint terminal's laptop; lockpicks | frisk the checkpoint guard (a placed stand-in) for the day-gate key; the branch manager's walk (**stage 3**: `open_by_keyholder` is there and tested) | the laundry vent; Stair A's chain, the hoist shaft, the tunnel |
  | 3 | Time-lock gate (`TimeLockGate`, `BankClock`) | the controller's laptop (server room); the thermal charge on its lock box (`TimeLockCharge`); the drill (DrillHeat) | its schedule (the `timelock` choice), shown on 10 wall clocks | wind the master clock (`MasterClock`); the hoist shaft, then the inside release |
  | 4 | Man-trap (`ManTrap`, two `ManTrapDoor`s) | its panel with the jammer or the laptop: both doors 60 s | a staff badge cycles it one at a time (the rule is here; the badge's owner is **stage 3**); a hand on the booth's override (`ManTrapOverride`); the held-up booth guard (**stage 3** calls `set_guard_override`) | the cart hatch's crawl past a blinking laser (`BlinkingLaser`); the booth's back door, opened from inside |
  | 5 | Vault door (`GBVaultDoor`) by the `vault_lock` choice | the dial by ear (`VaultDial`, SafeEar); the thermal lock (`VaultThermalLock`, DrillHeat); two keys turned within 3.5 s (`VaultKeyhole`) | the branch manager knows the combination and the president carries a key (**stage 3**; until then the president's key is a stand-in in his desk drawer, the cabinet's in the armoury or the company secretary's office) | the wheel (`VaultWheel`): 4 s with two, 12 s and clanking alone; the spur's drill wall from the tunnel |
  | 6 | Bullion cage (`BullionCage`) | bolt cutters | the vault clerk's key, on a hook in the counting room | a bar out through the bars, one at a time (`CageSlot`) |

  What stage 2 decided, and changed in the plan:
  - **The janitor's vent** is a floor-level crawl from the loans hall (public) under the west corridor's wall (x −14, z −24), behind the janitor's cart, not a duct to the cash office: no corridor is cut in two.
  - **The control booth is on the inside.** A new door joins it to the rotunda (x −5, z −32), kept off the guards' navmesh (`no_nav`), so "the booth's back door, if someone inside opens it" is a way round the man-trap only once someone is through. The back door no longer takes a key card from Stair A.
  - **The spur's thick wall** has its door gap and a `DrillWall` (x −8, z −14). The `tunnel` choice (collapsed) is stage 6's.
  - **The crew's keyring** (`GBKeyring`): keys and badges are the crew's once anyone takes one, not an inventory item. Nothing to drop, hand over or lose with a disconnect.
  - **The bank clock's face:** minutes 0–12 are the bank's last 15 (4:45 to 5:00), then a minute is a minute (5:04 at minute 16), as the table in section 4 has it. The closing and night phases are computed and announced (`bank_phase`); what changes at them (customers leave, night guards) is stage 3's.
  - **Winding the master clock** opens a 45 s window now and brings closing time 3 minutes sooner; the guards' reaction is stage 3's.
  - **The cart** is a `HandTruck` with a load bed: six bars (or cash, coin or counted notes; never the statue or the painting), secured when wheeled into the green zone; it counts as one occupant in the man-trap and rides the hoist.
  - **The hoist and the dumbwaiter** are one `LootLift`: the hoist's car is a real platform (it waits while anyone is on it or under it), the dumbwaiter's is a closed column (one bag, never gold).
  - **Deposit boxes** are four banks of three boxes (`DepositBank`: lockpicks, or the drill, loud) until stage 4's roulette.
  - **Pacing** (`Level.pacing()`, `Pacing`): the police 240/180/140 s, the assault 150/120/90 s, waves every 30 s with at most 8 officers standing, the score line $15,000 / $20,000 / $25,000 by crew size, a $4,000 job bonus, full pay from 360 s. Every small map returns `{}` and plays as before.
  - **Draw calls:** nothing culls through floors yet, so stage 2's meshes are hidden on storeys the camera can't see into (`GBStoreyCull`) and drawn within 36 m (loot within 28 m, without shadows). Stage 3's district visibility replaces this.
  - **Waiting on stage 3:** the branch manager (the day gate, the combination), the staff who swing doors open and carry badges, the booth guard, the president (his key, the signet stamp off him), the vault clerk, the guards' reaction to the master clock, closing time's crowd and night guards. Each one's rule has its hook and a test with a stand-in.

### Stage 2b: the silhouette (#373)

- **Build:** the addendum [`2026-12-01-grand-bank-silhouette.md`](2026-12-01-grand-bank-silhouette.md): the outline (G, 1, 2), the courts and the yard, the round rotunda, the pavilion, the domes, the walkable humps, the screen wall and the colonnade; the moved ways in.
- **Accept:** its section 8.
- **Result (2026-12-01):** built, bolder than the addendum (69.5 % of the outline axis-aligned, not 79.4 %). Its section 11 has the outline, the design calls, what was left out, and the QA fixes; `docs/PERFORMANCE.md`, "Grand Bank stage 2b", has the numbers.

### Stage 3: population, patrols and the alarm

- **Build:** guards, staff, customers, cameras, keyholders; cross-storey patrols; shift change; NPC sleep on rails; district visibility and network relevance; police entries, waves and the cap; the false-alarm desk; civilians evacuating; crew-size scaling.
- **Accept:**
  - Host simulation ≤ 4 ms idle on Hard with four peers; ≤ 6 ms in the assault.
  - No guard is stuck for more than 3 s in a 10-minute soak (the F3 overlay's stuck flags).
  - A sleeping NPC wakes within one tick of a player entering the next district (a test).
  - The NPC count never exceeds the budget on any seed 0–20 (a test).
- **Verify:** `--dev-stealth-run` and `--dev-assault-run` on the Grand Bank; `tools/session_check.sh` with it as the target; `tools/bench.sh`.

- **Result (2026-12-01, #353):** built. Measurements are in `docs/PERFORMANCE.md`, "Grand Bank stage 3". What was built and what it decided:
  - **District visibility (`GBDistricts`)** replaces 2b's storey cull. What sees what is *derived* from the room plan, not a hand-written table, so it can't drift: an area (a district on a storey, or outside) sees its neighbours on its storey, the storey above or below through any hole in a floor, and the atrium and courts as open columns. Every mesh, label and fixed light is tagged with every area it touches (a wall belongs to both sides). Batches group one area's meshes per material over 64 m cells; indoor batches cast no sun shadow (the roof's covers them); NPC bodies cast none and are drawn within 30 m; only the two guard torches nearest the camera cast shadows. The worst viewpoint fell from 1,095 to 798 draw calls before the NPCs and is 961 with them.
  - **NPC sleep and network relevance** share the areas. An NPC whose area no player can see sleeps: a guard walks his patrol's navmesh path 4 times a second with no agent or sight checks, a calm civilian stands still. A player coming into sight of it, a noise or anything on its mind wakes it in the same tick, and a body keeps its district awake so guards still find it. NPC synchronizers send only to peers within one hop of what they can see; a client hides an NPC it hasn't heard about for a second.
  - **The population (`GBPopulation`)** is section 6's table with one change: **the cook stays home**, because the table's 13 guards + 12 staff + 6 customers is 31, one over the budget. The president is in on Hard, on half the seeds (Normal would be 31). Hard's trader and one customer stay home, as the spec says. The branch manager is a keyholder in his office: walk him to the day gate, or on a dial night to the vault door. The vault clerk carries the cage key (the hook in the counting room stays as a spare), the plant engineer a staff badge, the president his vault key and the signet stamp when it's the job. Customers and above-ground staff evacuate at the alarm. G3, G5 and G8 cross storeys as specified; **G12 stays below the day gate** (lower lobby, plant, pump room, up the vault stair to the vault lobby): QA found that a rover through the day gate swung it open for anyone waiting. **G8 walks the gallery's south loop and the bridge**: the gallery's drops onto the mezzanine cut its sides too narrow for a guard. The roof leg for G8 isn't built.
  - **Staff swing doors** are the staff line's eight doors only; the day gate never swings for anyone.
  - **The alarm:** five police entries (the cafe, reception, the staff entrance, the dock, the mail room; the helipad too on Hard). The waves and the cap were stage 2's pacing. **The false-alarm desk** (`FalseAlarmDesk`, the control room): within 40 s of the alarm a 4 s hold calls it off (heist's own `cancel_alarm`), once a run, and the guards notice 1.5 times as fast for 60 s after (`Level.guard_focus`). **The operator is the cameras' brain:** with him out cold, tied or held up a camera beeps and records but never calls it in. The cameras' panel (the laptop, as on the bank) is on the control room's wall.
  - **What's restricted** comes from the room plan: the halls, the cafe, the ATM lobby, the loans hall, safe-deposit reception and its hall, the mezzanine, the pavilion and the private banking lounge are public until the night phase; everything else is staff only.
  - **The Clink (`GBClink`):** 2.5 s after the cuffs close, a caught player is in the Clink (first floor, security wing) and waits there in cuffs. A friend breaks them out through its door off the east corridor (lockpicks, or forced) or its barred window from Staff Court's balcony (bolt cutters), and frees them as anywhere else. Solo, a catch still ends the heist. Nobody frees anyone through a floor.
  - **Staff Court is 6 × 9 m**, grown north into the car bay; the Clink's window, the bay door and the east terrace's roof ladder moved with it. G is 2,405 m², 10.5 % under stage 1's 2,688 m², just past the 10 % the rooms test allowed; that test now allows G 11 % (the owner asked for the wider court).
  - **The name:** "First National Bank" is the name of real banks; the Grand Bank is now **The Prosperous & Unassailable Bank: Head Office**, on the frieze in two lines. The small bank keeps its name for now (out of stage 3's scope).
  - **The shift change:** at minute 5 or 7 by seed, the desk guard and the checkpoint guard walk up to the guards' break room for 40 s, then back. The spec's "two others walk back" isn't built.
  - **Not built:** the plant room's camera breaker, the night guards' cross-storey rounds, district alarm boxes, a guard walking the caught to the Clink (they just arrive), and the 64 kbit/s network measurement.

### Stage 4: the set pieces (one PR each)

- **Build, in this order:** the revolving door (with the statue from #331 placed), the tubes, the vault wheel, deposit-box roulette, the master clock, the conveyor, the polisher, the chandelier; then the four after the must-ship set.
- **Accept, for each:** a GUT test of its rules; host-authoritative with a two-instance run where both logs agree; its blooper event fires; it is usable by anyone and can't soft-lock the heist; its text is through `tr()` and `extract.py` has been run.
- **Verify:** a `--dev-setpiece-run=ID` per piece, in the style of `--dev-statue-run`; a windowed screenshot each; the independent QA review.
- **Result (2026-12-02, #354):** built, in one branch rather than one PR each. The owner ordered targeted testing only until stage 6: no full `check.sh`, no playtests and no QA pass. Each piece is its own script under `scripts/levels/grand_bank/` and is built by `GBSetPieces`. Its hooks are one line each in `GrandBankLevel`, `heist.make_noise`, `guard.can_spot` and `SlipTrip`. Measurements are in `docs/PERFORMANCE.md`, "Grand Bank stage 4".

  | # | Set piece | Script | Status |
  |---|---|---|---|
  | 1 | The revolving door | `RevolvingDoor` | Built: one per quarter; a sprinter spins it, and the next one in is flung out the far side; two to a quarter, or the statue or the painting, jams it for 5 s (9 m). The wings are glass you clip while it turns and are solid only while jammed. A wide thing jams it folded, so the statue still gets out (K34) |
  | 2 | The pneumatic tubes | `TubeNetwork` | Built: six stations and the Exchange's dial beside the Codex dispatch. Light loot rides a brass capsule across the atrium in a glass pipe, at 12 m/s, and lands with a thunk (5 m). `tube_wrong_room` fires if the dial turned in flight or the capsule lands by a guard. The trading floor's station is on its north wall, because the west wall is the 2b outline |
  | 3 | The floor polisher | `FloorPolisher` | Built: it drags the holder at 3.5 m/s, steering late with a wobble. Its drone covers noises of 9 m or less within 8 m (`masks_noise`). The wet trail lasts 20 s: sprinting players slip through SlipTrip (`slipped`), and running guards slip too. Let go and it runs away for 20 s. **Parked in the hall's north-west corner, not the janitor's closet**: nobody would find it there |
  | 4 | The mail conveyor | `MailConveyor` | Built: loot and crouched players ride out through a new crawl flap in the mail room's west wall (`mail_flap`, a push-bar flap that opens from inside) into a wire cage tight to the wall, clear of the kitchen way in's lane. The wall switch reverses it; three arrivals in 1.5 s jam it with a bell (9 m, `conveyor_jammed`) |
  | 5 | The vault wheel | `VaultWheel`, `GBVaultDoor` | Checked: the handles are 2.4 m apart, 4 s with two, 12 s and clanking (12 m) alone. **Added** the 3 m sweep into the vault that shoves whoever stands in it (`door_bonk`) |
  | 6 | The chandelier | `Chandelier` | Built: it hangs at (0, -15.5), south of the owner's Codex chandelier under the bridge. Hold E at the bridge's rail to leap on (no geometry change: the rail is higher than a jump). More than 3 s on it, or a second person, and it falls into the hall: 18 m of noise, a 2.2 m stun for players, guards and civilians, and four $750 crystals that scatter. Once a heist |
  | 7 | Deposit-box roulette | `DepositRoulette` | Built: it replaces stage 2's four banks (`DepositBank` is gone). Forty boxes are rolled from the layout seed: 8 cash ($500–$4,000), 16 junk, 8 dye packs (guards see you from twice as far for 60 s) and 8 bells (12 m). Lockpicks take 4 s, the drill 6 s (9 m). The clerk's ledger is a 2 s read on a lectern; it stars the three richest boxes. Junk, dye packs and bells show a label in the open box |
  | 8 | The master clock | `MasterClock` | Checked. **Added** the guards' reaction: a guard who can see you as it's wound warns at once, and every guard is 1.5 times as sharp for 60 s (`guard_focus`). Looking at a clock specifically isn't modelled |
  | 9 | The man-trap | `ManTrap` | Checked: two people in it and neither door opens, with a buzzer (6 m, `mantrap_squeezed`) |
  | 10 | The cash hoist | `LootLift` | Checked. **Added** `hoist_stolen`: the car leaves loaded, called from another storey |
  | 11 | The walk-in freezer | `WalkInFreezer` | Built: the cold store's door is propped open. From outside you can shut and latch it, or unlatch it. A guard shut in is out of the run (out cold for the rules) and thumps (4 m). A friend shut in gets a frosted view, and the latch rattles loose after 45 s, so nobody is shut in for good |
  | 12 | The sign | `RoofSign` | Built: "PROSPEROUS BANK" in 14 letters on the belvedere's south parapet. Each one shoves off into the street (15 m); civilians nearby turn to look. The reel says what it reads now |
  | - | Smaller gags | `GBGags` | Built: the metal detector (a carried tool beeps, 6 m), the ATM (one thump in three pays $200, three times at most, otherwise a chirp), the boardroom table (pointing at the front terrace door, south of the room's way across), the grand piano (8 m), the rolling archive stacks (crank an aisle shut on yourself: hidden), the laundry cart (climb in: hidden while you stay) |

  Every event has an `Sfx` entry, using placeholder sounds, and a blooper reel line. The reel tells the first junk found ("Bo found false teeth in a deposit box.") and the sign ("The sign now says: PROS    US BANK"). The loot total is now the spec's $156,000 − $12,000 (the old boxes) + the roulette's cash by seed + $3,600. **Not done:** a two-instance run (`--dev-setpiece-run` is host-only and drives the two-person moments through the rules); the independent QA review; human playtests. Known issues K34–K39.

### Stage 5: dressing

- **Build:** `grand_bank_architecture.gd` with the Arch kit: the portico and facade, the hall's marble and columns, the dome, palettes and colour bands by district, signage and directory boards, furniture and knock-over props, the street. `docs/ASSET_MANIFEST.md` gets the kit list below.
- **Accept:**
  - Solids stay off every way in, patrol, spawn, the van and the rack (a test like `test_bank_arch.gd`).
  - ≤ 1,100 draw calls at the worst viewpoint; 60 fps and a 1 % low no worse than the small bank at all six viewpoints.
  - Every district can be told from the next in a screenshot with no labels.
- **Verify:** six windowed `--perf=12` captures with vsync on and off; screenshots in the PR.
- **Result (2026-12-02, #355):** built on the stage 4 branch. The owner ordered targeted testing only until stage 6 (no `check.sh`, playtests or QA pass). Numbers are in `docs/PERFORMANCE.md`, "Grand Bank stage 5".
  - **`GBDressing`** (`gb_dressing.gd`) and **`GBFurniture`** (`gb_furniture.gd`) build it, with one hook in `GrandBankLevel.build_target`. Everything is data: `ITEMS` (192 pieces of furniture), `PROPS` (46 knock-over props), `SIGNS` (24 door plaques) and `BOARDS` (5 directory boards).
  - **Colour bands:** every district from D2 to D13 gets a dado, a rail and a frieze band in its colour on every wall of its rooms. The hall and the teller line keep the pack's trim. Thin quads go only where a wall really stands, so doorways stay clear, and the frieze band runs over the lintels.
  - **Furniture:** 56 kinds in a 16-colour shared palette.
    - Each kind is triangulated once and moved into place, so the whole build takes about 70 ms.
    - It is batched per district and storey, so it adds about 130 batches and no node per piece.
    - Solid kinds get one box collider each, in a body per district and storey. The navmesh bakes round them, and `GBColliderFold` folds them like the shell.
    - Rooms that were bare now have furniture. The mail room has parcel shelving and a sorting table. The canteen has a kitchen, tables and a vending machine. The cash office has desks and filing. The trading floor has desk pairs and ticker boards. The Tube Exchange has the telephone frame. The control room has consoles and a monitor wall. The archives have back-to-back ledger stacks. The counting room has tables and a cash cage. The vault has pallets under the bags and two cash cages. The plant room has boilers and a generator.
  - **Throwables (section 5):** every guard waypoint has a knock-over prop within 12 m on its storey. The props are bins, plants, chairs, mugs, a stapler, parcels, paint tins, a vending machine, trolleys, a globe and coffee sacks. Each is a Prop with its PropItem, has no shadow and is drawn within 30 m. Coin sacks and cash bags stay throwable as before.
  - **Stage 4's placeholders:**
    - **The chandelier:** the texture pack's chandelier is the one you ride and drop. `Chandelier` wears its tiers, bands and rods. Its light rides down with it and goes out when it lands. The fixed copy under the bridge is gone.
    - **The deposit wall:** it is one dark casing of brass boxes. The forty that open are polished, and about 110 that don't have keyholes and number tabs. The gaps between the banks are solid.
    - **The other three:** the revolving door has brass frames, the polisher a round red housing, and the conveyor slats and hazard stripes.
    - No rule changed.
  - **Cuts and limits:**
    - The pallet store and most of the bay stay bare. The angled north-east wall leaves them little room, and GuardBay walks through them.
    - The secretary has no desk, because she wanders where it would stand.
    - Three planned hall-door plaques were dropped because the pack already labels those doors.
    - Nodes are now 4,407 of 4,500 (K40).

### The polish pass (2026-12-02, gb-polish)

- **The owner lifted the caps** ("No limits are needed, build it as grand as you'd like"): nodes, draw calls and build time are reported, not gating (section 8's table). The floor is about 60 fps at the worst viewpoint, a load under about 5 s, and about 30 NPCs.
- **Cut for budget before, and restored:** draw ranges (props 30 → 60 m, room signs 22 → 40, plaques 30 → 55, loot 28 → 45, the layers' machines 36 → 60, NPC bodies 30 → 50); no ceiling fittings and one or two lights in the whole interior (now fittings in every room and 214 district lights); bare walls and corners (now wall dressing and corner pieces); plain columns (now fluted Ionic); the atrium's steel railings (now balustrades); an empty street. Shadows stay off indoors (the roof's shadow covers everything there); the street's cars and lamps cast them.
- **Built:** `GBPolish`, `GBPolishKit`, `GBGrandHall`, `GBStreet` (one hook in `GrandBankLevel.build_target`). Numbers: `docs/PERFORMANCE.md`, "Grand Bank polish pass".
- **Round two (the owner's review):** `GBPolishRooms` fills the rooms' middles: islands under the navmesh region, a metre from every other solid, clear of every route, job way, person and interactable. Corridors, the hall, the galleries and the security lobby are walkways and stay open, and so do the parts of rooms a way in, a patrol or a job crosses (the trading floor's middle).
- **Left alone:** the vault (D12) and its dressing, the seeded variation, nights, tuning, payouts and the launch list (stage 6's). The curved and angled walls (the cafe's round corner, the north-east wall) get no wall dressing: the wall runs are axis-aligned.

### Stage 6: variation, nights, tuning, and the swap

- **Build:** every `choice()` in section 7; the eight nights; the banking run and the Clink (each behind its own spec and PR); payout numbers with progression-balance; `--dev-grand-run` (a scripted full run at real walking speeds); the Grand Bank on the job board; the small bank's fate (section 10).
- **Accept:**
  - Route runs pass on seeds 0–20.
  - `--dev-grand-run` finishes a three-bot run in 13–17 minutes with the score line met, and a solo run meets the solo line.
  - No approach is used by more than 40 % of twenty bot runs across seeds (the "one dominant route" anti-goal).
  - Two human playtests with 3–4 players: the median successful run is 12–18 minutes, and each produced at least one reel moment from a set piece.
- **Verify:** `tools/playtest.sh` with new scenarios (`grand_quiet`, `grand_loud`, `grand_solo`); `tools/release_check.sh` on an exported build; `docs/QUALITY_SCORECARD.md` updated.
- **Result (2026-12-03, #356):** built on the stage 5 branch, targeted tests only (the coordinator moved the full test to the "grand pass" after stage 6). Numbers are in `docs/PERFORMANCE.md`, "Grand Bank stage 6".
  - **The owner lifted the caps** mid-stage ("No limits are needed, build it as grand as you'd like"): no node, draw-call or build budget; the floor is about 60 fps and a load under about 5 s. Measured: 60 fps, 1 % low 60 at the worst viewpoint; the build 1.4 s (it was 2.1 s: the batcher no longer reads meshes back from the GPU).
  - **Variation** (`GBVariants`): `reno` (3), `shortcuts` (20), `tunnel` (2), `tubes` (2), `cams_down` (6), `shift` (2), with stage 2–3's `vault_lock`, `timelock`, `cash`, `second_key`, `lane_guard`, `shift_change` and `president`. Seeds 0 and 1 are option 0 of everything; odd seeds mirror (the deposit boxes now roll from the seed's even twin too). **Decided:** the scaffolding stays in the west alley on every layout (two ways in climb it); the renovation moves its hole, a tarp (the control room's skylight, open and quiet) and a stud wall (the deposit hall into the counting room: `StudWall`, kicked in) instead. The brief names the vault door, the time lock and the renovation.
  - **The eight nights** (`nights/`, through `bank_nights.gd`): all of section 6's, each moving people the map already has rather than adding them (K44). Seeds 0 and 1 have none; `--night=ID` forces one.
  - **Tuning:** the score line, job bonus and full-pay time as stage 2 set them; a **$50,000 cap** for the Head Office (the small maps keep $25,000). A careful three-player run takes about $90,000 (the vault) in 10–11 minutes of walking and carrying, so about $30,000 a player plus the quiet bonus: under the old cap it would have paid about the same per hour as the Branch Office.
  - **`--dev-grand-run[=CREW]`:** three bots finish in **10:35–10:43** with the line met on layouts 0, 4 and 6; solo meets the solo line in 7:04–8:30. Under the 13–17 minutes: the run has no waiting or hiding (guards parked; the spec's 150 s), and three empty the vault before closing. **Not met as written.**
  - **One dominant route: met, at the limit.** At first the planner picked the deposit appointment on 17 of 20 layouts. Its grille did lead into the archives, as section 3 says, but the archives were an open, unwatched walk to the core, and the grille was free. Now the grille is "the clerk (chat)" as section 3 has it (`AppointmentGrille`: a customer waits 12 s to be signed in; masked, bolt cutters or force as before) and a camera watches the archives (`CamArchives`, the map's 15th). Over 20 layouts: the tunnel 8 (40 %), the front 5, the appointment 4, the kitchen 3. Route runs pass on seeds 0–20 after the change.
  - **The swap:** both banks on the launch board, the Head Office first; the small bank is "The Prosperous & Unassailable Bank: Branch Office" and the demo's only target; a session opens on the Branch Office. Tests that pinned the board, the order or the targets were updated, not loosened; the Head Office now meets every target's rules (it needed spawn points clear of its portico columns and a borrowed room tone).
  - **Scenarios:** `grand_quiet`, `grand_loud` and `grand_solo` pass (guards on hold in all three).
  - **The vault (D12)** dressed as the big moment: jade and brass, a coffered ceiling, drawer banks, the cage as bars with full gold shelving behind it, the round door's face and a stepped surround, plinths, pendant lamps.
  - **Not done:** the human playtests (a checklist in `docs/PLAYTEST_REPORT.md`, pending: human); `tools/release_check.sh` and the full test (the grand pass); the cover and bolt-hole rules re-measured with the furniture (K41).
- **Follow-ups (2026-12-03, owner's picks; one issue and PR each):**
  - **Guard routes (#429):** the patrols stage 3 left out: the operator leaves the monitors for a 35 s round every 3 minutes (nobody watches the cameras meanwhile), and the night guards' rounds cross storeys (A up to the mezzanine and back, B down to the lower ground). Every night's reposted rounds keep a navmesh path (a test). `--dev-grand-run` now plays against moving guards with a careful crew (waits, backs off, a coin, a stalk and a tie, then slips past; it counts close calls rather than being seen: K43). Measured, three bots: **12:41–13:08** on layouts 0, 2, 4, 6 (was 10:35–10:43 with the guards parked); solo 10:00–10:05. The one pacing lever used: the master clock opens the time lock 90 s after it's wound, not at once. The rest of the shortfall is the run's own stopping rule (line met and the bank closed at minute 12). Numbers: `docs/PERFORMANCE.md`, "Grand Bank guard routes". The human timed check is in `docs/PLAYTEST_REPORT.md`.
  - **The trading floor as a set piece (#430, `SellBell`):** its middle stays a walkway, so the walkway is the show. A stock ticker (fictional, goofy stocks) runs above the floor's ticker boards on the east and north walls; a brass SELL! bell hangs on the east wall, and anyone can ring it (0.6 s). The ring is loud (16 m: guards come to look at the bell) and sets off a 7 s stampede: six traders burst from the curved west side across the floor's lanes and back, shouting; anyone in a lane goes over once (a player stumbles and drops what they carry, a guard is shaken off his feet, a civilian tumbles). A 45 s cooldown. The traders are toon-kit stand-ins drawn by every peer from the synced ring time, so nothing is added to the NPC budget. Blooper lines: the ring, and whose stampede bowled whom. In `--dev-setpiece-run=bell` (and `all`: 12/12); the two-instance check agrees on the synced state.
  - **The curved and angled walls dressed (#431, `GBCurvedWalls`):** the polish pass and the colour bands only followed axis-aligned wall runs. Now every non-axis face of the outline (the round corner on G and 1, the chamfers, the 1:3 east side and the notch's cheek) and the drum round the atrium (the roof's ledge) get wainscot, dado rail, picture rail and frieze in the district's colours, as chords of at most 1 m on the face, and the mood's wall pieces, each flush on its own facet (pictures, sconces, posters, charts, extinguishers, a radiator under each on these outer walls, a noticeboard in the offices, a bench in the public rooms and on the drum ledge). Doors and windows in these walls (`GBShell.band_gaps`) and the drum's eight lunettes stay clear, and pieces keep clear of everything the polish pass placed. Benches are the only solids: each passes `GBPolish.clear` and has a collider under the navmesh region. Seed 0: 81 pieces and 158 band chords. Storey 2's outline is a parapet, so nothing goes there. The drum ledge also gets a deep skirting: the ledge's stone curb showed through between the wainscot's chords (review).
  - **The corner pieces in guard pathfinding (#432):** the polish pass's solid corner pieces now sit under the navmesh region like stage 5's furniture, so the bake carves them out and guards path round them instead of brushing them. With an agent's 0.5 m radius carved off both a piece and the far wall, a palm in a 2 m alcove (the boardroom's) left guards no way past and a guard-proof nook behind it, so rect sides under 3 m now get no corner piece: 158 pieces, was 166. Checked: the navmesh keeps an agent's radius off every piece (with the pieces outside it, 150 of the 166 had walkable navmesh right up against them or under them), every patrol leg has a path, the floor beside every piece joins its room's middle (two rooms are split by their furniture with or without the pieces: K49), and the walkability sweeps pass (ways in on seeds 0–20, layer answers and job routes).

**Rough size:** stage 0 is days; stages 1–3 are the bulk of the level script; stage 4 is twelve small features. The map is playable end to end after stage 3 and is already a better launch map than today's at that point.

---

## 10. Open questions for the owner

### Answered (owner, 2026-12-01)

1. **The size:** yes, about 7.4 times (around 10,500 m² indoors, five storeys, the vault six layers deep, 15-minute runs), as recommended.
2. **The small bank:** keep it as the five-minute quick job (the "Branch Office") and the demo's map. `bank` stays untouched; `grand_bank` is a separate target. Stage 6's swap therefore *adds* the Grand Bank to the job board beside it rather than replacing it.
3. **The banking run: no.** Don't design around paying out loot sent off mid-heist. Section 4's banking run is cut: the van stays a getaway, loot pays only when the crew gets away with it, and "not all or nothing" rests on the score line, the job and the Clink. The stashes stay (they hide loot; they don't bank it).
4. **The Clink: yes.** A cuffed player is hauled to the cell in the security wing, and friends (or, once, they themselves) can break them out (section 4).
5. **Testing:** full testing is on for every Grand Bank stage: `tools/check.sh` → `CHECK PASSED`, the full `tools/playtest.sh`, route runs on seeds 0, 1, 2 and 7 once a stage has ways in, and an independent qa-reviewer pass on the diff with its real findings fixed.

Still open: **Steam Deck** (question 5 below).

### As first asked

Only the ones that are yours.

1. **The size.** I recommend about 10,500 m² indoors (7.4 times today), not a literal 20 times, for the reasons in section 2. Is that the map you meant, if it plays as 15 minutes with the vault six layers deep?
2. **The small bank.** Keep it as a five-minute "Branch Office" quick job (and the demo's map), or retire it when the Grand Bank ships? I recommend keeping it: it's built, tested, and a good first heist. This also decides which bank the Next Fest demo uses.
3. **The banking run.** It changes a core rule: loot sent off in the van pays even if the crew is then busted. I think a 15-minute heist needs it. Yes or no?
4. **The Clink.** A cuffed player goes to a cell that friends (or, once, they themselves) can open, instead of sitting out the rest of the run. It softens being caught. Yes or no?
5. **Steam Deck.** Is "Deck Verified" still a launch requirement with this map as the only one? It sets how hard the 30-NPC budget is.

---

## Art and audio needed (for `docs/ASSET_MANIFEST.md` at stage 5)

Everything is greybox until then. Collision boxes don't change when art arrives.

| Asset | Where | Size | Notes |
|---|---|---|---|
| `kit_grand_facade`, `kit_grand_portico` | the south front, three storeys | 56 × 11.1 m | Classical stone; the existing bank palette |
| `prop_revolving_door` | (0, 0) | 3.2 m drum, four wings | Glass and brass; must read as "one at a time" |
| `kit_atrium_dome`, `prop_chandelier`, `prop_chandelier_fallen` | the atrium | dome 16 × 16 m; chandelier 3 m across | The landmark; a fallen version |
| `kit_teller_line`, `prop_teller_grille` | the hall | 20 m counter | |
| `prop_tube_station`, `kit_tube_pipe_glass`, `prop_tube_capsule`, `prop_tube_exchange_dial` | 7 stations and the atrium pipes | pipes 0.15 m | Capsules must be visible inside the glass |
| `prop_master_clock`, `prop_wall_clock_synced` | the mezzanine; every district | 1.6 m face; 0.45 m | Hands driven by the bank clock |
| `prop_floor_polisher`, wet-floor decal | hall | 0.6 × 1.1 × 0.6 m | |
| `prop_mail_conveyor`, `prop_mail_cage`, `prop_parcel` | the mail room and alley | 10 × 0.8 m belt | |
| `prop_vault_door_round`, `prop_vault_wheel`, `kit_vault_interior`, `prop_bullion_cage`, `prop_gold_bar`, `prop_bullion_cart` | B2 | door 3 m across | The prize; it should look worth six layers |
| `kit_mantrap`, `prop_timelock_gate` | B2 | 4 × 4 m; 3 m gate | A visible countdown on the gate |
| `prop_cash_hoist`, `prop_dumbwaiter` | three and four storeys | 2 × 2 m; 0.8 × 0.8 m | |
| `kit_deposit_boxes`, `prop_deposit_box_open`, junk items (false teeth, a sandwich) | the deposit hall | banks of 10 | |
| `prop_archive_stack_rolling` | archives | 1 × 2.4 × 6 m | With a crank wheel |
| `prop_walk_in_freezer`, `prop_laundry_cart`, `prop_laundry_chute_hatch` | B1 | | |
| `kit_scaffolding`, `prop_fire_escape`, `prop_subway_kiosk` | outdoors | two flights each | |
| `prop_sign_letter` (the bank's name) | the roof | 1.6 m letters | Each a separate piece |
| `kit_trading_floor`, `kit_boardroom`, `prop_grand_piano`, `prop_painting_large` | storeys 1 and 2 | | |
| `kit_plant_room`, `kit_old_tunnel` | B2 | | Brick, pipes, shallow water |
| `char_banker`, `char_president`, `char_archivist`, `char_janitor`, `char_night_guard`, `char_auditor` | NPCs | 1.7–1.8 m | Staff must read as key-card holders |
| Audio: revolving door (turn, jam), tube (send, travel, thunk), polisher drone, conveyor, hoist bell, vault wheel and door, chandelier (creak, fall), clock (tick, chime, wind), man-trap buzzer, closing-time chime, wading footsteps | | | Placeholders reuse existing clips until then |
