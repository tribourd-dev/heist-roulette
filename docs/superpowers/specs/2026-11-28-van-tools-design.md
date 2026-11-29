# Van tools: physical tools, job brief, the teller — design

> Date: 2026-11-28 · Status: draft for approval · Builds on the saboteur rules (`2026-11-28-saboteur-design.md`)

## Intent

The crew arrives in a **van full of tools**. Each target needs some of them and not others, and **the crew has to plan** what to bring in from what the job brief tells them. Tools are **physical objects**: anyone can pick one up, drop it, throw it, or take it from a teammate. With one free hand each, every hand-off is a trust decision, and "I'll hold the drill" is the most suspicious sentence in the game.

Tools are **hard requirements for the clean way in**. Every *essential* step also has a **dirty way in** that's slower and alerts the police. A missing drill costs the crew time and stealth, which is exactly what the saboteur wants, but it never makes the heist unwinnable.

## Where this fits

This is project 2 of the owner's vision.
- Project 1, the saboteur, is done.
- Project 3, levels + hostages, comes next. This project adds the **first NPC (the teller)** and the **tool/obstacle data per level** that project 3 builds on.

## Goals

- A set of **6 tools**. Each one opens a kind of obstacle. Some are needed on a given level and some are decoys.
- **One hand slot**: a player holds one item at a time, a tool **or** a loot bag. G/Q/T (drop, throw, take) work the same for tools as for loot.
- The **van holds the level's tools** at staging. A tool doesn't respawn during a heist. Play again resets it to the van.
- A **job brief** at staging hints at the obstacles without naming the tools.
- The **bank** uses three tools for real (drill, laptop, lockpicks), one helper (jammer) and two decoys (bolt cutters, glass cutter).
- **The teller**: an NPC the crew can take hostage and escort to the vault, where she opens it. This is the dirty way in for the vault: slow, and it trips the alarm.

## Non-goals

- New levels or a hostage area (project 3).
- NPCs that notice the crew. The teller is passive until grabbed, and guards ignore her being escorted.
- Choosing which tools the van carries (the old "B" idea), tool unlocks or progression (M5).
- Tool weight or slowdown: tools don't slow you down; only loot does.
- New crew objectives about tools. Optional, and listed as a follow-up.

## Anti-goals

- **A heist that can't be won** because a tool is missing. Every *essential* obstacle (the vault) has a dirty way in. Non-essential ones (cameras, the office) can be worked around.
- **Carrying two things at once** (tool + bag, or two tools) by any route: picking up, taking, or being handed something.
- **Hidden-information leaks**: the job brief is public and the same for everyone. Tools are never assigned to players.
- **Duplicated carry logic.** Tools and loot share one code path for pick up, drop, throw and take.

## Rules

### Tools

| id | Name | Opens / does |
|---|---|---|
| `drill` | Thermal drill | Vault doors |
| `laptop` | Laptop | Security panels (cameras off *and* back on) |
| `lockpicks` | Lockpicks | Locked doors |
| `bolt_cutters` | Bolt cutters | Chains, fences (none at the bank) |
| `glass_cutter` | Glass cutter | Display cases (none at the bank) |
| `jammer` | Signal jammer | Blinds one security camera for 30 s, then 60 s to recharge |

