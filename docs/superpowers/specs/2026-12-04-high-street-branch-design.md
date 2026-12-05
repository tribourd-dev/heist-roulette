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
| Target run | ~5 min | **~9-10 min** | ~15 min |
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
      | front   |  tellers' line  |  grand stair  |  loans   | ALLEY   |
z  0  +--door---+--------- front door ---- revolving door -----+---------+
                               [statue]           [VAN]
```

- **Ground (G):** the hall (double height, the mezzanine round it upstairs), the tellers' line with its staff gate, loans, the café next door (front, kitchen, cellar stair), behind the tellers the staff corridor (lockers, break room, cash office), the antechamber at the back with the vault stair down, the yard and loading dock to the east, the alley.
- **First floor (1):** the mezzanine (public) over the hall; behind a staff door the manager's office, the records room, the security room (the tapes and the camera console), the meeting room; the light-well down to the antechamber.
- **B1, cash services:** the deposit hall (public by appointment), the counting room, the archive, the boiler room under the yard, the old coal tunnel from the café cellar, the checkpoint at the vault stair's foot.
- **B2, the vault level:** the vault lobby, the time-lock gate, the vault door, the vault (loot), the bullion cage, the deposit-box room.
- **Roof:** the skylight over the records room, the plant room, the alley fire escape down to the yard.

Intuitive by design: from the hall you can see every floor's edge (the atrium and the mezzanine); every stair is lit and signed (WorldSign storey signs); the vault stair is visible through the antechamber's glass door from the hall, so the goal is in sight from minute one and the effort is in the getting there.

## 3. The vault: four layers

| Layer | What | Answers (at least two each, every seed) |
|---|---|---|
| 1 | The staff side (the tellers' gate, the staff corridor door) | the head teller walked over; the staff badge (lockers); lockpicks |
| 2 | The checkpoint at the vault stair's foot (B1) | the day-gate key (the checkpoint guard, frisked); the appointment (the deposit hall's clerk); the cellar's coal tunnel round it |
| 3 | The time-lock gate (B2) | its window (wall clocks); the override code (cash office) keyed in at the security room's console; the drill, loud |
| 4 | The vault door | the combination (two digits upstairs + one in the records); the manager walked down; the thermal lock drilled |

Inside: cash on shelves, the bullion cage (bolt cutters or the counting room's key), the deposit boxes.

## 4. The three routes (picked on the van's route board, as on the Grand Bank)

Each 7-10 steps, prep on at least three storeys, two routes sharing at most 40 % of their steps.

- **The Customer (social):** walk in as customers -> read the staff rota in the break room -> the badge from the lockers -> the head teller opens the staff gate -> book a deposit viewing, the clerk walks you past the checkpoint -> the override code from the cash office -> key it in at the security console -> walk the manager to the vault -> the cage with the counting room's key -> out by the yard.
- **The Night Shift (quiet):** in by the café cellar's hatch -> crawl the old coal tunnel under the checkpoint -> the breaker in the plant room (cameras dark a minute) -> slip the time lock in its window -> two digits from the manager's desk and the records -> dial the vault -> bolt cutters from the boiler room -> bags up the dumbwaiter -> out by the back lane.
- **The Fire Drill (loud):** thermal charge on the yard gate -> pull the fire alarm (the staff file out to the street) -> jam the checkpoint -> drill the time-lock gate -> drill the vault door -> loot through the cage -> the news van out front takes a bag -> out by the alley.

Heisting for Dummies, the map item, the prep board and the route line work here as on the Grand Bank.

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

- A run takes 9-10 minutes for a crew of 3 bots on Normal, on seeds 0, 1, 2 and 7.
- `--dev-vault-route-run` prints `done: 3/3` on those seeds; every layer has two answers on seeds 0-19.
- The vault stair is visible from the hall; every storey has a sign at every stair; a new player reaches the vault lobby with the map item in under 3 minutes (playtest).
- Host frame cost with four players under the Grand Bank's; no floating text; `extract.py --check` passes.
- The Branch Office (`bank`) is unchanged: every scripted run on it still passes.
