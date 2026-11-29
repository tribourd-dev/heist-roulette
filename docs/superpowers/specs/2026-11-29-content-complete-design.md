# Content complete: the Casino, the Armored Truck Depot, new tools, variants, difficulty, objectives — design

> Date: 2026-11-29 · Status: approved (the owner delegated design calls to the team lead; anything marked **[call]** can be overruled in review) · Issue #80 · Builds on the levels + hostages spec (the level framework, obstacles, civilians, keyholders) and the van tools spec

## Intent

1.0 needs enough variety that the twentieth heist still surprises the crew. There are three kinds of variety, and this spec adds all of them:
- **Different targets** that ask for different tools and plans: the Casino (crowds, keycards, lasers) and the Armored Truck Depot (open yard, heavy loot, a truck to crack).
- **The same target playing differently**: seeded layout variants and difficulty tiers.
- **Different personal goals**: about 30 objectives, so your secret objective rarely repeats.

The rule from the van tools spec still holds. Every essential lock has a **clean way** (the right tool, quiet) and a **dirty way** (no tool, slower, louder, or the alarm). A missing tool costs time and stealth; it never makes the heist unwinnable.

## Goals

- **Two new targets**, each with at least one new tool/obstacle pair, both playable end to end and run by `--dev-tools-run --level=<id>`.
- **Four new tools**, for ten in total: a keycard cloner, a hydraulic spreader, an EMP and smoke grenades.
- **2–3 layout variants per target** from a seed the host shares, shown at the reveal, plus a `--seed=N` flag.
- **Difficulty tiers** (Easy, Normal, Hard), picked by the host at staging, with a tuning table.
- **About 30 crew objectives**, each with a tracker rule and a test, and sabotage tasks for every level.

## Non-goals

- Procedural layouts. Variants pick between hand-made options; nothing is generated.
- New core systems (vehicles, guard dogs, disguises). Those are post-launch ideas.
- Art. Everything stays greybox until the M7 kit is applied per target.

## Approaches

### Variants

| | Approach | Trade-offs |
|---|---|---|
| **A** | **Seeded options**: each level declares a few independent choices (guard route set, loot placement set, which truck or case holds the jackpot, camera angles, civilian spawns), plus a **mirror** flag that flips the whole layout left to right. The seed picks every choice. | Cheap, testable, and every combination stays hand-checked. Mirroring doubles the layouts for free. The level scripts need one rule: build through the helpers, which apply the mirror. |
| B | 2–3 fully separate hand-built layouts per target. | The biggest difference between variants, but 2–3× the level design and art work, and 2–3× the tests. |
| C | Procedural rooms. | A non-goal: hard to balance and test. |

**Picked: A [call].** `variant = seed`. The mirror flag is `seed & 1`, and the choices come from `RandomNumberGenerator.seed = seed`.

### Difficulty

| | Approach | Trade-offs |
|---|---|---|
| **A** | **Three tiers that scale existing numbers** (detection speed, police time, guard count, the witness meter), with a payout multiplier. | Tunable in one table, and nothing new to learn. |
| B | Modifiers the crew stacks themselves. | Flexible, but a UI and balance project of its own. It's a post-launch candidate. |

**Picked: A.**

## Rules

### New tools

| id | Name | Use | Where it matters |
|---|---|---|---|
| `keycard_cloner` | Keycard cloner | Stand within 2 m of a **staff** civilian (clerk, dealer, mechanic) for 2 s, unseen by them, to load a card. Then hold E on a keycard door for 1 s to open it, quietly. One load opens one door. | Casino: the cage and the count-room doors |
| `spreader` | Hydraulic spreader | Hold E on an armoured truck's rear doors for **10 s**, quietly. | Depot: the trucks |
| `emp` | EMP | Throw it (Q). Everything electronic within **6 m** (cameras, laser grids, electric locks) is off for **20 s**. Then it's spent until Play again. | The Casino's lasers; cameras everywhere |
| `smoke` | Smoke grenade | Throw it (Q). It makes a **5 m** cloud for **15 s** that blocks the sight lines of guards, cameras and civilians. Then it's spent until Play again. | Anywhere: covering a dirty way, or breaking a chase |

