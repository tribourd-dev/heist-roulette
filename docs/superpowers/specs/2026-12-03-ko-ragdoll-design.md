# A physical world: knocked-out bodies, loose objects, knock-downs

**Status:** draft for the owner's review (2026-12-03).

**The owner's requests:**
- "when characters (including players) are knocked out they should be physics objects that can be thrown around etc."
- "i also want the rest of the game to be physics based".
- Then chose, from three options: **a physical world plus knock-downs**. Everything loose is a real physics object, and hard hits knock characters flat for a moment. Characters still walk and run normally. Rejected: full wobbly (active ragdoll) characters.

**Process:** the owner asked for the plan without a design discussion. Every choice below that the requests don't settle is marked **(my call)**.

## The three parts, in order

| Part | What | Plan |
|---|---|---|
| **1. Knocked-out bodies** | Anyone out cold goes limp: shoved, punched, carried, thrown, found where they land. It builds `LimpBody`, which the other parts reuse | `docs/superpowers/plans/2026-12-03-ko-ragdoll.md` (written) |
| **2. Loose objects are physical** | Loot bags, tools, knocked props, furniture and carts become host-simulated rigid bodies that tumble, stack, roll and get knocked over | `docs/superpowers/plans/2026-12-03-physical-objects.md` |
| **3. Knock-downs** | Hard hits knock a conscious character flat for 1.5–3 s: a fast heavy object, the charge's blast, a sprinting collision, a thrown body. They go limp through Part 1's `LimpBody`, then get up | `docs/superpowers/plans/2026-12-03-knock-downs.md` |

**Why this order:** Part 1 brings the first rigid body into a project that has none, and settles the sync, budget and authority patterns on a small set of objects. Part 2 multiplies those objects. Part 3 needs both: knock-downs come from Part 2's flying objects, and land in Part 1's limp bodies.

The sections below up to "Part 2" are Part 1's design.

## Intent

Knock-outs become slapstick you can play with. A punched guard, a bonked customer or a knocked-out crewmate goes limp and lands as a floppy body. Anyone can then:
- shove it by walking into it;
- punch it across the floor;
- pick it up and carry it;
- throw it.

