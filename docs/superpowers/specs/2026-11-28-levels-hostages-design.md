# Levels + hostages: level framework, Jewelry Store, civilians, hostages — design

> Date: 2026-11-28 · Status: approved (the owner delegated M5 design calls to the team lead; everything marked **[call]** can be overruled in review) · Builds on `2026-11-28-saboteur-design.md` and `2026-11-28-van-tools-design.md`

## Intent

This is project 3 of the owner's vision. Two things happen here.

The game gets **more than one target**. The tool rack only means something when the job changes: the bank wants the drill and laptop, and the next job wants the glass cutter and bolt cutters. The crew reads the brief and has to plan.

The target also gets **people in it**. Civilians make a place feel inhabited and are a risk: they can see you and report you. That's what makes **hostages** worth taking. The owner's vision already has hostages ("tie them up with the other hostages"), and the teller from M4 showed the pattern: grab a person, move them, and it costs you.

What success feels like: a quiet casing phase where someone says "the clerk saw me, grab her before she gets to the guard". Then a loud phase where a full hostage room buys the crew the extra seconds they need. And the saboteur quietly untying a hostage on the way past.

## Goals

- A **level framework**: `heist.gd` keeps the rules, and each target is its own script that builds its layout and provides its data. The bank becomes the first level with no behaviour change.
- The **host picks the target** at staging. Everyone loads the same level, and Play again keeps it.
- The **Jewelry Store**: a second target, playable end to end. It needs different tools (glass cutter, bolt cutters) and has a different dirty way in.
- **Civilians**: idle, witness (report the crew if they get away), panic on the alarm.
- **Hostages**: grab and tie civilians, move them to the level's hostage area, where they buy time once the police are coming. Tied *players* can be dragged there too.

## Non-goals

- More than two targets (Casino and Armored Truck Depot are M9).
- Level variants or randomised layouts (M9).
- Hostage negotiation, executions or hostage deaths. Nobody is ever harmed. This stays a heist comedy.
- New art. Everything is greybox, like the bank (M7 does art).
- Pathfinding upgrades for guards. Civilians use the same navmesh and NavigationAgent3D as guards.

## Anti-goals

- **A level that needs `heist.gd` edits.** Adding a target should be one new script plus a registry line. If the Jewelry Store needs a rule in `heist.gd`, that rule belongs to every level and is named generically.
- **Civilians as a guaranteed alarm.** A witness always gives the crew a window: they *run to report*, and the crew can catch them.
- **Hostages as free time.** Each hostage needs two crew members (one holds, one ties) or one slow tie, a walk, and the risk of being seen. The time bonus is capped.
- **Hidden-information leaks.** The target choice, the brief and the hostage count are public. Nothing about roles changes.

## Approaches

### How a level is authored

| | Approach | Trade-offs |
|---|---|---|
| **A** | **A level script per target** (`scripts/levels/bank_level.gd extends Level`) that builds its layout in code with the same `_box`/`_wall` helpers, and returns its data (spawns, guards, loot, brief, tools needed, sabotage tasks, civilians, hostage area). | Matches how the bank is built today. Text diffs merge well (no `.tscn` conflicts, which CLAUDE.md warns about). Testable headless. Layout is harder to *see* while editing, but `--shot` covers that. |
| B | A `.tscn` per target, with marker nodes (`Marker3D` named `Guard_1`, `Loot_3` …) read at load. | Visual editing in the Godot editor. But `.tscn` conflicts are painful with several people and Claudes in parallel. Behaviour (obstacles) still needs a script. Two places to look for one level. |
| C | A pure data `Resource` (`.tres`) per target, with one generic builder. | Very uniform. But every obstacle type has to be expressible as data up front, which is premature with two levels. |

**Picked: A [call].** It's the smallest step from today's code and the safest for parallel work. Once the art pass (M7) brings real meshes, a level script can instance a `.tscn` for its art while keeping its rules in code, so B's strength can be added later without a rewrite.

