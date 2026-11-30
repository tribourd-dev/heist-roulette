# Big maps, many ways in (2026-11-29)

## Intent

The owner asked for **large, intricate maps that can be played more than one way**, **at least 8 of them**, and one that pays **homage to a TV heist: two partners breaking into a chemical supply warehouse at night**, burning through the door's lock and wheeling a heavy drum out past the night watchman. (The owner clarified this is the earlier warehouse job, not the later train job.)

Today there are 4 targets, each about 30 × 22 m. Each is one building with essentially one route: the back door, then the tool gate, then the prize. Replayability comes from seeds, the saboteur and the job, not from the map. This spec makes the **map itself** the source of choice.

## Goals

- **8 heist targets:** the 4 existing ones, expanded, plus 4 new ones. The tutorial warehouse stays as it is.
- **At least 3 real approaches per map**, each a different *kind* of play:
  - **Quiet:** tools, vents, roofs, timing.
  - **Social:** casing unmasked, keyholders, frisking keycards, chatting NPCs up.
  - **Loud:** force, breach, hostages, the police assault.
- **At least 3 ways into the building or area besides the front door**, which approaches mix freely.
- **Size:** about 50–90 m across. At least two distinct areas: buildings, yards, a roof or an upper level. Routes loop rather than dead-end.
- **Verifiable:** every approach is declared in data (`approaches()`). A test proves each one is passable once its gates are open, and that no approach is blocked by another approach's gate.
- **Seeded variation:** each layout seed changes which approaches are easy. For example, a skylight may be welded shut, a vent guarded, or the loading dock busy.

## Non-goals

- New core systems where existing ones fit. The routes reuse tools, keyholders, keycard doors, chained gates, display cases, laser grids, safes, tapes, pay phones, takedowns, hostages and the job.
- ~~Full multi-storey interiors.~~ **Reversed in revision 2 (2026-11-30, owner):** maps may have several storeys, basements, atriums and balconies (below).
- Final art. Maps stay greybox; the asset manifest gets each map's kit list.

## Anti-goals (a failure even if it "works")

- **A maze for its own sake.** Every corridor exists for a route or a sightline. A new player can read where the prize is from the brief and the building's shape.
- **One dominant route.** If the bot or a playtest always picks the same approach, the map isn't done.
- **Real-world method.** No real procedures, drug chemistry or named real products. The homage map's cargo is a fictional compound, and its door charge has no recipe or real chemistry, and the comedic caper tone holds.
- **Copying the show.** The homage borrows the *shape* of the heist: two people, a night watchman, a burned-through lock, a heavy drum on a hand truck. It uses no names, characters, dialogue or likenesses.

## The building blocks (Level helpers, all mirrored like the rest)

| Block | What it is | Gate | Reuses |
|---|---|---|---|
| **Vent** `_add_vent(points, h=1.0)` | A duct you can only cross crouched: a 1.0 m ceiling the navmesh (agent height 1.75) can't enter, so guards never patrol it. Grates at both ends | Unscrew the grate: quiet hold E, no tool, 4 s. Leaves it open (visible to guards: suspicion if seen open) | `Obstacle` |
| **Stairs** `_add_stairs(from, to, width)` | Real ramps up to a roof or mezzanine; guards can walk them | — | box collision, navmesh |
| **Roof** `_add_roof(area)` | A walkable roof slab over a building (with collision), replacing the visual ceiling there | — | `_add_ceiling` skips roofed areas |
| **Skylight** `_add_skylight(id, center)` | A window in a roof: glass cutter (quiet) or smash (loud, alarm). Opens a drop into the room below (3.5 m, no damage) | glass cutter / force | `DisplayCase` pattern |
| **Service door** | A staff door opened by a frisked or cloned keycard, or forced loud | keycard | `KeycardDoor` |
| **Grate / fence** | Sewer grate, yard fence, back gate | bolt cutters / force | `ChainedGate` |
| **Breach wall** | A thin wall the thermal drill cuts through (loud-ish, slow), e.g. into a neighbour's shop | drill | new `DrillWall`, like `Safe` |
| **Second exit** `exits()` | Optional extra escape zones besides the van, e.g. the marina's speedboat. heist.gd treats any exit zone like the van zone | — | `VAN_ZONE` → `exit_zones()` |