This fits the goofy co-op direction (#346, "friendslop") and the cartoon crew (#332). It also gives stealth a new verb, **move the body fast**, to add to dragging.

## What it changes

**It reverses part of an earlier decision.** `docs/superpowers/specs/2026-12-01-cartoon-crew-punch-design.md` chose "a slapstick flop and stars, not physics ragdoll", and DECISIONS.md (guard-catch) rejected a ragdoll. Those rejections were about **active** ragdoll: floppy controls and losing your footing, which would break movement, networking and stealth precision. This design keeps that rejection. A body is physical **only while out cold**. Conscious movement, the collision capsule and the movement networking stay exactly as they are. The superseded line gets a DECISIONS.md entry.

## Goals

1. **Every knock-out goes limp:** guards, civilians, staff, police and players.
   - Out cold: punched, taken down, tased, a crew KO.
   - Briefly limp: a bonked civilian's 2 s tumble.
2. **A limp body is pushed and flung:** by a player walking into it, a punch, a thrown item, and the thermal charge's blast (within its 4 m).
3. **Carry a body:**
   - Hold E on it for **0.6 s** **(my call)** to pick it up, over the shoulder.
   - You move at carry speed (`carrying_heavy`), with no sprint or jump, and your hands count as full.
4. **Throw a body** with Q, more slowly than an item: **0.6×** `THROW_SPEED` and lift **(my call)**. **G** puts it down.
5. **A thrown body bonks** on hit, by the item rules (Bonk, #335): a guard shakes it off, a civilian tumbles, a player drops what they carry. A body is **not a stealth weapon**: it never knocks anyone out.
6. **Guards find bodies where they lie.** `heist.get_bodies()` and the body-alarm rules read the physical body's position, so moving a body out of sight hides it.
7. **Waking up:**
   - When the knock-out ends, the body gets up where it lies, once it has come to rest (or after 3 s more at most) **(my call)**.
   - An NPC resumes from the nearest navmesh point.
   - A player gets control back at the nearest floor point.
8. **Carried crewmates count for the van** **(my call)**. A knocked-out crewmate carried, or thrown, into the van zone counts as aboard, so you can rescue your friend.
9. **A crewmate knocked out stays out while carried, up to 10 s** **(my call)**. The 3 s `CREW_KO` is too short to pick anyone up.
   - Mash Jump to wriggle free early, using the guard-grab's tap bucket.
   - `KO_IMMUNITY` (6 s) after waking stops chain-throwing.

## Non-goals

- **Active ragdoll:** wobbly controls, or losing your footing while conscious.
- **Tied characters stay as they are.** They're still dragged (T) in the tied pose and never go limp **(my call)**. A tied hostage is a prop of the plot, not a toy.
- **Cuffed players stay as they are:** the waddle (guard-catch).
- **Hiding places** (bins, closets) for bodies. A later feature can build on this.
- **New imported art.** The limp body uses the existing ToonBody parts.

## Anti-goals (a failure even if it works)

- **Griefing:** a player thrown out of the map, under the floor, or somewhere they can't get out of.
- **A body that the clients see in one place and the host sees in another.** Guards would then react to a body nobody can see.
- **A new stealth weapon:** a body that knocks guards out, or takes them out of play.
- (Performance is **not** a gate for the first demo: the owner, 2026-12-03, "for the first demo we dont care about performance too much, we can optimize later". Every milestone measures and records its cost with `--perf`; caps, interest management and the Steam Deck pass are a later optimization issue.)

## Approaches

| Approach | Trade-off | |
|---|---|---|
| **A. One rigid "sack" per body, floppy limbs drawn locally** | One Jolt RigidBody3D (a capsule) per limp body, simulated on the host, syncing one transform. The six ToonBody parts flop around it with local spring physics on every peer: visual only, never synced. Cheapest to sync and simulate; robust; reads as floppy. The limbs never touch anything physically | **Chosen (my call)** |
| B. A real multi-body ragdoll | Six rigid bodies joined by joints, matching the ToonBody parts. The truest flop, but 6× the bodies, joints and sync per character. Jolt joints between primitive parts tend to jitter. It's the most expensive on the Deck | Not chosen |
| C. Extend the hand-rolled arc (`carryable.gd`) | Matches how thrown items fly today, with no Jolt. But it would have no tumbling, no body-on-body pushes and no real collision response, and we'd be writing a physics engine | Not chosen |

**Why A:** the fun is the flop and the fling, not anatomically right limbs. One synced transform per body keeps the sync cost of a thrown item, and Jolt does the collisions. B can replace the sack later behind the same `LimpBody` interface.

## How it works (the decided parts)

**`LimpBody`** (new, `scripts/gameplay/limp_body.gd`): a RigidBody3D capsule (r 0.35, h 1.6) spawned by the host where a character goes out. It takes the character's last velocity, plus the knock-out's own push (a punch's direction).

**Simulation and sync:**
- The host simulates it with Jolt.
- It syncs `net_position`, `net_basis` (as a quaternion) and `asleep` through `NetUtil.add_sync`.
- Clients render it through NetInterp (position) and a rotation slerp. On clients it's frozen and kinematic, with no simulation.

**What happens to the character:**
- It's hidden. Its collision layer is 0 and its brain is paused while the LimpBody stands in for it.
- The body's ToonBody is reparented to the LimpBody.
- On waking, the character is placed back at the body's rest point and the LimpBody is freed.

**Limbs:** `ToonLimp` (new, `scripts/gameplay/toon_limp.gd`) is a pure spring step per part. Each part lags behind the body's motion with a damped spring and gravity sag, so they flop on every peer from the synced transform alone. The KO stars stay.

**Collision:** a new layer, `LimpBody.LAYER` = **64**. Its mask is the world (1), props (16) and other limp bodies (64).
- Players don't physically collide with it. Their walking pushes it through a host-side impulse (`LimpBody.shove`) when a player's capsule overlaps it. This keeps each player's own movement free of host physics.
- Guards and civilians pass through it, as they do with players today.
- Sight rays don't hit it: guards see bodies, not around them.

**Carrying:**
- A carried body is frozen and placed on the carrier's back (like a carried item), with `carried_by` synced.
- Throwing unfreezes it and applies `forward × THROW_SPEED × 0.6 + up × THROW_LIFT × 0.6`, from the thrower's synced head, like `request_throw`.

**Players:**
- On a crew KO, the host spawns the LimpBody and tells the victim's peer, through `Punches`' synced `knocked_out`, that it's limp.
- The victim's client stops moving its own CharacterBody and puts the camera on the LimpBody. That reuses the KO camera tilt, following the body's synced head point.
- On waking, the host calls `respawn(rest_point, yaw)` on the victim (the existing respawn path) and grants `MoveGuard` grace (3 s), so the jump isn't a cheat.
- While limp, the victim's MoveWatch entry is graced, and the victim can't act (`can_act` already refuses).

**Bounds and safety:**
- A body below y −12.5, or outside the level's bounds, is put back at its last resting point.
- A body that comes to rest off the navmesh (NPC) or off the floor (player) wakes at the nearest valid point.
- A body thrown into a closed vault, or through a door gap, wakes on the reachable side. Waking snaps to the nearest navmesh point on the same storey.

**Resting:** a body at rest for 2 s freezes (Jolt's sleep plus `freeze`) until something shoves it. That's for stability (no jitter at rest), not budget.

**Cost:** measured and recorded (`--perf`, plus a `--dev-limp=N` flag that knocks out N NPCs), not gated, for the demo. Caps come with the optimization issue.

**One base class for everything physical** **(my call)**: `PhysBody` (a RigidBody3D) carries:
- the host simulation;
- the client placement from one synced transform;
- freezing at rest;
- `push`;
- the bounds return;
- impact events.

`LimpBody` extends it here in Part 1, and Part 2's loose objects extend it too.

**Feedback:**
- Every throw and hard landing gets a `prop_knock`-style thud (the existing SFX), with a squash on the body's ToonBody.
- A body thrown at someone gets the Bonk bark.

## Left to the builder

- Spring constants and damping.
- The exact shove impulse.
- The landing-thud threshold.
- How ToonBody parts are reparented (or mirrored) onto the LimpBody.
- Where the carried body sits on the back.
- The file split inside `scripts/gameplay/`.

## Part 2: loose objects are physical

**What becomes physical:**
- loot bags and job items (`carryable.gd` / `loot_bag.gd`);
- van tools (on the floor; the rack stays a rack);
- props once knocked (`prop.gd`, `prop_item.gd`);
- the gold cart;
- a new set of light furniture: chairs, bins, cones, parcels, boxes, the cafe's tables.

**How (my calls):**
- **The same pattern as LimpBody:** the host simulates the bodies with Jolt, and clients get one synced transform, kinematic, through NetInterp and a slerp.
- **Carried items stay as they are:** frozen, on the carrier's back. Thrown items fly as real bodies instead of the hand-rolled arc (`carryable.gd` launch becomes a push). They bounce and tumble, and come to rest where physics puts them.
- **A loose item at rest freezes** until touched. Interest management sends far, frozen items rarely (the Grand Bank's per-peer relevance, `gb_districts.gd`).

**What stays as it is (my calls):**
- **Doors, gates, the vault, walls and every heist obstacle.** They're gameplay locks with sight and noise rules: physics there would make routes unreliable.
- **Heavy furniture that defines routes and cover:** counters, desks, shelves.
- **The statue and the gold cart's two-person rules.** The cart rolls physically, but its pair-pushing rules stay.

**Gameplay rules:**
- **Impacts make noise** in proportion to speed and mass (the existing `make_noise`): a bin knocked over draws a guard, as props do today.
- **Things stay reachable.** A job item, loot or tool that leaves the reachable map, or comes to rest out of reach, goes back to a reachable floor point near where it was (no soft-locks; checked like `mission-softlock-detection`).
- **Players push light objects** by walking into them (the same host shove as bodies). Heavy ones don't move.

**Cost:** measured and recorded, not gated, for the demo. The optimization issue covers:
- caps on loose objects and bodies;
- interest management for far, frozen objects;
- the Grand Bank and Steam Deck numbers.

## Part 3: knock-downs

**What knocks a conscious character down** (my calls), for 1.5–3 s:
- an object hitting them faster than 6 m/s and heavier than 5 kg (a thrown body, a cart, a heavy bag);
- the thermal charge's blast within 4 m;
- two characters colliding while one sprints (players only, at full sprint);
- a second bonk within 3 s.

**How it works:**
- **It goes through Part 1's `go_limp(character, push)`,** with a short timer and no "out cold" state. The character keeps their knowledge and suspicion, gets up and carries on.
- **Players:** the same limp handover as a crew KO (Part 1, Milestone 3), at the shorter time. Their carried item is dropped and becomes a physical object (Part 2).
- **Guards:** a knock-down is not a takedown. They get up alarmed if they saw who did it. During the alarm the existing 10 s cap and the busy-guard rules (DECISIONS guard-catch) still hold.
- **Anti-grief:** knock-down immunity of 4 s after getting up, and crewmates can't chain-knock a player down (the punch limits extend to knock-downs).

**Stealth:** a knock-down is loud. It makes noise (radius 8), and anyone who sees it reacts as to a punch.

## Verification

Every milestone ends with:
- tests;
- a real run;
- `tools/check.sh` printing CHECK PASSED;
- an independent review (`.claude/agents/qa-reviewer.md`).

The input-driven scenarios and the two-machine session check named in the plan show it working. Feel is for humans: a playtest checklist goes in `docs/PLAYTEST_REPORT.md`, labelled for humans.