### How the host picks the target

| | Approach | Trade-offs |
|---|---|---|
| **A** | **A job board at the van**: a second interactable beside the brief. The host holds E to switch to the next target, and the level swaps under everyone during staging. | In-world, matches "gather at the van". Everyone sees the brief change, so planning starts right there. The level is rebuilt on every peer while connected (see Networking). |
| B | A target picker in the main menu before hosting. | Simplest network-wise (the level is fixed before anyone joins), but the crew can't plan together, and changing target means re-hosting. |

**Picked: A [call].** Planning together at the van is the point of M4. The rebuild is safe because staging has no live state worth keeping (no loot moved, guards idle).

## Rules

### The level framework

A level is a `Node3D` script extending `Level` (`scripts/levels/level.gd`). `heist.gd` creates the current one as a child named `Level`, and asks it for everything level-specific:

| `Level` provides | Notes |
|---|---|
| `id`, `display_name` | `"bank"` / "First National Bank", `"jewelry"` / "Lumière Jewellers" |
| `build()` | Walls, floor, cover, the navmesh region; called once on every peer. |
| `brief() -> Array[String]` | The job-brief lines (staging banner and van board). |
| `spawn_points()`, `van_zone()` | The street, van and green zone are **shared**: every level puts its building north of the same street, so staging looks the same everywhere [call]. |
| `guards()`, `cameras()`, `loot()` | The same data the bank builds today: route, position + yaw, position + value + kind. |
| `civilians()` | Spawn points and wander points per civilian; see Civilians. |
| `hostage_area() -> AABB` | Floor area where hostages count. |
| `sabotage_tasks()` | Moves `SabotageTasks.BY_LEVEL` into each level. |
| `objective_ids()` | Which crew objectives make sense here. For example, "drawer_thief" is bank-only. |
| Obstacles | Each level adds its own obstacle nodes, which are **interaction providers** (group `interaction_providers`, `get_interaction` / `request_interact`), like the teller and restraints. `heist.gd` stops special-casing `vault`, `panel` and `office_door` by name, and the bank's obstacles move into small reusable scripts (`scripts/gameplay/obstacles/`): `vault_door.gd`, `security_panel.gd`, `locked_door.gd`, and new `display_case.gd`, `chained_gate.gd`. |

Generic rules stay in `heist.gd`: states, the police timer, the alarm, cash and securing, the one hand slot, the van tools (all six, on the rack at every level), escape, restart.

- **Registry**: `Levels.ALL := {"bank": BankLevel, "jewelry": JewelryLevel}` in `scripts/levels/levels.gd`, in board order.
- **Dev flag**: `--level=ID` (host) picks the target at startup, with a test in `test_network.gd`.

### Picking the target (networking)

- `heist.level_id` is synced (host → everyone), and starts at `"bank"`.
- The **job board** stands at the van, beside the brief. During staging the host sees "Hold E — Next job: Lumière Jewellers". Other players see the current job's name with no prompt.
- On a change, every peer frees the old `Level` node and builds the new one. Nodes keep **deterministic names** (`Level/GuardHall`, `Level/Loot3` …), so code-built synchronizers line up. Players are respawned at the van, and the tools go back on the rack.
- A client that joins during staging builds whatever `level_id` it receives first. Clients can't join mid-heist (the current rule).
- Play again keeps the target. Only the host, at staging, can change it.

### Civilians

A civilian is a host-simulated `CharacterBody3D` (`scripts/gameplay/civilian.gd`), synced like guards (`net_position`/`net_yaw` with NetInterp), on collision layer 2 so the interact ray hits them.