**Ground and street:**
- `ground_size()` replaces the fixed 60 × 50 ground, so maps can be larger.
- The van and its street stay south (+z), as now, so every map starts the same way.

## Approaches as data

```gdscript
## Each: {id, name, kind ("quiet"|"social"|"loud"), entry: Vector3, path: [Vector3...],
##        gates: [interact ids], tools: [tool ids]} — points mirrored with _m().
func approaches() -> Array[Dictionary]
```

- **The brief board** lists the map's ways in by `name` ("ROOF — skylight over the vault"). Like today's brief, it never names the tool.
- **The test** (`test_map_approaches.gd`) runs for every map, layout seeds 0, 1 and 2, and every approach. It checks four things:
  - each gate in `gates` exists in `obstacles`;
  - the navmesh path, or the crouch path for vents, from the van to the prize via `path` is within slack once those gates open;
  - each approach's entry differs from the others;
  - each map has ≥3 approaches, covering quiet, social and loud.
- **The job** stays as it is. Its four positions should sit on different approaches where possible.
- **The `--dev-route-run=ID` flag** (host) teleports through the approach's points and opens its gates. It prints `[route] ID ok`, like the other dev runs.

## Revision 2 (2026-11-30): multi-storey, "as good as possible"

The owner asked for maps that are **way more intricate**: several storeys, any layout, procedural if that helps, "your absolute best".

**Decision: authored multi-storey layouts with seeded variation, not a procedural generator.** A generator makes buildings that read the same and are hard to prove fair. Instead, every map is hand-built across storeys, and each layout seed varies it:
- which route is open (a welded skylight, a busy dock);
- where the key rooms sit;
- the guard posts and patrol loops;
- the loot;
- which stairwell is locked.

`ApproachCheck` proves every way in on several seeds.

**Storeys:**
- **Height:** storey *k* has its floor at `k × STOREY_H` (3.7 m). Storey 0 is the street level, and basements are negative.
- **Floors:** upper floors and roofs are real slabs (`_slab`). The ground can have holes for stairs down (`ground_holes()`).
- **Building pieces:** walls, vents, lintels, drill walls, skylights, railings and ceilings all take a storey.
- **Ceilings:** a visual ceiling goes only where nothing is above.
- **Links between storeys:** stairs, stairwells, open atriums and drops.

**Gameplay is floor-aware** (the 2026-11-30 audit of single-storey assumptions). A shared `Storey.same(a, b)` rule applies throughout:
- Guards and civilians only catch, report to, or reach things on their own floor.
- Their sight cones have a vertical limit, so nobody sees straight up or down an atrium.
- Noises are muffled through floors (a much smaller radius).
- Lasers, hostage areas, restricted areas and footstep surfaces respect height.
- Dropped items land on the floor where they were dropped.
- NPCs have gravity.
- "Fell off the map" is measured from the map's own lowest floor.

**Quality bar for every map:**
- 2–4 storeys or levels, or for outdoor maps, terrain levels such as yards, gantries and roofs.
- At least 4 ways in across at least 2 storeys.
- Loops, not corridors: every floor connects to the next in two or more places.
- A landmark per floor: an atrium, a vault, a gallery.
- Sightlines you can learn.
- No dead space without a purpose.

## The eight targets

Footprints are rough; level scripts own the exact numbers.

### 1. First National Bank (expanded): about 60 × 45 m
- **New areas:**
  - a side alley with a loading dock and a staff door (keycard);
  - a roof over the back rooms, reached by alley stairs, with a skylight into the antechamber;
  - a janitor's closet in the hall with a vent to the security office;
  - a basement corridor under the vault, reached through a sewer grate in the alley, ending at the vault floor (drill).