- Each tool is a small coloured prop with a floating name label, like loot's "$".
- **Pick up**: hold E for 0.35 s, the same as loot. **Drop** with G, **throw** with Q, and **take** from a teammate by holding T. All exactly as for loot.
- **One hand slot**: you can't pick up, be handed or take anything while holding something. Prompts for items simply don't appear.
- Tools **don't slow you** and don't block sprint or jump. Loot still does.
- Being **tied** or **caught** drops what you hold, tool or loot. The existing loot rule extends to tools.
- Tools are **never secured or counted as loot**. Carrying a tool into the green zone does nothing.
- At staging, tools sit on a **rack inside the van's back doors**. **Play again** puts every tool back on the rack.
- **No handling tools during staging** *(owner's call)*: the crew reads the brief and agrees who takes what, but the tools stay on the rack until the host starts the heist. Roles are dealt at that moment, so whoever grabs the drill does it knowing their role. Item prompts, drop, throw and take stay off in STAGING, as they are today.

### Obstacles at the bank

| Obstacle | Clean way (needs) | Time | Dirty way | Effect |
|---|---|---|---|---|
| **Vault door** | Holding `drill` | 6 s (as now) | **Teller hostage** (below) | Opens the vault |
| **Security panel** | Holding `laptop` | 4 s (as now) | None: sneak past the cameras, or use the jammer | Cameras off / back on |
| **Office door** *(new: a locked door in the office doorway)* | Holding `lockpicks` | 3 s | **Break it open**: hold E for 1.5 s with empty hands or anything else held | Door opens. Breaking it makes **noise**: every guard within 15 m stops patrolling and walks to the door to investigate (normal spotting applies), then goes back to patrolling after 8 s there |
| **Camera** | Holding `jammer` | 1 s, within 8 m, looking at the camera | — | That camera is blind (light off, can't spot) for 30 s; the jammer recharges for 60 s |

- **Prompts** when you look at an obstacle without the right tool are info-only, with no "Hold E": "Needs a thermal drill", "Needs a laptop". The locked office door shows **both**:
  - "Hold E — Break the door open (loud)"
  - "Needs lockpicks to open quietly"
- Opened doors stay open until Play again.
- **Jammer targeting** *(builder's call)*: cameras are 3 m up, beyond the 2.6 m interact ray, so the jammer has its own check. The nearest camera within 8 m, within 15° of where you're looking, with no wall in between, gets the "Hold E — Jam this camera" prompt. The **recharge belongs to the jammer item**, so handing it over doesn't reset it, and it's synced on the item.
- **Door noise** *(builder's call)*: only pulls guards while CASING. During the alarm, guards are already chasing.

### The teller (hostage)

- An NPC standing behind the hall counter. She's present at staging and passive.
- **Grab her** by holding E for 0.5 s (same feel as grabbing a player). While you keep holding E, she **follows you**, staying about 1.2 m behind. Let go and she stops where she is; anyone can grab her again.
- **The moment she's first grabbed, the alarm trips** (anonymous message: "The teller hit the panic button!"), so the police clock starts. Later grabs don't re-trip it.
- **At the vault**: while you're escorting her within 2.5 m of the vault door, the prompt reads "Hold E — Make the teller open the vault". Keep holding E for **20 s** while staying there, and the vault opens. If you let go, she stops and progress resets.
- She can't be tied up, killed or hurt. Guards ignore her. A grabbed teller doesn't count as a player for any rule.
- **How the hold works** *(builder's call)*: escorting is a continuous hold, like grabbing a player. Once it starts, the crosshair no longer matters. While you hold E and you and the teller are within 2.5 m of the vault door, the 20 s opening runs **on its own**; no second press is needed. The HUD reads "Escorting the teller — bring her to the vault", then "The teller is opening the vault… keep holding E" with the progress bar.
- **Alarm credit** *(builder's call)*: the first grab raises the alarm with `by = grabber`. The message is still anonymous; the attribution is only used for objectives at the reveal. So the Chaos objective `alarm_raiser` is completed by taking the teller, and `ghost` is out once she's grabbed.
- **Hands** *(builder's call)*: escorting the teller, like grabbing a player, does **not** use your hand slot. You can escort while holding the drill or a bag. You can't pick anything up mid-escort, because your E is busy.
- Play again puts her back behind the counter.

### Job brief

- At staging, a board on the van's side shows the level's brief. It also shows in the HUD banner as extra lines under "STAGING". For the bank:
  - "VAULT — thermal-locked door"
  - "OFFICE — keyed lock"
  - "CAMERAS — wired to the office panel"
  - "STAFF — one teller at the counter"
- The brief never names tools; mapping it to tools is the crew's job. It's the same for every player.

### Saboteur and objectives

- New bank **sabotage tasks** (suggestions, untracked) are added to the existing list:
  - "Make sure the drill never reaches the vault."
  - "Leave a tool somewhere the crew won't find it."
- New **heist events** for the tracker and future objectives: `tool_picked {by, tool}`, `tool_dropped {by, tool}`, `door_broken {by}`, `camera_jammed {by, camera}`, `teller_grabbed {by}`, `vault_opened_by_teller {by}`. The existing `vault_cracked` stays for the drill route. `vault_cracker` counts **only** the drill route.

## Approaches considered

| | Approach | Trade-off | Decision |
|---|---|---|---|
| **A** | **One carried-item base for loot and tools.** Loot bags already have carry, drop, throw, take, pickup and sync. Move those into a shared `carryable.gd`; loot and tools extend it. One owner per item gives the one-hand slot for free. Obstacles declare their tool. | A small refactor of loot code first. | **Chosen** (owner delegated the how). |
| B | A separate tool system next to the loot code | Every rule written twice. "Carrying a drill and a bag" bugs become likely. | Rejected |
| C | A per-player inventory slot, with tools as props | Fights "physical items anyone can pick up", and changes how loot works | Rejected |

## How it's built (decided parts)

- **`scripts/gameplay/carryable.gd`** (`extends Area3D`): `carried_by`, `flying`, `home`, `launch()`, flight, `reset()`, the carrier-follow in `_process`, and sync of position/carried_by/flying.
  - `loot_bag.gd` becomes `extends "carryable.gd"` and keeps `value`, `kind` and `secured`.
  - New **`tool_item.gd`** has `tool_id`, built from `Tools.DEFS`.
- **`scripts/gameplay/tools.gd`** (`class_name Tools`, pure data): `DEFS = {id: {name, color}}`. A test keeps it in step with the table above.
- **`heist.gd`**:
  - `_bags` + new `_tools` are both registered as items.
  - `carried_item(peer)` replaces `carried_bag(peer)` for the one-hand checks. `carried_bag(peer)` stays and returns only loot, which securing, speed and objectives use.
  - Drop, throw and take work on `carried_item`.
  - Interaction targets: `item:<name>` for tools and loot alike. `bag:` is kept as an alias until callers move.
  - Obstacles: the vault and panel interactions check `carried_tool(peer) == "drill"` / `"laptop"`. New `office_door` and `teller` targets, plus the jammer on cameras.
  - The level declares `VAN_TOOLS` (all 6 at the bank) and `BRIEF` lines.
- **`scripts/gameplay/teller.gd`** (`CharacterBody3D`, host-simulated, synced position/rotation/escort): an interaction provider for grab/escort/open. Follows the escort with the navigation agent or direct steering.
- **`guard.gd`**: a new `investigate(point)` state used by the door noise.
- **`security_camera.gd`**: `jam(seconds)`. While jammed: light off, no spotting.
- UI: job brief lines in the staging banner via `game.gd`/`Hud`, and a van-side board using `Label3D` on the van.
- Tests: GUT for the one-hand rule across every path, tool requirements per obstacle, door break noise reaching guards, jammer timing, the teller flow (grab → alarm → escort → 20 s → vault open, release resets), and tools resetting on Play again. Plus a dev flag `--dev-tools-run` that scripts drill → laptop → lockpicks and the teller route, and prints the steps.

## Left to the builder

- Prop meshes and colours, rack layout in the van, the label style.
- Exact noise radius and investigate behaviour within the numbers above.
- How the teller animates or turns.
- Issue breakdown. Suggested order:
  1. The carryable refactor (no behaviour change).
  2. Tool items + van rack + one-hand rule.
  3. Then in parallel: obstacles needing tools; office door + break + guard investigate; jammer; teller; job brief.
  4. Then sabotage tasks/events and docs.
