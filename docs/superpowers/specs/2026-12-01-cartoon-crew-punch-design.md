# Cartoon crew and punching: design

Status: approved by the owner (2026-12-01). Issues: step 1 #332, step 2 #333. Owner decisions are marked **(decided)**; my calls are marked **(my call)** and can be changed.

## Intent

Heist Roulette moves to a **goofier, more playful direction** **(decided)**. Characters become simple cartoon shapes, chunky and bouncy, in the spirit of physics party games, but with an **original look** (no copying another game's characters, art or style guide). Anyone can **punch**, and a punch can **knock someone out**. This leans into pillar 4 ("Caper, not crime sim: slapstick consequences") and pillar 1 ("Trust no one": a punch is a deniable act).

## Goals

1. **Cartoon crew bodies, fully procedural** **(decided: approach B)**. Built from primitive meshes in code and animated purely by code: no skeleton, no animation clips, no imported model. Every crew state reads at a glance.
2. **Goofy looks, normal movement** **(decided)**. The controller, speeds, collision capsule, stealth rules and networking of movement stay exactly as today. Only the visuals bounce.
3. **Punching** **(decided)**: guards, civilians and **crewmates** **(decided)**, crewmates **with limits** **(decided)**.
4. **Knock-outs** with a slapstick flop and stars, not physics ragdoll **(decided: no ragdoll physics)**.
5. **Step 2: everyone** **(decided)**. Guards, civilians, staff and police get the same procedural kit in a follow-up PR, with every NPC pose and temperament tell rebuilt.

## Non-goals

- Physics-driven ("active ragdoll") characters, wobbly controls, or losing your footing **(decided against)**.
- New imported art. Bodies are code-built primitives, which is allowed (CLAUDE.md rule 4 bans *generated* visual assets, not code-built placeholders). A future art pass may swap in models; record the needs in `docs/ASSET_MANIFEST.md`.
- Changing the stealth balance, hold timings, or the detection rules beyond what punching itself adds.
- Gore or realistic violence. Hits are bonks: puffs, stars, squash.

## Anti-goals (a failure even if it works)

- The heist turns into a brawl: crew punching becomes the dominant activity, or a griefer can keep a teammate permanently down.
- A pose stops reading. Players can't tell tied from out cold, hands-up from aiming, or a crewmate from a guard.
- A visual tell leaks or changes gameplay (e.g. the bounce moves the collision or the camera).
- Stealth gets worse because a cartoon body is bigger or louder than the capsule it replaces.

---

## Step 1: cartoon crew + punching (this spec's main build)

### 1. The cartoon body (`scripts/gameplay/toon_body.gd`, `class_name ToonBody`)

A `Node3D` of `MeshInstance3D` primitives, built in code, with **no collision of its own** (the player's existing capsule stays the only collider). Proportions are for a 1.8 m player capsule:

| Part | Shape | Notes |
|---|---|---|
| Body | Capsule, radius ~0.38, height ~1.0, centred ~0.75 m up | The outfit colour; metal/glow outfit finishes as today |
| Belt band | Thin torus/cylinder around the body | The **player's own colour** (replaces the joint colouring, so crew tell each other apart from any side) |
| Head | Sphere, radius ~0.3, ~1.45 m up, slightly overlapping the body | Skin tone; the **locker mask** sits on it (existing generated mask models, rescaled) |
| Eyes | Two small black capsules on the face | Hidden by masks that cover the eyes |
| Mitts | Two rounded spheres/capsules, radius ~0.12, floating at the sides | No arms are drawn: hands float |
| Feet | Two flattened capsules, floating below the body | No legs are drawn: feet float |

**(my call)** Floating mitts and feet (no limbs) make the most readable silhouette and the easiest pose work. The head and body may squash and stretch, but never past the capsule's footprint, so cover and doorways read the same.

**Animation is a set of procedural poses blended by code** (`ToonBody.pose_for(state)` is pure and unit-tested; `_process` eases each part toward the pose's targets). Each pose is a dictionary of part offsets, rotations and scales, plus per-pose motion (bob, sway, wiggle). Required poses, all driven by the player's existing synced `body_state()`:

| State | Pose |
|---|---|
| Idle | Gentle breathing scale on the body; mitts hang at the sides and sway a little |
| Walk | Body bob (2 per stride), lean into the direction of travel, feet stepping in arcs, mitts swinging opposite the feet |
| Run / sprint | Faster, bigger bob, more forward lean, mitts pumping |
| Crouch idle / walk | Body squashed ~30 % lower, wider; feet tucked; a sneaky tiptoe step |
| Carrying (bag, tool) | Both mitts forward hugging the item; a waddle (side-to-side roll) when moving |
| Holding a pistol or taser | Item in the right mitt; aiming raises both mitts to eye height, forward |
| Hands up (caught, held up) | Both mitts high above the head, a nervous wiggle |
| Grabbed (being held) | Mitts flailing, a small struggle shake |
| Tied | Lying on the floor, mitts and feet pressed together, a rope band round the body (a darker torus); an occasional wriggle |
| Knocked out (new) | Flops backwards, flat on the floor, mitts and feet splayed; **stars** circling the head |
| Staggered (new) | A quick wobble and a spin of the head; for the stagger time |
| Punching (new) | Wind-up (mitt pulls back, body twists), strike (mitt shoots forward with a stretch), recover; the whole punch lasts PUNCH_TIME |
| Being dragged | Lying, slid along feet first |
| Escaped / spectating | No body (as today) |

**Juice (my call):** landing after a jump does a squash; starting to move does a little stretch; stopping jiggles for ~0.3 s; getting hit squashes the head; mask-up does a pop.

**Remote players only.** As today, your own body isn't drawn in first person; only its shadow is (the capsule stays shadow-only). Each peer animates every remote player from their synced state and real speed, exactly like `CrewBody` does now. Headless builds create no meshes.

**What it replaces:** `CrewBody` (the mannequin crew) is retired for players. `NpcBody` stays for NPCs until step 2. `CrewBody`'s tests are ported to `ToonBody`.

### 2. First person

The gloved fists (`FpHands`, generated glove model) become **cartoon mitts**: the same primitive mitt shape and colour as the body, on the same grip points. **(my call)** With empty hands, both mitts idle low in view, and a punch throws the right mitt forward (the left on alternate punches). Held-item behaviour (grips, raise, sway, aim) is unchanged.

### 3. Punching (`scripts/gameplay/punches.gd`, `class_name Punches`, a child of the heist)

**Input (my call):** with **empty hands**, **LMB / right trigger** (the existing `fire` action) punches. F stays the **silent takedown** from behind (unchanged). The loud F takedown ("Take down (loud)", brute) is **removed**: the punch is the loud way. A held weapon keeps LMB as fire; any other held item means no punch (hands full).

**Flow:** the puncher's client plays the wind-up at once (feel) and sends `request_punch(aim_dir)` to the host. The host owns everything else:
- **Rate:** one punch per PUNCH_COOLDOWN (0.6 s) per player; refused requests count too.
- **Who:** a player with a body, free (not tied, held, caught, knocked out or staggered), not a spectator, hands empty.
- **Hit test:** after PUNCH_WINDUP (0.15 s, so a dodge is possible), a short sphere sweep, radius ~0.35 m, out to PUNCH_REACH (1.6 m) along the aim from the puncher's chest, against players, guards and civilians, with line of sight. The first thing hit takes the punch; a miss is a whiff (sound only).
- **Result:** broadcast to everyone as an event (`punched`: by, target, kind, result) for sound, VFX and captions.

**What a punch does:**

| Target | Effect |
|---|---|
| Guard, not alarmed | Knocked out (OUT_TIME 45 s, the takedown's rules: wakes and calls it in; tie them to keep them down). Noise: guards within NOISE_RADIUS (10 m) come to look. Civilians who see it panic. **Same as today's brute takedown** |
| Guard, alarmed | **Staggered** for 1.5 s (can't shoot or chase), not knocked out (keeps "alarmed guards can't be taken down") |
| Civilian | Knocked out (45 s), noise and witnesses as above |
| Crewmate, first hit | **Staggered** 1.2 s: slowed to walking speed, can't act, **drops whatever they carry** (bag or tool, at their feet) |
| Crewmate, second hit within 4 s | **Knocked out for 3 s** (CREW_KO_TIME): flat, can't act, then gets up |
| Crewmate, again after waking | **KO immunity for 6 s** after getting up: a stagger at most. Nobody can keep a teammate down |
| Police officers (assault) | Staggered 1 s; never knocked out **(my call: keeps the assault's threat)** |
| Tied, out cold, held, cowering targets | No effect (no hitting people who are down) |

**Other limits (my call):** a crewmate punch makes a little noise (radius 4 m) during casing; only masked players can punch (§5b.1). Self-punching is impossible. A staggered or knocked-out player can't punch.

**Saboteur:** no special rules. Punching is available to everyone, so a punch that drops the loot is deniable. Heist stats count punches per player (`HeistLog`) for balancing.

**Where state lives:** `Punches` keeps host-only cooldowns, hit counters and KO immunity, and syncs `staggered` and `knocked_out` per peer as `{peer: seconds_left}` dictionaries (like `Restraints.actions`). `heist.can_act(peer)` returns false while either is set. Player movement code reads `staggered` to clamp speed locally (movement stays owned by the player's own peer, as today).

### 4. Feedback

- **VFX** (`scripts/vfx/vfx.gd`, primitives only): a "BONK" puff (a burst of white spheres) at the hit point; circling yellow star sprites (small quads or flattened spheres) over a knocked-out head; a whoosh line on a whiff.
- **Sound:** `sfx.gd` events `punch_hit`, `punch_whiff`, `ko_stars`. Use the closest existing Kenney CC0 sounds for now; list proper cartoon bonk/whoosh/boing sounds in `docs/ASSET_MANIFEST.md`.
- **Captions:** "[Bonk]", "[Whoosh]".
- **HUD:** being staggered or knocked out shows a short status line ("Seeing stars…") and a dizzy tint; the puncher sees nothing extra.
- **Tutorial:** see §5b.10 (part 3's loud-takedown lines name the punch; no new step).

### 5. Networking and authority

- Host-authoritative as everywhere: the client only asks (`request_punch`), the host decides and broadcasts.
- The body's look is local to each peer, driven by the player's synced `body_state()`, extended with the fields in §5b.5.
- The punch wind-up plays on the puncher's screen immediately; other peers see it when the `punched` event (or a cheap `punch_started` broadcast) arrives **(my call: a small unreliable broadcast at request time so the swing shows before the hit)**.
- Under `--net-delay=150` the punch must still feel instant to the puncher and land fairly (the host's sweep uses current positions; no lag compensation, documented).

### 5b. Settled details (from the builder check, all my calls)

1. **Masked only.** Punching goes through `heist.can_act()` like every other action, so an unmasked player (casing) can't punch: mask up first. The "counts as acting" line in §3 is dropped. No new casing or witness rules.
2. **Where the loud takedown is used today:**
   - **Silent attempt noticed mid-hold:** fails (the target turns and warns) instead of switching to a loud takedown.
   - **"Brawler" achievement** (`objective_tracker.gd`): counts punch knock-outs.
   - **Pay-phone caller:** can be stopped by a punch (knocked out, the call ends), as the loud takedown could.
   - **NPC knock-outs:** a punch knock-out of an NPC still emits `takedown` with `silent: false` (sfx, objectives and tutorial listeners keep working) **as well as** `punched`.
3. **Input:**
   - LMB/RT punches only when no weapon is in hand. Aiming needs a weapon, so LMB with empty hands is never "fire" or "say a line".
   - A punch is a press, not a hold. It sets no hold-latch, and in hold-to-toggle mode it doesn't touch E/T latches.
   - F keeps the silent takedown, frisking, the taser and the warning shot exactly as today.
4. **Hands empty** means: no bag, no tool, no weapon, not dragging anyone, not grabbing anyone.
5. **New synced state:**
   - `body_state()` grows: the held tool or weapon id (for the mitt pose), `dragged` (being dragged), `staggered`, `knocked_out`, and an `airborne` flag (jump/landing squash).
   - Sprint is read from the remote copy's real speed, as today.
   - §5's "already exists" was wrong for these: they're new fields.
6. **Pose priority:** escaped/spectating (no body) > knocked out > tied > dragged > grabbed (flailing) > hands up (caught: `cuffed`) > staggered > punching > aiming > carrying > crouch > locomotion. "Hands up" in §1 means caught, not "held up" (players can't be held up).
7. **Punch versus grab, tie and holds:**
   - Punching someone who's grabbing a crewmate staggers them, and that **breaks the grab** (a rescue).
   - A stagger or knock-out cancels anything the victim is doing: grab, tie, untie, struggle, a hold-E action, a takedown, the knot.
   - Being punched while grabbed counts as a hit as usual (no immunity for being held).
8. **Drops:** a stagger drops the bag, tool **or weapon** through the existing `drop_bag_of` / `drop_item_of` paths, with their usual events.
9. **What stagger and KO block:**
   - Both block everything `can_act` gates, plus drop, throw, mask key and sprint.
   - Ping, voice and looking around stay.
   - Knocked out, your camera tips onto its side and the view greys a little until you get up.
10. **Tutorial:**
    - No new step (the tutorial gaps are #280).
    - Part 3's lines about loud takedowns now name the punch ("A punch works too, but everyone hears it").
    - The dev tutorial run keeps passing.
11. **Look details:**
    - Outfits' metal and glow apply to the body capsule.
    - Every mask sits on the head sphere, box masks and generated full-head masks each with their own offset, re-tuned to the sphere.
    - The eyes hide whenever masked (every mask covers them).
12. **First-person mitts** sit at the existing grip points, with sizes re-tuned for the mitt shape (`GLOVE_LEN` becomes a mitt radius). Two-handed tools and bags keep their grip logic. The held-item view in the corner is unchanged.
13. **HUD hint:** masked with empty hands and looking at something punchable in reach, the prompt line shows "{fire} — Punch". It's added to #278's hint rules as a key hint that drops out once used.
14. **Alarmed guards and police:** a stagger reuses the tase-out pattern (`weapons.gd`: they stop and can't shoot or chase for the time), with no new AI states.
15. **Never targets:** spectators, escaped players, and anyone tied, out cold, held by an NPC or cowering. Mid-heist joiners are spectators.

### 6. Acceptance criteria (step 1)

1. Every state in §1's table has a distinct pose; a windowed contact sheet (`tools/toon_contact_sheet.gd`, in the pattern of `crew_contact_sheet.gd`) shows them all side by side and each is identifiable without labels by a reviewer.
2. `ToonBody.pose_for(state)` is unit-tested for every state, including priorities (tied beats knocked out beats hands up beats carrying…).
3. Remote players' visuals never change collision: a test asserts `ToonBody` has no collision objects and the capsule is unchanged.
4. Punch rules unit-tested on the host: cooldown, reach and sweep, line of sight, every row of §3's table, crew KO on the second hit within 4 s, KO immunity, drops on stagger, no hits on downed targets, spectators and hands-full can't punch, refused requests are rate-limited.
5. A two-instance headless check (`tools/session_check.sh` section F): a client punches the host twice; the host logs stagger, drop, then KO, and both get up.
6. An input-driven scenario (`punch`): punch a guard (KO + noise), a civilian (KO + panic), and whiff; windowed screenshots of the punch, the bonk and the stars.
7. Existing dev runs still pass (`--dev-stealth-run` uses the silent takedown; anything that used the brute takedown moves to the punch).
8. Frame time: with 4 remote toon bodies on screen, no worse than today's mannequins (`--perf`, compare with `docs/PERFORMANCE.md`).
9. `tools/check.sh` CHECK PASSED; an independent QA review; docs updated (DESIGN, KNOWN_ISSUES K7, PROGRESS, ASSET_MANIFEST, TESTING, README controls, CLAUDE.md flags if any).

---

## Step 2: cartoon NPCs (follow-up PR, same kit)

`ToonBody` grows role looks (guard: dark body, cap, a torch in one mitt; police: black body, cap, yellow belt; staff: uniform colour, name-badge disc; civilians: varied colours, a few hats and hair blobs). Every `NpcBody.POSES` entry gets a procedural equivalent (patrol, suspicious, chasing, talk, phone, coffee, arms folded, lean, interact/peer, head shake "no", nod "yes", work/kneel, shocked, cower, hands up, tied, out cold), keeping the **temperament tells (#276) disjoint and readable** and the synced `look_yaw` turn. Acceptance: the NPC contact sheet re-rendered with toon bodies, every state identifiable; `test_temperament_tells.gd` and the NPC-state tests pass unchanged; the `temperament_tells` and `npc_life` scenarios pass; frame time with a full bank (≤ 12 NPCs) no worse than today. `NpcBody` and the mannequin assets are then unused and can be removed in a later cleanup.

---

## Approaches considered

| Approach | Trade-off | |
|---|---|---|
| A. Primitive shapes pinned to the existing mannequin skeleton | Keeps every pose and animation for free; NPC step mostly reuse; the bounce is a layer on top | Not chosen |
| **B. Fully procedural bodies, no skeleton** | Total control of the squash/bounce feel and the silhouette; every pose rebuilt in code (more work, more risk on readability), NPC step redoes all NPC poses | **Chosen by the owner** |
| C. New rigged cartoon models from the ComfyUI pipeline | Best long-term look; outside this repo and slow | Not chosen (B can be swapped for it later: game code only talks to `ToonBody`'s state API) |

Also decided against: physics-floppy characters (active ragdoll), which would replace movement and networking and break stealth precision.

## Left to the builder

Exact proportions, colours, easing curves, bob frequencies, punch timings within the stated values, the VFX look, which existing sounds stand in, file split inside `scripts/gameplay/` and `scripts/vfx/`, and how `ToonBody` is unit-tested headless (pose maths without meshes).