- **Approaches:**
  - **Inside job (social):** case unmasked, frisk the antechamber guard's key card, walk the teller to the vault.
  - **Roof (quiet):** alley stairs, then the skylight (glass cutter) into the antechamber, then the vault drill.
  - **Vent (quiet):** the closet vent to the office, then the panel and tapes, then the vault.
  - **Loud:** force the side door, then hostages and the drill under fire.

### 2. Jewelry Store (expanded): about 55 × 40 m
- **New areas:**
  - the tailor's shop next door (open to the public), whose back room shares a wall with the stock room (a drill wall);
  - a rear service lane (the existing chained gate);
  - a flat roof with a hatch over the manager's office.
- **Approaches:**
  - **Through the tailor's:** the drill wall.
  - **Roof hatch:** the manager's safe.
  - **Classic back gate:** the cases.
  - **Smash-and-grab:** loud, out the front.

### 3. Riverside Casino (expanded): about 80 × 55 m
- **New areas:**
  - a hotel corridor and lobby;
  - a kitchen with a service lift lobby and staff door;
  - a parking structure ramp (stairs) to a roof with skylights over the count room;
  - a vent from the staff toilets to the cage.
- **Approaches:**
  - **High roller:** social; the cloned keycard, then the count room.
  - **Kitchen staff door:** quiet.
  - **Roof skylight:** quiet; the laser grid is off with cameras down.
  - **Loud:** the cage.

### 4. Freight Depot (expanded): about 90 × 60 m
- **New areas:**
  - a perimeter fence with two weak spots (bolt cutters);
  - a guard tower with stairs, which overlooks the yard: take it and the yard is safe;
  - a rail spur with a parked boxcar (bonus loot);
  - a drainage culvert under the fence (crouch).
- **Approaches:**
  - **The gate booth:** social; the driver.
  - **Fence:** quiet.
  - **Culvert:** quiet, crouched.
  - **Tower takedown, then the yard:** quiet, a takedown.
  - **Ram the gate:** loud.

### 5. NEW: Desert Chemical Supply (the warehouse break-in homage): about 80 × 60 m, at night
- **The homage:** the owner's pick is the earlier, smaller job from the show: a two-person night break-in at a chemical supply warehouse.
  - A homemade incendiary charge burns through the lock on the warehouse door.
  - A heavy drum is wheeled out on a hand truck past a night watchman.
- **The setting:** a fenced chemical supply yard on the edge of town after hours.
  - a gatehouse with a night watchman watching TV (staff, chattable; distracted until something is loud nearby);
  - a lit forecourt with a camera, a fence with a loose section, and a drainage culvert (crouch);
  - the warehouse: roll-up loading doors, a side door, high shelving aisles, a caged hazmat room, and a mezzanine office with a skylight;
  - a pallet yard behind it.
- **The prize:** drums of a fictional, very valuable industrial catalyst, *Blue Ember*, in the caged hazmat room. A drum is the heaviest loot in the game: carried, you crawl along.
  - **The hand truck** (a pickup on the loading bay): one player wheels a drum at near walking speed, but can't sprint or climb stairs. That's the homage beat: two people, one drum, one trolley, out the door.
- **The door — the homage beat:**
  - **The thermal charge** (a new van tool, fictional: no recipe, no real chemistry). Placed on a roll-up door's lock, it burns for `BURN_TIME` (about 8 s) with a bright, sparking glow. It's quiet but **visible**: a guard or camera with line of sight sees the glow. Then the lock is slag and the door rolls up.
  - The thermal drill works too, but slowly and loudly.
- **Approaches:**
  - **Burn the loading door:** quiet but bright, the homage. Fence or culvert in, the thermal charge on the roll-up door, the hand truck out the same door.
  - **The mezzanine skylight:** quiet. A stack of pallets to the warehouse roof, then the glass cutter on the skylight, the drop to the mezzanine, and down the stairs. But a drum won't go back up, so you still need a door open to leave.
  - **The delivery:** social. Cased unmasked as a late delivery driver at the gatehouse; chat the watchman up (NpcTalk) and frisk his keyring for the side door.
  - **Smash and run:** loud. Ram the gate, force the side door, the alarm and the police on the clock.
