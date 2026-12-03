# The Grand Bank: silhouette addendum (#373)

> Design addendum only: no code. It amends `2026-12-01-grand-bank-design.md` (the main spec) sections 2 and 3 for the storeys above ground, and adds **stage 2b** to its section 9. B2 and B1 don't change. Where this file and the main spec disagree about G, 1, 2 or the roof, this file wins.

## Intent

The owner, on #373, pointed at a set of early-19th-century bank drawings: the general plan of an irregular island block and the perspectives of its fronts. The owner wants the Grand Bank to stop reading as a square box, and to stay "still intricate and thorough playthrough inside".

The stage 1 shell (#351) is a 56 × 48 m rectangle on every storey. Every outer wall is axis-aligned, and the roof is a flat deck with one glass dome. From the street and from the air it reads as a box.

**What this addendum decides:**

- **The footprint above ground** gets an angled north-east side with a loading notch, a rounded south-west corner with a free-standing colonnade, a chamfered north-west corner, and a domed entrance pavilion projecting over a portico. Storey 2 is set back from the street.
- **Two courts and a yard** open the block to the sky: Pigeon Court (west), Staff Court (east) and the Bullion Yard (north-east, outside the angled wall).
- **The atrium becomes a rotunda** at the top: a round void under a drum, a dome and a lantern.
- **Two barrel-vaulted rooms and one domed room**, each with a lantern you can drop through.
- **The roofscape becomes a layer you can play:** a terrace ring all the way round, vaults you can walk over, a plank across a court, a ledge inside the dome, a gangway over the yard.
- **The outside:** a windowless screen wall with blind arches and engaged columns, the pavilion and the colonnaded corner. All 12 ways in keep their ids and kinds; five of them move a little.
- **The stage 2b build plan**, with measurable "not a box" criteria.

**The style reference is only a reference.** The bank stays fictional ("The Prosperous & Unassailable Bank: Head Office"). It has no real names and no real branding, and nothing here copies the drawings' plan. What I took from them is a set of rules, listed next.

---

## 1. What the reference says, as rules

| In the drawings | Rule for this map | Where it lands |
|---|---|---|
| An island block with one long side cut at an angle along a street | One side is not axis-aligned. The lane beside it widens into a yard | The north-east side, 1:3 (18.4° off the lane) |
| A rounded corner with columns | One corner is a quarter-circle, with a free-standing colonnade in front of it | The south-west corner, by the cafe and the subway kiosk |
| Windowless screen walls with blind arches and engaged columns | The street fronts have no windows at G and 1. Their rhythm comes from blind arches and columns, so the outside tells you nothing about the inside: casing has to happen indoors | The south and east fronts, and round the corner |
| A domed central entrance pavilion | The front door is a landmark you can see from the van | The pavilion over the revolving door |
| Thick masonry (the black poché of the plan) | Angled and curved walls are thick (1.3–1.45 m). That hides the 1 m grid's steps, and gives deep window reveals | Every non-axis wall |
| A warren of top-lit halls, rotundas and courts | Light comes from above. You can see across courts, and you cross the block on its roofs | Courts, lanterns, the rotunda, the roofscape |

---

## 2. What can't move (the pins)

The shape above ground is pinned by everything that goes through the storeys. These stay exactly where stage 1 put them, so stage 2 (#352, being built now) is not disturbed:

- **All of B2 and B1.** The vault core, around x ≈ 0, is the anchor for stage 2. B1 and B2 may now run under the pavement and the yard, as the tunnel already does. `ground()` covers them.
- **The shafts:**
  - Stair A (x −12..−8, z −44..−32) and Stair B (8..12, −44..−32);
  - the dead lift (−4..0, −40..−36) and the laundry chute (−8..−6, −40..−38);
  - the **cash hoist** (16..18, −40..−38), with its G door facing east at (18, −39);
  - the dumbwaiter (−19, −43) and the mail chute (−26, −23..−25);
  - the marble stair (22.8..25.2, −9..−3), the president's stair (14..22, −12..−9), the cellar trapdoor (−24..−22, −11..−9) and the subway kiosk (−22..−20, 2..8).
- **The front:** the revolving door (0, 0), the statue (0, −5), the van zone (x −2.5..2.5, z 4..7.6) and the atrium (x −8..8, z −20..−4).

**What the pins cost.** The owner's plan has its angled side running the whole length of the block. Ours can't: a 30° cut along a whole side would go through the hoist (north-east), the dumbwaiter and the mail chute (west), or the marble stair (south-east). **The hoist is the hinge.** The angled side runs as far as it can past the hoist with a cart's width to spare: 22.1 m of angled wall at 18.4°, plus a 6 m loading notch. The rest of the "not a box" effect comes from the corner, the pavilion, the setbacks, the courts and the skyline, together. Section 8 sets criteria for each.

---

## 3. The footprint, per storey

### Conventions (as in the main spec)

- North is −z; the street is south (+z). The block was x −28..28, z −48..0.
- Storey heights: `Storey.y(k)`, 3.7 m apart.
- Rects are `Rect2(x, z, width, depth)`, unmirrored. Odd seeds mirror x through `Level._m()`.
- **The outline** is the centre line of the outer wall. A grid cell belongs to the building when its **centre** is inside the outline. Areas below count cells that way, as `GrandBankRooms.area()` does.

### The outline (G and 1; the terraces on 2 follow it)

Clockwise from the south-west, unmirrored:

| # | From | To | Kind | Length |
|---|---|---|---|---|
| 1 | (−28, −8) | (−20, 0) | **quarter circle**, centre (−20, −8), r 8 | 12.6 m |
| 2 | (−20, 0) | (28, 0) | the south front (screen wall) | 48 m |
| 3 | (28, 0) | (28, −21) | the east front (screen wall); the staff entrance at (28, −18) | 21 m |
| 4 | (28, −21) | (24, −33) | **angled**, 1:3 | 12.6 m |
| 5 | (24, −33) | (22, −33) | the notch's south cheek | 2 m |
| 6 | (22, −33) | (22, −39) | the notch's back: the roller door | 6 m |
| 7 | (22, −39) | (19, −48) | **angled**, 1:3 | 9.5 m |
| 8 | (19, −48) | (−24, −48) | the back-lane front | 43 m |
| 9 | (−24, −48) | (−28, −44) | **chamfer**, 45° | 5.7 m |
| 10 | (−28, −44) | (−28, −8) | the alley front | 36 m |

- **Perimeter:** 196.4 m (today 208 m). **Axis-aligned: 156.0 m, which is 79.4 %** (today 100 %).
- The 1:3 line passes through whole metres every 3 m: (28, −21), (27, −24), (26, −27), (25, −30), (24, −33) and, on the far side of the notch, (22, −39), (21, −42), (20, −45), (19, −48). That keeps the cell arithmetic exact.
- **Inside the outline:** 2,539 m² of the 2,688 m² rectangle, of which 72 m² are courts. The **roofed share** of the rectangle is **91.8 %** (today 100 %).
- **Mirroring:** seed 1 puts the angled side north-west and the round corner south-east. Same rules.

**The storey-1 pavilion** adds a projecting bay at x −8..8, z 0..3 on storeys 1 and 2, over the G portico. It's left out of the perimeter above because it isn't a G wall.

### How angled and curved walls get built

Today `GBShell` builds walls only from the 1 m grid: `edge_runs()` merges cell edges along x or z. That stays: every room inside is still made of cells. Non-axis walls are added on top of it:

- **A skew or curved wall is a thick solid centred on the outline.**
  - **1:3 walls are 1.3 m thick.** That is the deepest grid step a 1:3 line makes: (3 + 1) / √10 = 1.26 m.
  - **45° walls and the r 8 curve are 1.45 m thick:** 2 / √2 = 1.41 m.
  - Every stepped cell edge near the line lies inside that band. `GBShell.edge_kind()` returns "" (no wall) for any edge whose two ends are both inside a skew wall's band. The room's real boundary is then the band's clean inner face, not a staircase of 1 m walls.
- **Colliders go on `Shell<k>`, like every other wall** (merged colliders, stage 0's rule):
  - a straight skew segment is one rotated `BoxShape3D` (a straight prism is a box), with its basis taken from the *mirrored* end points, as `Arch.wall()` does;
  - the curve is a rotated box per chord of at most 1 m, overlapping at the joints as `Arch.curved_wall()` does.
  - Where a skew wall meets an axis-aligned one (the notch's corners, the chamfer's ends), the leftover wedge is one `ConvexPolygonShape3D` with mirrored points: the technique of `Arch.sawtooth_solid()` (#319), which exists for exactly that, a jagged collider with nothing resting on air.
- **Meshes:** one `Arch.Buf` per storey for all skew and curved wall faces, in the shared wall material and tagged with the storey's meta. `Arch.batch_static(by_storey)` then merges them like any wall. This is not one `BoxMesh` per chord, as `Arch.curved_wall()` makes: that would cost a node and, before batching, a draw call per metre.
- **Doors stay axis-aligned.** No gate obstacle (`ChainedGate`, `RollUpDoor`, `KeycardDoor` and so on) ever sits in a skew or curved wall. Their code, the door-gap tables and `ApproachCheck` all assume x or z. A door on a skew side goes in an axis-aligned reveal. That's why the notch exists: it holds the roller door.
- **Plain gaps may sit in skew or curved walls.** Windows, arches and parapet gaps have no obstacle, so the solid is just split at that point and given a sill and a head.
- **Height:**
  - On G and 1 the wall is a full storey high, from 0.2 m under the floor to the slab above, so no hairline gap opens at the slab.
  - On 2 the same band is the terraces' parapet, `EDGE_H`.
  - On B1 and B2 there's nothing: the basements keep the stage 1 rectangle under the pavement.

### Areas: today and after

All figures are m² of cells inside the outline, counted the way `area()` counts them. The courts are open air: they're not indoor floor.

| Storey | Today | After | Change | What makes the difference |
|---|---|---|---|---|
| G | 2,688 | **≈ 2,467** | −8.2 % | the outline (−149); Pigeon Court and Staff Court (−72) |
| 1 | 2,432 | **≈ 2,259** | −7.1 % | the outline (−149); the courts (−72); the pavilion room (+48) |
| 2, indoors | 1,536 | **≈ 1,483** | −3.4 % | the front setback (−96); the courts (−60); the round void (+55 of floor); the pavilion (+48) |
| B1 | 2,488 | 2,488 | 0 | unchanged |
| B2 | 1,528 | 1,528 | 0 | unchanged |
| **Indoor total** | **10,672** | **≈ 10,225** | **−4.2 %** | inside ±10 % |
| 2, terraces | 928 | ≈ 863 | −7 % | the cut and the corner, less the front terrace (+96) |
| The roof deck | 1,504 | ≈ 1,300 | −14 % | the great drum, the courts; the vault humps count, since they are walkable |

- **Each storey stays within ±10 %, and the total within ±5 %.** The 15-minute pacing holds: the area is spread over the same rooms, the deep layers don't move, and van-to-vault doesn't change (section 7).
- The main spec's "10,500 within 2 %" test becomes "10,672 within 10 %, and each storey within 10 %", with the new figures as the expected values. The other area tests follow.
- **If 2b's real cell count breaks a storey's 10 %,** cut the north-west chamfer first. It is the least load-bearing change.

### Per storey

**B2, B1:** unchanged.

**G (y 0):**

- The outline above.
- **The yard** is the open triangle between the angled wall and the old block line. It is closed by a 2.4 m iron railing on the old line, x 28 for z −48..−21 and z −48 for x 19..28. The railing has a 6 m **carriage gateway** at (28, −36) and no other opening.
- **The colonnade** stands on the pavement round the south-west corner (section 6).
- **The portico:** four free columns under the pavilion, at x ±2.4 and ±7.6, z 2.6.
- **Pigeon Court** and **Staff Court** are open to the sky (section 4).
- Room by room:
  - **The cafe** loses its corner to the curve, behind 1.45 m of wall with curved windows onto the colonnade (sill 0.9). Its street door moves from (−22, 0) to (−18, 0); at x −22 the curve has begun.
  - **The loans hall** wraps round Pigeon Court on the south and west.
  - **The security lobby** wraps round Staff Court.
  - **The armoured-car bay** loses its north-east to the cut. It is now x 16..22 between the hoist and the roller door, widening south to the angled wall. The armoured truck stands in the yard, not in the bay.
  - **The loading dock (DOK) goes:** most of it is the yard now. What's left is the **pallet store (PLS)**, x 16..19, z −48..−42: a hiding place, with the dock door into it from the back lane at (17.1, −48).
  - **The canteen** loses 8 m² to the chamfer. Its bins stand outside the chamfer, in its lee.

**1 (y 3.7):**

- The same outline. Two changes inside it:
  - **The pavilion room (PAV)**, x −8..8, z 0..3, over the portico (section 6).
  - **The courts are open through it.** Each has a cast-iron balcony at this level (section 4).
- **The trading floor** wraps round Pigeon Court. Its west bay, x −28..−20, becomes the barrel-vaulted **Long Room** (section 4).
- **The security wing is re-planned round the cut:**

  | Was | Now | Rect | m² |
  |---|---|---|---|
  | ARM (armoury) | **CLK, the Clink**. The cell is at x 20..24, z −32..−26; its window looks onto the Staff Court balcony | x 16..line, z −32..−24 | ≈ 76 |
  | GBR (guards' break room) | **ARM, the armoury** and key cabinet | x 16..line/notch, z −40..−32 | ≈ 50 |
  | CLK (the Clink) | **GBR, the guards' break room**. A window over the yard | x 16..line, z −48..−40 | ≈ 30 |
  | CTL (control room) | **CTL**, an L round Staff Court's south and east. Windows into the court | x 16..28, z −18..−12; x 22..27, z −24..−18 | ≈ 100 |

  The Clink moves because it now needs the court: a friend breaks you out from the balcony (section 4). The ECO doors stay at z −28, −36 and −44. The CTL door moves from (16, −18) to (16, −16), because (16, −18) is now the court's corner.

**2 (y 7.4):**

- **Indoors:** x −20..20, z −44..−4, plus the gallery's south strip (x −8..8, z −4..0), plus the pavilion's top room (x −8..8, z 0..3).
- **The front setback.** The south 4 m row at x −20..−8 and 8..20 (the boardroom's, the gallery's and the secretary's south ends) becomes the **front terrace**. That closes the terrace ring: west, south, east and north. The boardroom's and the secretary's south walls move to z −4. The rotunda's door into the secretary's room moves from (12, −4) to (12, −6). New glass doors give onto the front terrace: from the boardroom at (−16, −4), from the secretary at (16, −4), and from the pavilion room at (±8, 1.5).
- **The rotunda** (section 4): the atrium's void at this storey is a circle (r 8, centre (0, −12)) instead of a square. The four corners of the old square void become gallery floor. The bridge, the chandelier and the gallery drops (x ±(9..11), z −15..−13) don't move.
- **The courts** take the boardroom's north (x −20..−14, z −24..−18) and the president's north-east (x 16..20, z −24..−18), plus 12 m² of the east terrace.
- **The terrace ladders** move 2 m north, off the courts' corners: west to x −21.2..−20.15, z −26.6..−25.4; east to x 20.15..21.2, z −27.6..−26.4.

**The roof (y 11.1):** section 5.

---

## 4. Which grid rooms become what

Every one of these earns its place with at least one of a route, a sightline, a hiding place or a set piece. A row that earns none is cut.

### The courts

**Pigeon Court (west).**

- **Where:** x −20..−14, z −24..−18 (6 × 6 m). Its floor is G; it is open to the sky.
- **What it was:** the loans hall's north-east corner (G), the trading floor's (1) and the boardroom's north (2).
- **Who looks in:** the loans hall on its south and west; the mail room and the west corridor on its north; the trading floor on 1; the west terrace, open, on 2.
- **What's in it:** bins, a lean-to pigeon loft, a drainpipe. A storey-1 balcony on its west side, x −20..−18, z −24..−18.
- **Doors:**
  - the loans hall's service door (−20, −21) on G: STAFF ONLY, unlocked, so you trespass through it;
  - a window from the loans hall (−17, −18), sill 0.9;
  - the mail room's back door (−18, −24): lockpicks (a new layer 1 answer);
  - the west corridor's window (−15, −24);
  - the trading floor's French window onto the balcony (−20, −21) on 1: opens from inside, or the glass cutter from outside;
  - the trading floor's window (−17, −18) on 1;
  - a low-railed gap in the west terrace's parapet (−20, −21) on 2.
- **It earns:**
  - **A route:** west terrace → drop to the balcony → drop to the court → the loans hall → the grand hall. A roof-to-public way down that skips Stair A.
  - **A sightline:** from the trading floor's windows you see across the court to the terrace and the mail room's back door, so friends see each other's disasters across it.
  - **A hiding place:** the loft and the bins.
  - **A set piece:** the pigeons. Running through the court puts them up: a noise event at the guards' hearing radius, and a flapping cloud everyone at the windows sees. It is a game abstraction, a sound and a meter, and it is the court's joke.
  - **The plank** across it at roof level (section 5).

**Staff Court (east).**

- **Where:** x 16..22, z −24..−18 (6 × 6 m). Its floor is G; it is open to the sky.
- **What it was:** the security lobby's north-west (G), the control room's (1), and the president's north-east corner plus 12 m² of terrace (2).
- **What's in it:** the smokers' bench, a bike rack, a drinks machine. An L-shaped storey-1 balcony: its east side x 20..22, z −24..−18; its north side x 16..20, z −24..−22.
- **Doors:**
  - the security lobby's door (19, −18) on G: staff, unlocked;
  - the court's door to the bay (19, −24): staff, unlocked;
  - the control room's balcony door (22, −21) on 1: opens from the control room only;
  - the control room's window (19, −18) on 1;
  - **the Clink's window (17, −24)** on 1: barred; it opens from outside with bolt cutters, and from inside never;
  - a low-railed gap in the east terrace's parapet (22, −21) on 2.
- **It earns:**
  - **A route, the jailbreak:** east terrace → drop to the balcony → the Clink's window. It's the owner's "friends break you out" (main spec, section 10, answer 4) given a place.
  - **A back way:** security lobby → court → bay, to the hoist, avoiding the east corridor's camera.
  - **A sightline:** the control room and the president look down into it, so a guard at the control room's window owns the court.
  - **A hiding place:** behind the bike rack.

**The Bullion Yard (north-east, outside the angled wall).**

- **Where:** the open triangle between the angled wall and the old block line, about 127 m², railed (section 3).
- **What's in it:** the armoured truck on the delivery night, the hand cart and the pallets that were in the dock, a dumpster.
- **Doors:**
  - the carriage gateway from the east lane (28, −36);
  - the roller door in the notch (22, −36);
  - the armoury's window (22, −36) on 1, in the notch's back wall;
  - the guards' break room's window over the yard (20.3, −44) on 1, a plain gap in the angled wall;
  - the vice-presidents' terrace door (20, −34) on 2, which still opens onto the narrowed east terrace.
- **It earns:**
  - **A route:** the loud way in. Through the gateway, the roller door, then the hoist, straight down.
  - **A set piece:** the truck. Climbing from its roof to the fire escape on the delivery night now happens in the yard, in view of the break room.
  - **A sightline:** **the gangway** (section 5) crosses it at storey 2.

### The rotunda

**The Rotunda (storey 2, under the great dome).**

- **What it was:** the executive gallery and the atrium's void at storey 2.
- **What changes:**
  - The void becomes a circle, r 8, centre (0, −12). Its railing is 24 straight segments of the existing railing, `EDGE_H`.
  - The gallery gains the void's four corners as floor. It is a ring 2–4 m wide inside the old 24 × 24 m square.
  - The bridge still crosses on the circle's diameter, at z −12..−10.
  - The great drum stands on the roof above, on the ring (section 5).
  - At G and 1 the void stays square. From the hall floor you look up through two square galleries into a round drum and a dome: the progression that made the reference's halls.
- **It earns:**
  - **A sightline:** the round void shows three storeys, the chandelier and the dome at once, from any point on the ring.
  - **A route:** the drum ledge's drop onto the bridge (link 17).
  - **A set piece:** the chandelier.
  - The ring is a loop for a chase: round the void or across the bridge.

### The vaulted and domed rooms, with lanterns

On the roofscape, every vault or dome over a room is a **segmental hump that rises 1.0 m above the deck or terrace**. Its edge slope is 28°, under the player's 38° stair limit, so you can walk over it.

Every lantern is the existing skylight mechanic (`_add_skylight`) with a glass box round it: cut or smash a pane, then drop. Two lanterns stand on a hump's crown, so their drop is 4.7 m, more than a storey. **The drop rule becomes "no designed drop over 4.8 m"** (the chute stays the one exception). There is no fall damage in this game, so the rule is about reading the space, not about health.

| Room | Storey and rect | Vault | Lantern | Earns |
|---|---|---|---|---|
| **The Long Room**: the trading floor's west bay | 1; x −28..−20, z −22..−14 | barrel along z, span 8, rise 1.0. Its hump is on the west terrace, and the terrace path walks over it | **the old trading-floor skylight** (−24, −12), just south of the vault, at terrace level, so its drop is 3.7 m | **A route** (the `scaffold` way in drops through it) and **a sightline** (casing the bearer-bond trays from the terrace) |
| **The Boardroom** | 2; x −20..−12, z −16..−4 | barrel along z, span 8, rise 1.0 | **new**, on the crown at (−16, −10), over the 14 m table | **A route** (roof → boardroom → rotunda, missing the bulkhead and Stair A) and **a set piece** (you land on the table; the chairs go everywhere) |
| **The Executive Lounge** | 2; x −8..8, z −32..−24 | a saucer dome, r 4, centre (0, −28), rise 1.0 | **new**, on the crown (0, −28) | **A set piece** (you land beside the grand piano, which is loud if bumped) and **a route** to the painting |
| **The Rotunda** | 2 to the roof | the great dome (section 5) | the great lantern, out of reach: it is light, not a door | as above |
| **The Founder's Room (PVU)**: the pavilion's top room | 2; x −8..8, z 0..3 | the pavilion dome (section 5) | out of reach | **A sightline**: the street, the van and the police arrive under its windows. Its glass doors open onto the front terrace both sides |

The other skylights (the control room's at (24, −18), the renovated wing's at (−24, −42)) get the same lantern box and don't move.

### The new rooms and spaces

| Space | Where | Earns |
|---|---|---|
| **The pavilion room (PAV)** | 1; x −8..8, z 0..3, over the portico. Two openings, at (±4, 0), from the mezzanine's south strip. Three front windows (sill 0.9) | **A sightline:** the best casing view of the street. **A route:** out only. Its centre window (0, 3) opens from inside, and a one-storey drop lands you on the pavement beside the van. It's a getaway leap in front of everyone |
| **The colonnade walk** | G, outdoors: the ring between the corner wall's face (r 8.7) and the columns (r 10.6), 1.9 m clear | **A hiding place:** behind a column, watching the cafe through its windows. **A route:** street to alley under cover, past the kiosk |
| **The pallet store (PLS)** | G; x 16..19, z −48..−42 | **A hiding place**, and the `dock` way in's first room |
| **The front terrace** | 2, outdoors; x −20..−8 and 8..20, z −4..0 | **A route:** it closes the terrace ring. **A sightline:** over the screen wall's balustrade onto the street |

**Not done, on purpose:**

- **A rotunda on G.** The grand stairs run inside the square void's edges, x ±6.9. A round void there would put slab over the stair's headroom.
- **A round void on 1:** the same reason.
- **A third interior court.** Every other 6 × 6 m column of the plan holds a set piece (the Tube Exchange), a keyholder's room (the manager) or a pin.

---

## 5. The roofscape (y 11.1 and the terraces at 7.4)

The roof becomes three layers you can see and cross: the **terrace ring** at 7.4, the **deck** at 11.1 with its humps, and the **domes**, which you go round and in, never over.

**The great dome, over the rotunda:**

- **The drum:** centred (0, −12); centre-line r 9.8, 1.2 m thick (r 9.2..10.4). It runs from 11.1 to 13.6, with eight round windows.
- **The dome:** r 10.4, 5 m high, to 18.6. Visual, with a convex collider.
- **The lantern:** r 1.6, 2 m high, to 20.6. Glass (`Arch.glass`, opaque so it batches). Visual.
- **The drum ledge, inside:** a 1.2 m service ring (r 8..9.2) on the roof slab, railed at r 8. A door in the drum's west side at (−10.4, −12) leads onto it. This replaces stage 1's dome catwalk door at (0, −4). A gap in the ledge's railing at (−8.6, −11) is **link 17**: drop one storey onto the bridge's west end.

**The pavilion dome:**

- **The drum:** centre (0, 0.8), r 2.2, 11.1 to 12.3.
- **The dome:** 2 m high, to 14.3. **The lantern:** to 15.3.
- **The belvedere:** the pavilion's roof round the drum (x −8..8, z −4..3) is deck with a balustrade. It is the roof's view of the street.

**The humps:** the boardroom's barrel and the lounge's saucer (section 4). Both are walkable, 1.0 m high, with their lanterns on the crown.

**The courts in the deck:**

- **Pigeon Court** opens in the deck at x −20..−14, z −24..−18, with a parapet round it.
- **The plank** crosses it: a 0.6 m scaffold board at x −17, from the plant deck (z −24) to the deck by the boardroom (z −18), 6 m, with a rope rail on one side. Falling off is a fall into the court, three storeys. It's a deliberate exception like the chute: no damage, and you land in plain sight of the trading floor's windows.
- **Staff Court** opens at x 16..20 in the deck and x 20..22 in the terrace.

**Unchanged, re-placed where noted:**

- the plant deck (chillers, the tank, the valve) at x −20..−12, z −44..−24;
- Stair A's bulkhead (x −12..−8, z −44..−32) and the lift machine room;
- the helipad (8..20, −44..−32);
- **the sign:** its row (x −16..16, z −4..0) is now the front terrace, so the letters go on the pavilion's attic frieze. It is the fictional bank's name only.

**The terrace ring (7.4):**

- west terrace → front terrace → east terrace → north strip, all the way round;
- the Long Room's hump on the west terrace (walkable), with its lantern just south of it;
- the low-railed drops into Pigeon Court (−20, −21) and Staff Court (22, −21);
- the scaffolding's top (−28, −35), unchanged;
- **the gangway:** the fire escape's top landing (x 28.15..32.5, z −30.5..−28.5) no longer meets a terrace, because at z −29.5 the angled wall is at x 25.2. An iron gangway, 1.8 m wide and railed, crosses the yard at 7.4 from the landing to a gap in the angled parapet at about (25.8, −29.5).

**Ladders between the layers:** the two terrace ladders (moved 2 m north) and the drum's door. Nothing else: the domes are not climbable, so the top of the map stays readable.

**Routes the roofscape adds:**

- terrace ring → any court drop;
- deck → plank → boardroom lantern → the rotunda;
- deck → drum ledge → the bridge;
- deck → lounge lantern → the painting;
- the fire escape → gangway → east terrace → Staff Court's balcony → the Clink.

---

## 6. The outside

### The screen wall

- **Where:** the south front (x −20..28), the east front (z 0..−21) and round the curve.
- **What it is:** G and 1 together read as one windowless wall, 7.4 m high, with a cornice at 7.4 and a balustrade (1.25 m, `EDGE_H`) on top. The balustrade is the front terrace's parapet. Today's fronts already have no windows on 1, so nothing inside loses light.
- **The rhythm:**
  - **engaged columns** every 4 m, 0.4 m proud: visual only, as `Arch.pilaster()`, but round;
  - **blind arches** between them: a recessed panel 0.25 m deep, 2.4 m wide, its round head at 5.2 m;
  - existing door gaps take the place of a blind arch.
- **Storey 2** sits 4 m behind it with its own 1.25 m parapet. That gives the skyline its second line.
- **The service fronts** (the alley, the back lane, the angled side): plain, with windows. The angled side's windows are deep, in 1.3 m reveals.

### The domed entrance pavilion

- **Where:** x −8..8. At G it is a **portico**: four free columns at x ±2.4 and ±7.6, z 2.6, 7.4 m tall (two storeys, a giant order), and two engaged columns at the corners.
- **The gaps:** the central one is 4.0 m clear. The revolving door, the statue (3 m wide) and the front approach go through it. The side gaps are 4.4 m and frame the side doors (±6.5, 0).
- **The floor:** the portico floor is flush with the pavement (a 0.15 m kerb line, no steps), so the statue and the cart roll.
- **Above:** the pavilion room (1) and the Founder's Room (2) project to z 3, with the drum and dome on top (section 5).
- **The van:** the projection is at 3.7 m and up. The van zone starts at z 4, and nothing at the van's height enters it.
- **From the street:** the pavilion's dome and lantern show over its balustrade from the far pavement (z 16 and beyond). The great dome's lantern shows over the storey 2 parapet from the pavements at x ±15.

### The colonnaded corner

- **The wall:** the quarter circle at the south-west, centre (−20, −8), r 8, 1.45 m thick, from (−28, −8) to (−20, 0). It holds the cafe's curved windows.
- **The colonnade:** **four free columns** on r 11, at 120°, 135°, 150° and 165° (0° is east, 90° is south): (−25.5, 1.5), (−27.8, −0.2), (−29.5, −2.5), (−30.6, −5.2). They are 7.4 m tall, with a curved entablature ring on top (visual).
- **Spacing:** 2.1 m clear between columns, so a guard fits. 1.9 m clear between the wall and the columns.
- **The street mouth (90°–120°) stays open,** so the kiosk at (−22..−20, 2..8) is not crowded: the nearest column is 3 m from it.
- **The walk** (section 4) is the paved ring behind the columns.
- **The alley paths** that pass it shift from x −31 to x −31.8 between z −8 and 0, 0.77 m clear of the 165° column.

### The ways in

All 12 keep their `approaches()` ids, kinds and gates: **3 social, 8 quiet, 1 loud**. Five move.

| # | Id | Kind | Change | New path, where it changes |
|---|---|---|---|---|
| 1 | `front` | social | none. The portico's central gap is on the path | — |
| 2 | `deposit` | social | none | — |
| 3 | `cellar` | quiet | the cafe's street door (−22, 0) → **(−18, 0)** | van → (−18, 1.2) → the door → (−23, −8.6) → the trapdoor |
| 4 | `mail` | quiet | none to the door | street → the colonnade walk (r 9.6) → alley at x −31.8 → (−31, −30) |
| 5 | `kitchen` | quiet | none to the door (−22, −48). The chamfer's end is at x −24 | as `mail` along the alley, then the back lane |
| 6 | `staff` | social | none to the door (28, −18) | inside: (26, −18) → (26, −16) → (14, −16) → (14, −26): round Staff Court's south |
| 7 | `bay` | loud | the roller door (28, −32), 8 m → **(22, −36), 5 m**, in the notch. Reached through the yard's gateway (28, −36). A truck no longer has to fit; a cart does | van → (34, 2.5) → (34, −36) → (24, −36) → the roller door → (19.5, −38.5) → the hoist |
| 8 | `dock` | quiet | the chained gate (22, −48), 4 m → **(17.1, −48), 1.8 m**, into the pallet store | van → (34, 2) → (34, −51) → (17.1, −51) → the gate → (17.5, −44) → the east corridor (16, −44) |
| 9 | `escape` | quiet | the control room's window (28, −21) → **(28, −20)**: at −21 it straddled the corner. The bottom flight is unchanged | 1: (29.5, −20) → the window → (24, −16) → (16, −16) → the east corridor |
| 10 | `scaffold` | quiet | none. Its skylight is the Long Room's lantern, in the same place | — |
| 11 | `roof` | quiet | the west terrace ladder moves 2 m north (z −26). The deck path keeps off Pigeon Court | terrace (−20.8, −26) → the ladder → deck (−18.5, −26) → (−6.5, −30) → the bulkhead |
| 12 | `subway` | quiet | none. The kiosk is untouched, and the colonnade stops short of it | — |

No new way in. The pavilion window is out only; the courts and the yard are reached from ways that already exist. `--dev-route-run` sweeps the twelve as before.

---

## 7. Links, loops, and van to vault

### The 20 links (main spec section 3) after the change

| # | Link | Change |
|---|---|---|
| 1–14 | the grand stairs, the gallery stair, Stairs A and B, the marble stair, the vault stair, the president's stair, the tunnel stairs, the lift shaft, the hoist, the dumbwaiter, the laundry chute, the mail chute, the tubes | **none** (the pins) |
| 15 | the atrium | none: the storey-2 drops stay at x ±(9..11) |
| 16 | skylights | the three become **lanterns** in the same places, and **two new lantern drops** join them: the boardroom (roof → 2) and the lounge (roof → 2). Five in all |
| 17 | the dome hatch | becomes **the drum ledge's drop** onto the bridge. Its door moves to (−10.4, −12) |
| 18 | the renovation hole | none |
| 19 | the scaffolding | none |
| 20 | the fire escape | the window to (28, −20); the top is now reached by **the gangway** over the yard |

**Five new links, all down only:**

| # | Link | Joins |
|---|---|---|
| 21 | Pigeon Court drops | west terrace (2) → balcony (1) → court (G) |
| 22 | Staff Court drops | east terrace (2) → balcony (1) → court (G) |
| 23 | the boardroom lantern | roof → boardroom (2) |
| 24 | the lounge lantern | roof → lounge (2) |
| 25 | the pavilion window | pavilion room (1) → the pavement by the van (G) |

The plank (the roof, over Pigeon Court) joins two parts of one storey, so it isn't a link between storeys.

**Every storey still joins the next in at least four places** (the stage 1 test). G ↔ 1 gains 21, 22 and 25; 1 ↔ 2 gains 21 and 22; 2 ↔ the roof gains 23 and 24.

### The loops

1. **The front loop** (new): street → revolving door → hall → grand stair → mezzanine → pavilion room → window drop → street. The fastest way out from upstairs, in front of everyone.
2. **The terrace ring** (new, closed): west → front → east → north → west, at 7.4 m. Today it's a U, because the front row is indoors.
3. **The Pigeon loop:** west terrace → court drops → loans hall → hall → grand stair → mezzanine → gallery stair → rotunda → boardroom → its terrace door (−20, −12) → west terrace.
4. **The staff loop:** east lane → staff entrance → security lobby → Staff Court → bay → roller door, from inside (the chain wheel) → yard → east lane.
5. **The jailbreak loop:** east terrace → Staff Court balcony → the Clink's window → the Clink → east corridor → Stair B → storey 2 → the vice-presidents' terrace door (20, −34) → east terrace.
6. **The dome loop:** roof → drum ledge → drop to the bridge → rotunda → Stair A → bulkhead → roof.
7. **The yard loop:** east lane → yard → fire escape (from the truck, on its night) → gangway → east terrace → … → Stair B → bay → roller door → yard.

### Van to vault

**Unchanged: 120.4 m on seed 0, 124.9 m on seed 1** (stage 1). Inside the owner's 115–145 m.

- The shortest path runs hall → the security lobby's west strip (x 12..16, which Staff Court doesn't touch) → the east corridor → Stair B → B1 → the day gate → the vault stair → B2. None of it moves.
- The main route (teller gate, cash office, core) doesn't move either.
- Ways in that change length: `staff` about +3 m (round the court), `escape` about +3 m, `bay` about −3 m, `dock` about −2 m. Stage 2b's `--dev-walk-run` prints them.

---

## 8. Stage 2b: the build plan

**When:** after stage 2 (#352) merges, rebased on it. **Size:** one PR, or two (the outline and courts, then the roofscape and the outside), each mergeable alone. The level stays behind `--level=grand_bank`.

### Files

| File | Change |
|---|---|
| `scripts/levels/grand_bank/grand_bank_rooms.gd` | `OUTLINE` (section 3's table) replaces `BLOCK` for G, 1 and the terraces. `SKEW_WALLS` and `CURVED_WALLS` (thickness, storeys, gaps). `grid(k)` keeps cells whose centre is inside the outline. New kind `WELL` (a court): walls round it, a floor only on its lowest storey, open above. New rooms: `PGC`, `STC`, `YRD` (outdoor), `PLS`, `PAV`, `PVU`; the storey-1 security wing swap; `DOK` removed. DOORS, OPENINGS, LADDERS, LINKS, `nav_zones()` and the measuring points per sections 3–7 |
| `scripts/levels/grand_bank/gb_shell.gd` | `edge_kind()` suppresses edges inside a skew band. New `_skew_walls(k)` and `_curved_walls(k)`: rotated boxes on `Shell<k>`, one `Buf` mesh per storey, wedge fills with `ConvexPolygonShape3D`. Skew parapets on 2. The round railing on 2. Slabs from the clipped cells |
| `scripts/levels/grand_bank/gb_links.gd` | The two balconies, the plank, the gangway, the drum ledge, the lantern drops |
| `scripts/levels/grand_bank/gb_outdoors.gd` | The yard railing and gateway, the fire escape's gangway and window, the colonnade's plinth, the portico floor, the moved alley paths' clearances |
| `scripts/levels/grand_bank/gb_ways_in.gd` | `roller_door`, `dock_door` and the escape window moved. The changed `approaches()` paths (`cellar`, `mail`, `kitchen`, `staff`, `bay`, `dock`, `escape`, `roof`) |
| **New** `scripts/levels/grand_bank/gb_silhouette.gd` | The massing that makes it not a box: domes, drums, lanterns, the vault humps (`sawtooth_solid`-style facets, walkable at 28°), the columns (one `MultiMesh`, colliders only on the 8 free ones), the screen wall's blind arches and engaged columns (one `Buf` per front). At most about 400 lines, with a `##` doc comment |
| `scripts/levels/grand_bank/grand_bank_level.gd` | One call, `GBSilhouette.build(self)`, after the shell and before batching |
| `scripts/levels/arch.gd` | Nothing, unless a `convex_prism()` helper earns its place. If it's added, it gets its own test |
| `tests/unit/test_grand_bank_rooms.gd`, `test_grand_bank_shell.gd`, `test_grand_bank_routes.gd` | Areas per section 3; storeys tile the *outline* (not the block); edge suppression; the stepped edges are all inside a band; door gaps on axis-aligned lines; the 4-joins-per-storey test with the new links |
| **New** `tests/unit/test_grand_bank_silhouette.gd` | The "not a box" checks below, from the tables (pure, no scene) |
| `docs/PERFORMANCE.md`, the main spec section 9, `docs/ASSET_MANIFEST.md` | "Grand Bank stage 2b" numbers; stage 2b in the staged build; the new kit list (domes, drums, column, blind arch panel, lantern, gangway, balcony, plank, the pigeon loft) |

**Touch points with stage 2.** Stage 2b edits rows that stage 2 might also touch:

- the storey-1 security wing (the key cabinet, the Clink's cell);
- the bay and the dock (the truck, the cash cage, the hand cart);
- `DOORS` and the rooms in `grand_bank_rooms.gd`.

**Ask for stage 2 to place props by room code plus an offset, not by absolute coordinates.** Then they follow the swap. Stage 2b never edits a B1 or B2 row, a shaft, or the hoist's door.

### Risks

| # | Risk | Likelihood | Mitigation |
|---|---|---|---|
| 1 | **Draw calls.** 1,040 now against 1,100. The new massing is in view from the street, the bridge and the roof | high | Shared materials. One `Buf` per storey for skew and curved walls, one per front for the screen dressing, one `MultiMesh` for every column. Lanterns in `Arch.glass` (opaque, batchable). No shadows from dressing bands. Expect +20 to +40 at the worst viewpoints. If a viewpoint goes over 1,100, land stage 3's district visibility (main spec section 8) first. Don't thin the design |
| 2 | **The navmesh on curved and skew walls.** Chords make many small edges; thin wedges at the joins; zones whose boxes cross a skew wall | medium | 1 m chords. Joints overlap, as in `Arch.curved_wall()`. Wedge fills are solid (no slivers). Zones keep the stage 0 rule: their edges cross only flat floor. Accept the bake if it's ≤ 300 ms (stage 1: 105 ms); 15/15 storey pairs still path |
| 3 | **Grid steps poke through a skew wall** | medium | The band thickness is the slope's deepest step (1.26 m, 1.41 m). A test asserts that every suppressed edge lies inside its band, and that no room cell edge on the outline is left unwalled |
| 4 | **Mirroring.** Rotated boxes, convex points and mesh winding on odd seeds | medium | Bases from mirrored end points (`Arch.wall`), convex points through `_m()` (`sawtooth_solid`), `Buf(mirrored)`. A windowed shot on seed 1 |
| 5 | **Ways in break** (the colonnade, the portico, the moved gates) | medium | `--dev-route-run` on 0, 1, 2 and 7. `ApproachCheck` sweeps the player capsule past every column |
| 6 | **Merge conflicts with stage 2** in `grand_bank_rooms.gd` | high | 2b starts after stage 2 merges. The touch points above |
| 7 | **The area tests** assert 10,500 within 2 % | certain | Change them to section 3's figures, and say so in the PR |
| 8 | **Courts make guards' sight odd** (windows into courts are open gaps) | low | That's intended: the control room's guard owns Staff Court. Stage 3 checks no guard sees through a wall |
| 9 | **The pigeons** are new behaviour hiding in a level spec | low | Stage 2b builds the court and a placeholder trigger. The noise event is a small separate PR with its own test, or it's cut |

### Acceptance criteria (measurable)

1. **Route runs:** `--dev-route-run --level=grand_bank` prints `[dev-route] done: 12/12 ways in clear` on seeds **0, 1, 2 and 7**.
2. **Stage 1 limits hold** (`docs/PERFORMANCE.md`, "Grand Bank stage 1"), measured the same way:

   | Measure | Limit |
   |---|---|
   | Navmesh bake | ≤ 300 ms |
   | Storey pairs a guard paths between | 15/15 on seeds 0 and 1 |
   | Nodes in the level | ≤ 4,500 |
   | Level build | ≤ 2 s |
   | Memory | ≤ 400 MB |
   | Host idle | ≤ 4 ms |
   | Draw calls, at every stage 1 viewpoint and at three new ones (the street from (10, 1.7, 16); the deck by the great drum; the yard) | ≤ 1,100 |
   | Frame, vsync on, at all of them | 60 fps, 1 % low 60 |

3. **Van to vault:** `--dev-walk-run` prints the shortest path inside **115–145 m** on seeds 0 and 1. The expected figure is the stage 1 one, 120.4 / 124.9 m.
4. **Areas:** G, 1 and 2-indoors are each within ±10 % of 2,688 / 2,432 / 1,536. The indoor total is within ±10 % of 10,672. B1 and B2 are exactly unchanged.
5. **"Not a box"**, in `test_grand_bank_silhouette.gd`:
   - **at most 80 %** of the G outline's length is axis-aligned (planned 79.4 %; today 100 %);
   - the **roofed share** of the 56 × 48 m rectangle at G is **at most 93 %** (planned 91.8 %);
   - **at least 3 of the rectangle's 4 corners** are not a square building corner (south-west round, north-east cut, north-west chamfered);
   - the street skyline has **at least 5 distinct top heights**, at least 0.5 m apart: the balustrade 8.65, the storey-2 parapet 12.35, the great drum 13.6, the pavilion lantern 15.3, the great lantern 20.6;
   - **3 courts** (Pigeon Court, Staff Court, the yard), each with window or door gaps from **at least 2 different indoor rooms**, and **at least 8 indoor rooms** with a gap onto a court, the yard or the round void (counted from `DOORS`).
6. **The rules:**
   - no gate obstacle stands in a skew or curved wall (a test over `GBWaysIn`'s gates);
   - every designed drop is ≤ 4.8 m;
   - every hump's edge slope is ≤ 30°;
   - the colonnade's and the portico's gaps are ≥ 1.8 m clear.
7. `tools/check.sh` prints `CHECK PASSED`, and the qa-reviewer pass's real findings are fixed (the owner's testing rule for the Grand Bank).

### Screenshots (windowed, seed 0 unless noted, `--shot=PATH --shot-at=6`)

The player spawns facing north (−z), so each viewpoint stands south of its subject.

| # | What | Flags |
|---|---|---|
| 1 | The street front: screen wall, portico, both domes | `--start-at=10,0,16` |
| 2 | The same on seed 1 (mirrored) | `--start-at=-10,0,16 --seed=1` |
| 3 | The colonnaded corner and the kiosk | `--start-at=-30,0,10` |
| 4 | The east lane: the angled wall receding, the notch, the gangway overhead | `--start-at=33,0,-10` |
| 5 | The yard and the roller door, from inside the railing | `--start-at=27,0,-25` |
| 6 | Pigeon Court through the loans hall's window | `--start-at=-17,0,-14` |
| 7 | Staff Court from the control room | `--start-at=19,3.7,-14` |
| 8 | The rotunda: the round void, the bridge, the drum | `--start-at=0,7.4,-2` |
| 9 | The roof from the belvedere: the great dome, the humps | `--start-at=-4,11.1,2` |
| 10 | The plank across Pigeon Court | `--start-at=-17,11.1,-17` |
| 11 | Aerial, from the south-west at about 60 m, to show the outline, the courts and the domes | the local-only free camera used in stages 0 and 1 (not committed) |

Each one goes in the PR, with its draw-call count from `--perf=12` at the same place.

---

## 9. Sketches

### Ground floor (G)

1 character = 1 m east–west; 1 line = 2 m north–south, so angles look steeper than they are. Generated from section 3's outline, then labelled by hand.

```
  x:   -36 -32 -28 -24 -20 -16 -12 -8  -4  0   4   8   12  16  20  24  28  32  36
 z -52                               back lane
 z -50
 z -48            ###=#####################=################=#!!!!!!!!!!
 z -46          ##                     LOK lockers         PLS#~~~~~~~~!
 z -44         #                                               #YARD~~~!
 z -42         # CAN kitchen                                   #~~~~~~~!
 z -40         #           W    STA                 STB E   h   #~~~~~~
 z -38         #           C                            C       #d~~~~~
 z -36         #           O                            O       #R~~~~~ <gate
 z -34         #                       COR core                  ##~~~~
 z -32         #                                                   #~~~!
 z -30  alley  = MAI mail                                   BAY    #~~~!
 z -28         #                     CSH cash office                #~~!
 z -26         #                                                     #~!
 z -24         #       ''''''                              ''''''    #~!
 z -22         #       'PIGEON       TLR tellers           STAFF'     #!
 z -20         #       ''''''                              ''''''     #
 z -18         #                                                      =
 z -16         #                                                      #
 z -14         #LOA loans                                 SEC security#
 z -12         #                      HAL  atrium                     #  east
 z -10         #                                                      #  lane
 z  -8         #                                                      #
 z  -6       o  # CAF       ATM           (S)            SDR reception#
 z  -4        o  ##                                                   #
 z  -2         o   ######=###=######=######O#####=#############=#######
 z   0            o o              ................
 z   2               K             o    o    o    o
 z   4                                  [VAN]
 z   6                     street
```

**Key:**

| Symbol | Meaning |
|---|---|
| `#` | the outer wall |
| `'` | a court (Pigeon Court west, Staff Court east) |
| `~` | the Bullion Yard |
| `!` | the yard's railing on the old block line |
| `=` | an outside door |
| `O` | the revolving door |
| `R` / `d` | the roller door and the hoist vestibule in the notch |
| `h` | the hoist |
| `o` | a column (the colonnade at the south-west, the portico in front) |
| `.` | the pavilion, overhead on 1 and 2 |
| `K` | the subway kiosk |
| `(S)` | the statue |

The dock door is the `=` at (17, −48).

### The roof (11.1) and the terrace ring (7.4)

The same scale.

```
  x:   -36 -32 -28 -24 -20 -16 -12 -8  -4  0   4   8   12  16  20  24  28  32  36
 z -50                               back lane
 z -48            ,,,,,,,,,,,,,,,,,,,,,,,,,,,,,,,,,,,,,,,,,,,,~~~~~~~~~
 z -46          ,,,,,,,,,,,,,,,,,,,,,,,,,,,,,,,,,,,,,,,,,,,,,,,~~~~~~~~
 z -44         ,,,,,,,,PPPPPPPPBBBB################HHHHHHHHHHHH,~~~~~~~
 z -42         ,,,,L,,,PPPPPPPPBBBB                HHHHHHHHHHHH,~~~~~~~
 z -40         ,,,,,,,,PPPPPPPPBBBB    MMMM        HHHHHHHHHHHH,,~~~~~~
 z -38         ,,,,,,,,PPPPPPPPBBBB    MMMM        HHHHHHHHHHHH,,~~~~~~
 z -36         ,,,,,,,,PPPPPPPPBBBB                HHHHHHHHHHHH,,~~~~~~
 z -34         ,,,,,,,,PPPPPPPPBBBB                HHHHHHHHHHHH,,,,~~~~
 z -32         ,,,,,,,,PPPPPPPP         cccccc                #,,,,,~~~
 z -30         ,,,,,,,,PPPPPPPP        cccccccc               #,,,,,=== ffff
 z -28         ,,,,,,l,PPPPPPPP        ccccLccc               #,l,,,,~~ ffff
 z -26         ,,,,,,,,PPPPPPPP         cccccc                #,,,,,,,~ ffff
 z -24         ,,,,,,,,:::|::                              ::::::,,,,,~ ffff
 z -22         ========:::|::          OOOOOOOO            ::::::,,,,,, ffff
 z -20         ========:::|::       O************O         ::::::,,,,,, ffff
 z -18         ========#          OO**************OO          #,,,,L,,, ffff
 z -16         ================  OO****************OO         #,,,,,,,, ffff
 z -14         ================  D******************O         #,,,,,,,, ffff
 z -12         ====L=======L===  O*********L********O         #,,,,,,,, ffff
 z -10         ================  OO****************OO         #,,,,,,,, ffff
 z  -8         ,,,,,,,,========   OO**************OO          #,,,,,,,,
 z  -6          ,,,,,,,========#### O************O ############,,,,,,,,
 z  -4           ,,,,,,,,,,,,,,,,,,#   OOOOOOOO   #,,,,,,,,,,,,,,,,,,,,
 z  -2             ,,,,,,,,,,,,,,,,#     oooo     #,,,,,,,,,,,,,,,,,,,,
 z   0                             ######ooLo######
 z   2
 z   4                     street
```

**Key:**

| Symbol | Meaning |
|---|---|
| `,` | the terrace ring at 7.4 m |
| `=` | a walkable vault hump (the Long Room on the west terrace, the boardroom on the deck) or the gangway over the yard |
| blank | the deck at 11.1 |
| `#` | a deck parapet |
| `O` / `*` | the great drum and dome over the rotunda |
| `o` | the pavilion's drum, with the belvedere round it |
| `c` | the lounge's saucer dome |
| `L` | a lantern (a drop) |
| `D` | the drum ledge's door |
| `:` | a court, open to the sky |
| `\|` | the plank across Pigeon Court |
| `P` | the plant deck |
| `B` | Stair A's bulkhead |
| `M` | the lift machine room |
| `H` | the helipad |
| `l` | a terrace ladder |
| `f` | the fire escape |
| `~` | the yard below |

---

## 10. The calls I made (the owner is hands-off)

1. **The angled side is the north-east, 1:3, 22 m plus a notch,** not a whole side at 30°. The hoist, the dumbwaiter, the mail chute and the marble stair pin every longer cut. Moving any of them would disturb stage 2's vault layers, and the owner asked for the core not to move.
2. **B1 and B2 keep the rectangle,** under the pavement and the yard. Nobody sees a basement's outline, and stage 2 is anchored there.
3. **The rounded corner is south-west, opposite the cut,** so the plan isn't symmetrical. On mirrored seeds it's south-east. Either way it faces the street, where the van is.
4. **Thick walls (1.3–1.45 m) on every non-axis side,** so the 1 m grid stays the single source of rooms and the steps disappear. It's also the reference's own poché.
5. **No gate in a skew or curved wall.** Gates stay axis-aligned in reveals, so no obstacle needs rotating.
6. **Two interior courts, 6 × 6 m, plus the yard.** Bigger courts would break the 10 % area limit on G and 1. A third interior court would displace a set piece or a keyholder.
7. **The rotunda is round only at storey 2.** On G and 1 the grand stairs need the square void.
8. **Vault humps rise 1.0 m and are walkable.** Lanterns are the existing skylight with a glass box. The designed-drop limit becomes 4.8 m.
9. **The roller door shrinks from 8 m to 5 m,** and the truck parks in the yard. The cart, not the truck, is what has to fit.
10. **The Clink moves next to Staff Court,** so the owner's break-out has a place and a route.
11. **The pigeons are a stretch goal** inside 2b: the court earns its place without them.

---

## 11. Stage 2b: the result (2026-12-01)

Built as specified, with the changes below. Measured with the same methods as stages 1 and 2; full numbers in `docs/PERFORMANCE.md`, "Grand Bank stage 2b".

### Bolder than this addendum: the outline

The brief asked for "at most 70 % axis-aligned" against this addendum's 79.4 %. I checked whether the pins could move so the angled side runs longer:

- **The hoist can't move** without moving the counting room (B1) and the plant room (B2), which stage 2 anchors (the hoist's three stops, its panels, the cart's route). A 1:3 cut starting further south (z -12) would put the staff entrance (28, -18) and the fire escape's door and window in the skew wall, and leave no axis-aligned reveal for any of them. It gains 3 m of angled wall; not worth three moved gates.
- **So the extra came from the corners instead**, which pin nothing below ground:

| # | Segment | Length | vs. the addendum |
|---|---|---|---|
| 1 | the round south-west corner, centre (-16, -12), **r 12** | 18.8 m | r 8: 12.6 m |
| 2 | the south front (-16, 0) → (24, 0) | 40 m | |
| 3 | **a south-east chamfer** (24, 0) → (28, -4), 45° | 5.7 m | new |
| 4 | the east front (28, -4) → (28, -21) | 17 m | |
| 5 | the angled side (28, -21) → (24, -33), 1:3 | 12.6 m | same |
| 6 | **the notch's cheek, 45°** (24, -33) → (22, -35) | 2.8 m | was 2 m axis-aligned |
| 7 | the notch's back (22, -35) → (22, -39): the roller door, **2.8 m** | 4 m | 6 m; a 5 m door |
| 8 | the angled side (22, -39) → (19, -48) | 9.5 m | same |
| 9 | the back lane (19, -48) → (-22, -48) | 41 m | |
| 10 | **the north-west chamfer** (-22, -48) → (-28, -42), 45° | 8.5 m | 5.7 m |
| 11 | the alley (-28, -42) → (-28, -12) | 30 m | |

- **Perimeter 190.0 m, 132.0 m axis-aligned: 69.5 %** (the addendum: 79.4 %; stage 1: 100 %).
- **What it cost, and why it stops there:** G's floor is the binding constraint. Each cut corner costs floor, and G must stay within 10 % of 2,688 m². G is **2,423 m², −9.9 %**; one more square metre of chamfer anywhere breaks it. The south-east chamfer can't grow past 4 m: at 5 m its thick wall would touch the marble stair's railing.
- **What moved for it:** the cafe's street door is a gap in the curve, (-20.1, -0.72); the kitchen door went from (-22, -48) to (-19.5, -48); the renovation hole on 1 went to (-20..-18, -39..-37); a wall clock went to (-17, -47.7); the roller door is 2.8 m (a cart is 1.2 m wide), centred (22, -37.25). The marble stair can now only be walked round on its west side.

### Other calls made while building

1. **The thick walls are drawn as rotated boxes, not a mesh per chord.** Their faces go into one mesh per storey in the walls' material, so they batch with the walls. Inner walls that run into a thick wall stop at its centre line (`GBShell._trim_end`), so nothing pokes through its outer face.
2. **The rotunda's void is the cells wholly inside r 8**, so the floor never has a hole outside the round railing. The railing is 24 straight lengths, open where the bridge crosses.
3. **The Long Room's hump is narrower than the terrace** (5.6 m, rise 0.75, 30°), with a 1.2 m walk either side: the `scaffold` way in walks beside it, not over it. The addendum had it span the terrace, but a barrel's end is a vertical face, so a walk over its length meets a 1 m step.
4. **The boardroom's hump stops 1 m short of the roof's south parapet** (z -15..-5), so its crown isn't level with the parapet's top over a 4.7 m drop.
5. **The giant order stands in front of the pavilion, not inside it:** the portico's columns are at z 3.55, against the pavilion's wall above the ground floor, not at z 2.6 (inside the pavilion room). The van's start point moved to (0, 4.4) to clear them.
6. **The front terrace's doors from the Founder's Room are on the gallery's south strip** at (±8, -2), not at (±8, 1.5): at z 1.5 there's no terrace, only the street.
7. **The president's desk and safe moved south of Staff Court** (16, -14.5) and (19.4, -16.5); the signet stamp and the vault key's stand-in moved with the desk. **The armoury's key cabinet** moved to the notch's wall (21.6, 1, -37), in the swapped armoury.
8. **The janitor's vent moved 1 m east** to (-13, -24): at x -14 it straddled Pigeon Court's corner.
9. **The massing is one mesh per material** (the domes, the drum, the humps, the screen wall's arches and cornice, the lanterns' caps), and every column is one MultiMesh: 21 columns, 13 colliders. Only the stone and the domes cast shadows.
10. **The storey cull now hides the shell's own batches** (`GBStoreyCull.sees_shell`): from upstairs no basement wall or slab is drawn, from the ground floor not the vault level, from a basement nothing above the first floor's slab. The street's own slab counts as the ground floor's. That is what keeps the street under 1,100 draw calls.
11. **Ladders, not drops, from the terraces onto the courts' balconies** (`PigeonLadder`, `StaffLadder`, both ways): a jump over a low rail carried a player past a 2 m balcony and 7.4 m down into the court (the QA pass simulated it).
12. **Staff Court's ground-floor doors are gated** (`staff_court_door`, a card door with a push-bar on the lobby's side; `staff_court_bay`, lockpicks): with the ladder, the court was otherwise a 13th way in past every gate. Pigeon Court's open door leads only into the public loans hall, and the mail room's back door is locked.
13. **The pavilion window is 0.5 m to 2.5 m** (a jump didn't clear a 0.9 m sill, and a 1.7 m opening was too low to stand in).
14. **Parapets near the humps are raised to 2.1 m** (`PARAPET_STEPS`: the Long Room's sides, every side of Pigeon Court on the roof but the plank's ends, the roof's west and south edges by the boardroom), and the boardroom's hump runs z -15..-7: a jump from a crown (12.1 m) cleared a 1.25 m parapet. The glazed ridge on the deck has a 1.4 m curb and solid glass, for the same reason.
15. **On storey 2 the angled parapet keeps the rooms' full-height walls** inside it, and the vice-presidents' north-east corner (x 18..20, z -44..-40) is terrace, so the ring passes the angled corner. The ring is closed except at the pavilion, where it goes through the gallery's glass doors.
16. **The front is windowless:** blind arches, niches and balustrades; the light comes from the roof (lit lanterns, lit lunettes in the drum, a spot and one omni light in the rotunda, a small light in each court: none casts shadows). The colonnade has five columns (130°..190°), sweeping on into the alley; the attic over the portico steps back with short columns and niches.

### Not built in 2b

- **The pigeons** (the stretch goal): Pigeon Court has the loft and the bins, but no flock or noise.
- **The yard's truck, hand cart, pallets and dumpster**, and the armoury's window in the notch.
- **The Clink's cell** inside the Clink (stage 3's jail).
- **The bank's name on the pavilion's frieze**: lettering is in `docs/ASSET_MANIFEST.md`.
- **Wider courts.** At 6 × 6 m and 11 m deep the courts read as light wells from inside, not courtyards. Widening one to about 9 m doesn't fit without re-planning stage 2: Staff Court grows into the car bay, the Clink, the vice-presidents' offices and the east terrace ladder; Pigeon Court into the west corridor (the kitchen and mail routes) or the west terrace walk (the scaffold and signet routes). Recommended for stage 3: widen Staff Court north into the bay and move the Clink with it.