- The EMP and the smoke are the first **consumables**: an item with `charges = 1`, used by throwing it. Its effect starts where it lands.
- Everything from the van tools spec still applies: one hand slot, take with T, and so on.
- The van carries all ten tools at every target. The brief hints at what's needed, as before.

### The Casino (`casino`, "The Golden Ace")

About 34 × 24 m north of the shared street. The back entrance is a staff door; the front is a public entrance on the street.

- **Gaming floor**: 2 dealers and 6 gamblers (civilians, so lots of witnesses), 2 guards, and 3 cameras.
- **The cashier cage**: a keycard door. Behind it are 4 cash bags ($2.5k each). Clean: the cloner. Dirty: break the door (3 s, loud, noise 15 m), or the **pit boss** (a keyholder), who opens it in 12 s and trips the alarm.
- **The count room**: a keycard door, then a **laser grid** in front of the money carts (2 heavy bags, $8k each). Touching a laser trips the alarm. Clean: the **EMP** (20 s window), or the **laptop on the security panel**, which turns off the cameras **and** the lasers here. Dirty: walk through and trip it.
- **Security office**: the panel (laptop).
- **Hostage area**: the staff room.
- **Brief**: "CAGE — keycard access" / "COUNT ROOM — lasers, keycard" / "FLOOR — crowded, watched" / "STAFF — a pit boss with access".

### The Armored Truck Depot (`depot`, "Ironclad Depot")

An open yard about 40 × 30 m, fenced, with a garage, a guard booth and an office.

- **The yard gate**: a chained gate (bolt cutters, or force it). A guard booth with a guard who watches the gate; a camera on the yard.
- **The garage**: **3 armoured trucks**. Only **one** carries the shipment, and which one depends on the variant. A truck's rear doors open with the **spreader** (10 s, quiet). Dirty: the **driver** (a keyholder) opens one in 10 s and trips the alarm, or **thermal-drill the lock** (12 s, loud: noise 15 m). Each loaded truck holds 4 heavy cash crates ($6k each).
- **The office**: the panel (laptop), and the **dispatch board**. Reading it (E, 2 s) shows which truck is loaded. Otherwise the crew guesses, or opens all three.
- **Guards**: 3 (booth, yard, garage). Civilians: 2 mechanics and the driver.
- **Hostage area**: the break room.
- **Brief**: "YARD — chained gate" / "TRUCKS — three, one loaded" / "DISPATCH — the office knows which" / "STAFF — a driver with keys".

### Variants

- `Level.variant_options()` declares the level's choices, e.g. `{"guard_routes": 2, "loot_set": 3, "jackpot": 3}`. Building with `variant` (the seed) picks each one and sets the mirror flag.
- The **mirror** flips x for everything built through the Level helpers: walls, boxes, obstacles, guards, cameras (their yaw too), loot and civilians. The shared street isn't mirrored; it's symmetric.
- Bank: 2 guard route sets × 2 loot spreads × mirror. Jewelry: 3 case-value spreads × 2 guard routes × mirror. Casino: 2 guard routes × cage/count-room camera angles × mirror. Depot: jackpot truck 1–3 × 2 guard routes × mirror.
- The host picks a seed at random for each Play again (or uses `--seed=N`). `heist.seed` is synced, and clients build from it.
- The seed is shown at the reveal ("Seed 48213 — mirrored"), so a crew can replay a layout. `--dev-*` runs use seed 0 (no mirror, the first option of everything), so the scripted runs stay stable.

### Difficulty