| State | What they do | Goes to |
|---|---|---|
| **IDLE** | Stand at their spot, or wander between the level's wander points (2–3 m/s, pauses of 3–8 s). | WITNESS when they see a crew member acting suspiciously (see *What they notice*) |
| **WITNESS** | Stop and stare; a "!" meter fills over **1.5 s** while they keep seeing someone. Losing sight drains it. | RUN when full |
| **RUN** | Run (4.0 m/s, a bit slower than a sprinting player) to the **nearest guard**, or to the level's report point if no guard is free. Reaching it raises the alarm: "A civilian alerted security!" | PANIC (alarm) |
| **PANIC** | On the alarm, from any state: crouch where they are and cower. They're never chased or caught by guards. | (stays) |
| **HELD / TIED** | As hostages, below. | — |

- **What they notice [call]**: a civilian only notices a crew member who is **carrying loot or a tool, or using an interaction** (picking a lock, cracking the vault, grabbing someone). Walking around empty-handed is fine: the crew look like customers until they act. This makes civilians a planning problem ("do it out of sight") rather than a wall, and it gives the brief a "staff and customers inside" line that matters.
- Vision: 9 m, 70° cone, line of sight (the guard check, smaller).
- Civilians witness only while CASING. Once the alarm is on, they panic.
- **Interception**: a running civilian can be grabbed (below). That cancels the run.
- The **teller** becomes a civilian with one extra ability: she opens the vault when escorted there (M4 rules unchanged: grabbing her still trips the alarm through the panic button). The generic name for this is a **keyholder**: a civilian with `opens: "vault"` and an open time [call].

### Hostages

- **Grab**: hold E on a civilian (0.5 s) → held. They follow you ~1.2 m behind while you keep holding E, like the teller. Letting go releases them; a released, untied civilian goes to RUN (CASING) or PANIC (alarm).
- **Tie**: one crew member can tie a **held civilian** by holding E for **3 s**; it's faster than the two-person rule for players, because civilians don't struggle [call]. A tied civilian sits where they were tied and can't witness.
- **Untie**: anyone can untie a civilian (hold E, 3 s). That's a deniable saboteur move. The untied civilian runs (CASING) or flees out of the building (alarm).
- **Move a tied civilian**: hold E on them to **drag** them. They follow you, and you move at carry speed (3.4, no sprint or jump). It uses your hand slot, so you can't carry loot or a tool at the same time.
- **The hostage area**: each level has one, a marked floor zone (bank: the back corridor behind the counter; jewelry: the stock room). It's shown as a dim red floor decal with a "HOSTAGES" label.
- **What hostages are for [call]**:
  1. **Silence**: a tied civilian can't witness or run. Tying everyone up early is a valid quiet plan, if you have the time.
  2. **Time**: while the police are coming, every tied hostage **inside the hostage area** adds time to the police timer. The first time each one counts, it adds **+10 s**, capped at **+30 s** per heist ("Police negotiating: +10 s"). Moving a hostage out of the area and back in doesn't count twice.
  3. **The saboteur's angle**: untying a hostage in the area takes their time back off the timer (−10 s, once each), which makes it a strong, deniable sabotage. It's added to every level's sabotage tasks.