- **Who's there:** the watchman; one guard walking the yard on Normal, plus a second inside on Hard. It's mostly empty: a small, tense job for two people, unlike the crowded bank. It works with 1–4 players.

### 6. NEW: City Museum, night gala: about 70 × 60 m
- **The setting:** a gala in the atrium (lots of civilians), galleries, a restoration lab, the curator's office and a loading bay.
- **The prize:** a marked painting (the job) and gallery pieces in cases.
- **Approaches:**
  - **Gala guest (social):** cased unmasked, a staff badge frisked from the curator.
  - **Skylight over the sculpture hall:** quiet; laser grids off with the cameras down.
  - **Loading bay crate:** quiet; you start inside a delivery crate: an approach that starts inside.
  - **Loud:** smash the cases during the speech.

### 7. NEW: Hillside Mansion: about 80 × 70 m
- **The setting:** a private collector's party: a terraced garden, a pool house, a garage, a wine cellar (vent), a balcony with stairs, and the study and safe room.
- **Approaches:**
  - **Valet (social):** the garage keycard from the valet.
  - **Garden and balcony:** quiet, guards on dog-walk loops.
  - **Wine cellar vent:** quiet, crouched.
  - **Loud:** the front doors with hostages in the ballroom.

### 8. NEW: Marina Yacht Club: about 90 × 60 m
- **The setting:** a clubhouse, the harbourmaster's office (the panel), a boathouse, two piers and a moored yacht with the owner's safe.
- **Escapes:**
  - the van;
  - **a second exit**, the harbour patrol's speedboat at the far pier. It must be untied first (hold E), and it's loud if the engine is cold.
- **Approaches:**
  - **Member's guest (social):** the clubhouse.
  - **Swim the pier line:** quiet. The water is a wade zone: slow, but guards' torches don't reach the boats.
  - **Boathouse roof:** quiet.
  - **Loud:** the yacht.

## Rollout (small PRs, in this order)

1. **Framework:**
   - the blocks above, `approaches()`, `ground_size()` and `exit_zones()`;
   - the approach test;
   - the brief board's ways in;
   - `--dev-route-run`.
   - **The bank expanded** as the reference map.
2. **One PR per map, in any order once 1 is in.** These can run in parallel, because each touches its own `*_level.gd`, plus one line in `levels.gd`, the locale and the docs:
   - the new maps: Desert Chemical Supply (the homage), Museum, Mansion, Marina;
   - the expanded maps: Jewelry, Casino, Depot.
3. **Balance pass:** play every approach with the bot and record which ones it can't finish. A human playtest on two maps follows.

## Acceptance criteria (per map)

- ≥3 approaches covering quiet, social and loud, declared in `approaches()`. `test_map_approaches.gd` passes for seeds 0, 1 and 2.
- Every approach has a `--dev-route-run` that prints `ok` headless.
- The job's four positions are reachable (the existing reachability test), and at least two different approaches reach them.
- Windowed: 55+ fps on the dev machine on Normal. No new script errors in any dev run, smoke or session check.
- The brief board lists the ways in, and a screenshot of each new area goes in the PR.
- `tools/check.sh` prints CHECK PASSED.

## Left to the builder

- Exact layouts, patrols and camera placements.
- Which variants each seed flips.
- NPC counts within the performance budget: at most about 12 NPCs per map. The rigged bodies cost about 14k triangles each.
- Names of rooms and props.

## Decisions taken without asking (owner said to proceed)

- **The 4 new targets:** the chemical supply warehouse (the requested homage), a museum, a mansion and a marina. They span outdoors and indoors, day crowds and night, and include one with a second exit.
- **The homage's cargo** is fictional ("Blue Ember"), the door charge is a game tool with no recipe, and the scene's names and characters aren't used. This follows the permanent rule against real-world criminal method and keeps clear of the show's IP.
- **No stacked interiors:** height comes from roofs and stairs.