| Tier | Guard & camera detection | Police timer | Extra guard | Witness meter | Payout (take + job done) |
|---|---|---|---|---|---|
| **Easy** | × 0.7 speed | 120 s | — | 2.0 s | × 0.75 |
| **Normal** | × 1.0 | 90 s | — | 1.5 s | × 1.0 |
| **Hard** | × 1.35 | 70 s | +1 per level (an extra route) | 1.0 s | × 1.5 |

- The host picks the tier on a **tier sign** next to the job board (hold E). It's synced as `heist.difficulty` and shown in the brief banner.
- Objective payouts and the saboteur's pay don't scale [call], so the saboteur's win/loss stays a fixed, non-griefing reward.

### Objectives (to about 30)

Every objective is judged from heist events, like the current ones. **New loyal (green):**

| id | Text | Rule (events) |
|---|---|---|
| `quiet_entry` | Open a locked door or gate without making noise. | `door_picked`, `gate_cut`, `keycard_door_opened` by you |
| `tool_master` | Use 3 different tools during the heist. | distinct tool uses by you |
| `hostage_taker` | Tie up 2 civilians. | `hostage_tied` by you ≥ 2 |
| `negotiator` | Earn the crew police time with a hostage. | `hostage_bonus` (> 0) for a hostage you tied |
| `last_out` | Be the last crew member into the van, and escape. | the order of the escape |
| `big_score` | The crew secures at least $30,000. | outcome cash |
| `safecracker` | Open the safe or a truck yourself. | `safe_drilled`, `truck_opened` by you |
| `card_shark` | Clone a keycard and use it yourself. | `keycard_cloned` + `keycard_door_opened` by you |
| `dispatcher` | Read the dispatch board. | `dispatch_read` by you |

**New chaos (yellow):**

| id | Text | Rule |
|---|---|---|
| `loudmouth` | Break something open the loud way. | `door_broken`, `gate_forced`, `case_smashed` or a loud lock drill, by you |
| `butterfingers` | Throw a bag of loot. | `bag_thrown` by you |
| `smoke_show` | Use a smoke grenade. | `smoke_used` by you |
| `freed_hostage` | Untie a hostage. | `hostage_untied` by you |
| `hands_full` | Take something from a teammate's hands. | `bag_taken` or `tool_taken` by you |
| `getaway_driver` | Be the one who drives off (holds E on the van). | `escaped_by` = you |
| `lights_out` | Black out a camera with the EMP or the jammer. | `camera_jammed` / `emp_hit_camera` by you |
| `crowd_pleaser` | Get seen by a civilian but don't get reported. | a civilian witness meter on you > 0.5, and the heist ends without a `civilian_reported` about you |
| `wrong_truck` | Open a truck with nothing in it. | `truck_opened` with `empty = true` by you |

That's **11 existing + 18 new = 29**. Each level's `objective_ids()` lists only the ones its obstacles make possible.

**Sabotage tasks**: 6–8 per level, as now. The Casino gets "Trip the lasers", "Let the pit boss see you", "Waste the EMP". The Depot gets "Open the wrong truck first", "Make sure the spreader stays in the van", "Leave the gate chained".

## Testing

- `test_difficulty.gd`: each tier's applied values, the payout multiplier, staging-only changes.
- `test_variants.gd`: same seed → same layout; mirror symmetry (every built node's x is negated); every option of every level builds, and loot positions stay on the floor and reachable (inside the building's bounds).
- `test_casino.gd`, `test_depot.gd`: every clean and dirty way per obstacle, the keyholders, the dispatch board.
- `test_new_tools.gd`: cloner load rules, EMP radius and duration, smoke blocking sight lines, consumables spent and reset.
- `test_objectives_m9.gd`: one test per new objective rule.
- `--dev-tools-run --level=casino|depot` scripted runs.

## Open questions (for playtests)

- Is the smoke too strong in chases? Watch the alarm-to-escape times in the heist log.
- Is a three-way truck guess fun, or just frustrating without the dispatch board?