- **Tied players**: a tied player can be **dragged** the same way, which moves them to the hostage area "with the other hostages" (the owner's vision). The player's own machine moves them, since it owns their movement: it reads the synced `dragged_by` and follows the dragger 1.2 m behind. Tied players in the hostage area add **no time**. The area is just where the crew keeps a suspect.
- Guards ignore hostages, and cameras don't react to them [call]; this keeps the rules readable. The alarm usually comes from the act of grabbing (seen) or a runner.

### The Jewelry Store

A small store, about 20 × 14 m, north of the shared street. Its **back** faces the street where the van parks, behind a fenced yard. Its **front door** opens onto a side street on the east, where window-shoppers stand.

```
                 north
 ┌─────────────────────────────┐
 │  Stock room   │  Manager's  │   stock room = hostage area
 │  (hostages)   │  office     │   office: SAFE (drill) + security panel (laptop)
 │───────── door ┼──── door ───│   office door: locked (lockpicks / break loudly)
 │                             │
 │   [case] [case]  [case]     │ front door ══ side street (east):
 │   [case] [case]  [case]     ║   front camera, window-shoppers
 │        counter              │
 │════ back door ══════════════│   showroom: 6 display cases (glass cutter)
 │   back yard                 │   2 clerks + 3 customers inside, 1 guard
 └──── chained gate ───────────┘   gate: bolt cutters
              │
           [ VAN ]  (shared street, south)
```
- **The way in**:
  - Clean: the **chained gate** in the back yard. With bolt cutters, it opens quietly in **2 s**.
  - Dirty: walk around to the **front door**, past the front camera and the window-shoppers outside (civilians who can witness). No tool needed, just exposure.
  - Without bolt cutters you can also **climb the gate** (4 s, noisy: guards within 12 m investigate, using the M4 door noise) [call].
- **Display cases** (the main loot): 6 cases, each holding one jewelry bag worth $1.5k–$3k.
  - Clean: **glass cutter**, 3 s, quiet.
  - Dirty: **smash it** (1 s), with no tool. A smash **trips the alarm immediately**: the cases are alarmed.
  - Jewelry bags are **light**: they don't slow you or block sprint [call]. That's this level's identity: fast grabs, and the risk is noise rather than weight.
- **The safe** in the manager's office: $8k in two bags. It needs the **drill** (8 s). The dirty way is the **manager**, a keyholder civilian: escort him to the safe and he opens it in 15 s. Grabbing him trips the alarm, like the teller.
- **Security panel** in the office (laptop), same rules as the bank. **Cameras**: front door and showroom.
- **Guard**: one guard who walks the showroom and stock room. With the alarm the police timer runs as usual (90 s).
- **Brief**: "Back yard gate is chained." / "Display cases are alarmed glass." / "Safe in the manager's office." / "Staff and customers inside." So the job wants the glass cutter, bolt cutters, drill and laptop, with lockpicks optional. That's too much for 4 hands in one trip, which is the point: someone goes back to the van.
- **Sabotage tasks** (jewelry): smash a display case, leave the gate chained ("forget" the bolt cutters), untie a hostage, get a civilian to see the crew, make sure the drill never reaches the safe, be the last one at the van.
- **Objectives**: the existing loyal and chaos objectives that fit (`ghost`, `bag_runner`, `panel_pro`, `no_one_left`, `alarm_raiser`, `heavy_lifter`, `jailbreak`), plus "Secure 3 jewelry bags yourself" (loyal) and "Smash a display case" (chaos). The bank keeps its own (`vault_cracker`, `drawer_thief`).

### The bank under the framework

- No behaviour change (all current tests, `--dev-heist-run` and `--dev-tools-run` pass).
- It gains **civilians** in #54: the teller plus two customers in the hall, and a hostage area behind the counter in #55.

## Testing

- `test_levels.gd`: every registered level builds headless, every loot, guard and camera position is on the floor, the brief is not empty, the hostage area is inside the building, and names are unique.
- `test_civilian.gd`: the state machine (IDLE → WITNESS only when the crew member is acting, a lost sight drains, RUN reaches a guard → alarm, alarm → PANIC from every state, grabbed while running cancels the report).
- `test_hostages.gd`: tie and untie times, the area bonus (+10 each, cap 30, no double counting, the untie penalty), dragging uses the hand slot, a tied player follows `dragged_by`.
- `test_jewelry.gd`: the gate (cutters quiet, climb loud), the cases (cutter quiet, smash = alarm), light bags don't slow, the safe needs the drill or the manager.
- `--dev-tools-run` keeps working on the bank; `--dev-heist-run --level=jewelry` runs a scripted jewelry heist.

## Open questions (for playtests, not blockers)

- Is +10 s per hostage (cap +30) worth two people's time? Tune after the first 4-player session.
- Do civilians that only notice *acting* crew feel fair, or do players expect them to react to masks?
- Should the job board show the target's tool list (an easier mode) or stay hint-only? It stays hint-only for M5.
