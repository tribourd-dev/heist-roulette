# Heist Roulette — Design Doc

> Status: v0.2 draft · Engine: Godot 4.7 · Target: Steam (PC), 2–4 player online co-op · **First-person**

## 1. Pitch

**A co-op heist where one of your crew is secretly working for the other side.**

The crew rolls up in a van with their tools and hits a target. Each target is a different level, and it changes which tools you need and how the job has to be done. Before the job, one player *may* be secretly made the **saboteur** (usually; one heist in five has none). Everyone else gets a personal objective. The crew wants the job done (or the score line in loot) and the getaway; the saboteur wants them caught, sealed in, or driving off short. The crew can grab and tie up whoever they think the traitor is, if there is one.

## 2. Pillars

1. **Paranoia is fun** — every mistake *might* be sabotage. Accusations are the content.
2. **Short, punchy runs** — a heist is 8–15 minutes. Always "one more job".
3. **Up close and personal** — first-person, low-poly. You only see what *you* see, so a teammate slipping out of view is suspicious, and a streamer's audience shares their paranoia.
4. **Friends-first** — no matchmaking needed; Steam invites, host-run games, no servers.

## 3. Core loop

```
Staging at the van (gather; later: pick tools) → host starts the heist
  → Role card (CREW + secret objective, or SABOTEUR + tasks)
  → Heist (sneak / loot / grab & tie suspects / escape)
  → Reveal (who won, the saboteur, objectives ✓/✗) → Play again → back at the van
```

## 4. The Saboteur

> Full rules: [`docs/superpowers/specs/2026-11-28-saboteur-design.md`](superpowers/specs/2026-11-28-saboteur-design.md). Build plan: [`docs/superpowers/plans/2026-11-28-saboteur.md`](superpowers/plans/2026-11-28-saboteur.md).

- **Maybe one saboteur** per heist with 2+ players, picked at random when the host starts the heist, **but with a 20 % chance of none at all** (`Objectives.NO_SABOTEUR_CHANCE`; host-authoritative, from the deal's seeded RNG; `--saboteur=PEER|none` still forces it). Everyone's role card looks the same either way, so nobody can be sure. The Reveal says "There was no saboteur this time." With exactly 2 players the chance of none is 50 % (`DUO_NO_SABOTEUR_CHANCE`, #378): "was that an accident?" carries a duo. Solo there's never a saboteur.
- **The score line** (every real target): the crew needs **the job done, or 25 % of the target's loot secured** (`heist.gd` `SCORE_SHARE`, rounded down to $500; the job's own item doesn't count). It's on the brief at the van ("SCORE LINE: the job, or $X secured") and in the HUD ("Secured: $X / $Y"). The practice warehouse and the tutorial have none.
- **The saboteur's goal**: the crew must not get out with the score. Tripping the alarm is still the opening move (it starts the police clock, then the assault), but the clock alone doesn't win. They see their win conditions and two levers in their secret corner, plus a short list of deniable sabotage tasks (suggestions, not tracked).
- **The saboteur's levers** once the alarm rings (`saboteur_levers.gd`; only the saboteur is offered them, the host re-checks every use, and using one proves there *is* a saboteur):
  - **Stall the van** (once a heist): hold E on the van's hood for 2 s. The van won't leave for 10 s; everyone sees "THE VAN STALLED!" and a STALLED sign at the front. Anyone can kick it back to life at the hood (1.5 s). The counter: notice who wasn't in the green zone.
  - **Call in a tip** (twice a heist, 20 s apart): hold E on a working pay phone for 2.5 s. During the alarm it takes 15 s off the police timer (never below 5 s); during the assault it tells the officers where the free player furthest from the van is (the saboteur included: being named is cover). After the alarm the saboteur's pay phone only takes tips; between tips it says so instead of offering to rip it out. Everyone is told a tip came in (and on whom), and the phone's label says the receiver's still warm. The counter: cut the phone line early (it also stops civilians calling).
- **The crew's goal**: escape in the van with the score. Each crew member also has a secret **Loyal** (green) or **Chaos** (yellow) objective from the pool below.
- **The alarm message never names anyone.** Every alarm could be sabotage, or a crew member with a Chaos objective, or an accident.
- **No vote. Grab & tie**:
  - Anyone can grab anyone (hold E). That freezes them while you hold.
  - A *second* player ties them (4 s).
  - **One** player can untie (5 s), so a tied player can talk someone into freeing them.
  - A held player can struggle free (mash Space) unless someone is mid-tie.
- **Win/lose**:
  - The crew wins if the van leaves with at least one free non-saboteur in the green zone **and the haul counts** (the job done, or the score line secured).
  - The saboteur wins if the whole crew is tied or caught at once, if SWAT seals the building (the assault clock runs out), if the van leaves with only the saboteur, or **if the van leaves short of the score** (so a crew that just waits at the van and leaves with $0 during the assault loses). In the practice warehouse, the police arriving still wins it.
  - A short getaway still pays each escaper their cut of what was secured, but it isn't a win (no win XP).
  - The van can't leave until at least one bag is secured (or the job's done, or the assault is on), and in a real heist **at least half the players who can move (free and not held, rounded up) must be in the green zone**: one player, saboteur or not, can't drive off alone and strand three teammates, and a grabbed teammate can't veto. **A short getaway needs all of them aboard**, so nobody (the saboteur least of all) can drive the crew off to a loss; tie up whoever is hiding to leave without them.
- **The Reveal** is the hero moment. It shows who won, unmasks the saboteur, and flips each crew objective ✓/✗. Design it for clips.

### Objective pool (crew)

- Pool and deal live in `scripts/gameplay/objectives.gd` (`Objectives`, pure/static, unit-tested). Objectives are written against what the M2 bank can observe.
- Loyal vs Chaos at 2:1. No objective is dealt twice in one game. The saboteur gets no pool objective.
- **Loyal** ($1.5k–2.5k): crack the vault yourself; secure 2 bags yourself; escape with no alarm; disable the cameras yourself; whole crew escapes.
- **Chaos** ($2k–3k + cosmetic token): set off the alarm; secure the most valuable bag; grab both cash drawers; get caught then freed by a teammate.
- `Objectives.deal(player_ids, rng)` returns `{saboteur, objectives}`:
  - `saboteur` is one random player with 2+ players (`MIN_PLAYERS_FOR_SABOTEUR`; 50 % none with exactly 2), or `-1` solo.
  - `objectives` maps every other player to their objective id.
- The deal takes a seeded `RandomNumberGenerator`, so the host can reproduce a game's deal from its seed.

### Next projects

- **Van tools (M4, designed)**: the crew arrives with a van of physical tools, and each level needs different ones. Tools are hard requirements for the clean way in; every essential step also has a dirty way in (e.g. taking the teller hostage to open the vault). Spec: [`docs/superpowers/specs/2026-11-28-van-tools-design.md`](superpowers/specs/2026-11-28-van-tools-design.md). Plan: [`docs/superpowers/plans/2026-11-28-van-tools.md`](superpowers/plans/2026-11-28-van-tools.md).
- **Levels + hostages (M5, needs its own design)**: different targets (bank, museum, ...) with civilians and a hostage area where tied players are taken. It builds on the teller and the per-level tool/brief data from M4.

## 5. Heist structure

- **Levels** are hand-built targets (the bank first, more in M5), each with its own obstacles, the tools they need, and a job brief. Procedurally assembled vaults are no longer planned.
- **Tools** (M4): physical items from the van. One hand each (a tool *or* a loot bag); G/Q/T work for both.
- **Guards** follow patrol routes with vision cones; cameras and laser grids are the main hazards.
- **Loot** is physical: bags slow you down, can be thrown, dropped, stolen by teammates.
- **Escape**: hold E on the van; everyone in the green zone escapes. There's no separate van timer. The only clock is the police timer, which starts when the alarm trips.

### M2 implementation notes (the bank)

- Level is built in code (`scripts/gameplay/heist.gd`) from a simple box layout: hall, security office, vault antechamber, vault, street with van. Navmesh is baked at load for guards.
- **Guards** (3): patrol routes; vision cone 80° / 11 m (shown by their flashlight); suspicion "?" builds faster up close; full = alarm. On alarm they jog after the nearest player they can see at 5.4 m/s (faster than a walk or a bag carrier, slower than a sprint); seeing nobody, they head for the nearest at 4.0 m/s (under a walk). Within 1.2 m they **grab** you and the cuffs close over 2.5 s; wriggle free or get rescued (see "Guards grab, then cuff" below).
- **Cameras** (2): sweep ±40°, 52° cone / 13 m, ~0.8 s to spot. Disabled at the office security panel (4 s hold).
- **Vault**: 6 s hold to crack. 6 bags inside ($2.5k–$7.5k) + 2 cash drawers in the office ($1k).
- **Speeds**: walk 4.5, sprint 7.0, carrying 3.4 (no sprint/jump) — guards (4.0) catch loot carriers, so dropping loot is a real decision.
- **Alarm** → 90 s police timer. Lose if the timer runs out or everyone is caught. Win by leaving in the van with at least one crew member in the green zone.
- All rules run on the host; clients send `request_interact` / `request_drop` RPCs which the host re-validates (range, state).

### M4 implementation notes (van tools and the teller)

- **The van rack**: six tools on a low table by the van's back doors: thermal drill, laptop, lockpicks, bolt cutters, glass cutter, signal jammer. Hold E to pick one up. G drops it, Q throws it, T takes it from a teammate, the same as loot. You have **one hand**: a tool *or* a loot bag, so carrying loot out means putting the tool down somewhere.
- **Hard requirements**, each with a dirty way around it:
  - **Vault**: "Crack the vault" (6 s) needs the **drill**. Without it the prompt just says "Needs a thermal drill". The dirty way is the **teller** (below).
  - **Security panel**: needs the **laptop**, both ways. Anyone holding it can also turn the cameras back *on*, a deniable sabotage.
  - **Office door** (hall → office): **lockpicks** open it quietly (3 s). Anyone can **break it** (1.5 s), but that's loud: every guard within 15 m comes to look for 8 s, then goes back to their route. It doesn't trip the alarm by itself.
  - **Signal jammer**: aim at a camera within 8 m and hold E (1 s) to blind it for **30 s**. The jammer then recharges for **60 s**. The recharge stays with the item, so handing it over doesn't reset it.
  - Bolt cutters and the glass cutter aren't needed at the bank. They're there so the crew has to choose what to bring (later levels need them).
- **The teller** stands behind the hall counter. Hold E to grab her (0.5 s); that **trips the alarm** at once ("The teller hit the panic button!"). Keep holding E and she follows you. With you both by the vault door, she opens it over **20 s**. Letting go, being caught or tied, or walking more than 4 m away resets her. She doesn't use your hand slot, can't be tied, and guards ignore her. It's slower and loud, but it needs no drill.
- **Job brief**: the staging banner and the board on the van's side list what this job needs, so the crew can plan before the host starts.
- `--dev-tools-run` (host) runs every tool path plus the teller route and prints each step.

### M5 implementation notes (levels)

- Targets are `Level` scripts in `scripts/levels/` (`bank_level.gd`, `jewelry_level.gd`), registered in `levels.gd`. The host picks one at the job board on the van, or with `--level=ID`.
- New obstacles are their own interaction providers in `scripts/gameplay/obstacles/` (`Obstacle` base: opens once, unlocks the loot behind it, resets on Play again): `ChainedGate`, `DisplayCase`, `Safe`. The bank's vault, office door and panel are still rules in `heist.gd`. Any level that registers an `office_door` or `panel` obstacle gets those rules too.
- **Lumière Jewellers**: a chained back gate (bolt cutters 2 s quiet, or force it 4 s with noise for guards within 12 m); 6 display cases ($1.5k–$3k, light bags; glass cutter 3 s quiet, or smash 1 s = alarm); a locked office (lockpicks or break) with the safe (2 × $4k; drill 8 s, or the manager: a keyholder like the teller, 15 s) and the camera panel (laptop); one guard; two cameras (front door, showroom). Objectives drop `vault_cracker` and `drawer_thief` and add `jewel_runner` (secure 3 jewelry bags) and `case_smasher` (smash a case).
- **Civilians** (`scripts/gameplay/civilian.gd`): host-simulated, synced like guards. IDLE (wander with 3–8 s pauses) → WITNESS (9 m, 70° cone, line of sight; only crew who are *acting*: carrying a tool or loot, restraining someone, or escorting staff; `heist.is_acting()`) → a 1.5 s "!" meter (drains at 0.5/s out of sight) → RUN at 4 m/s to the nearest guard → the alarm ("A civilian alerted security!", event `civilian_reported`). During the alarm they PANIC (cower). They only witness while CASING. Cameras ignore them; guards ignore them while they're up and about. HELD/TIED hooks are ready for the hostages (#55). The bank has 2 customers. The Jewelry Store has 2 clerks, 3 customers, a window-shopper on the side street and the tailor next door.
- **Cartoon NPCs** (#333): guards (navy, cap, torch), police (black, cap, yellow belt and badge), staff (their uniform colour, a badge) and civilians (their colour, their own height, a hat, hair or bun) are `ToonNpc` bodies on the crew's kit, posed from the same synced states as before (talk, work, shocked, cower, phone, hands up, tied, out cold, and the temperament idles), so the rules and tells are unchanged.
- **Cartoon crew and punching** (#332; spec `docs/superpowers/specs/2026-12-01-cartoon-crew-punch-design.md`): players are code-built cartoon shapes (`ToonBody`: a capsule body in the outfit colour, a belt in the player colour, a ball head with the locker mask, floating mitts and feet), posed and squashed in code from synced state; movement and stealth are unchanged. **Left mouse / RT with empty hands, masked: punch** (`Punches`, host-authoritative; 0.15 s wind-up, 1.6 m reach, 0.6 s cooldown). Guards and civilians are knocked out like a takedown (45 s, loud: guards within 10 m come to look, civilians who see it run for help); alarmed guards and police only stagger. A crewmate staggers 1.2 s and drops what they hold; a second punch within 4 s knocks them out for 3 s, then 6 s of knock-out immunity. A punch breaks a grab and ends whatever the victim was doing. It replaces the old loud F takedown.
- **Takedowns and bodies** (#184, #185; `scripts/gameplay/takedowns.gd`): hold **F** on a guard or civilian, empty-handed, from behind and unseen (outside their cone, guard suspicion < 0.5): a silent 1.5 s chokehold. Noticed, it fails (the loud way is a punch since #332). They're out cold 45 s; a guard who wakes calls it in ("A guard came round and called it in!"), a civilian runs. Tie them (E, 3 s) to keep them out; untying a guard raises the alarm. Drag them (T) out of sight: a patrolling guard who sees someone out cold or tied stares and builds suspicion as fast as at the crew up close, then raises the alarm ("A guard found someone tied up!"); a civilian who sees one fills their witness meter. No guard takedowns during the alarm. Civilians running for help skip guards who are out.
- **Casing** (casing spec, `docs/superpowers/specs/2026-11-29-casing-masks-design.md`): real heists start with the crew **unmasked** (`heist.unmasked_ids`; off for dev runs and tests; the tutorial's part 1 and Advanced training start unmasked too, by the tutorial's own hand). Unmasked you can't act (`can_act`), and guards and cameras ignore you in public areas; in a level's restricted areas (back rooms, the cage, the depot yard) they get suspicious at half rate, and a full meter is "A guard caught someone snooping!". Hold **X** (D-pad up) 1 s to mask up, one-way; the mask shows only then. The banner reads "CASING" until you do.
- **Security tapes** (#203, `docs/superpowers/specs/2026-11-29-robbery-extras-design.md`): while the cameras are on, a camera that sees an **unmasked** player records their face (`heist.taped_ids`). Each real target has a tape recorder by the security panel (`obstacles/tape_recorder.gd`): masked, hold E 2.5 s to take the tapes, which clears them and stops recording. A face still on tape when the crew escapes loses half their cut. Objectives `tape_thief` (loyal) and `movie_star` (chaos).
- **Hostage negotiation** (#204, `scripts/gameplay/negotiation.gd`): during the alarm, a tied civilian left outside (z > 1) is released to the police: +15 s on the timer, and they leave until Play again. The negotiator: 15 s into the alarm, while anyone is tied, "release a hostage within 30 s". Meet it: +25 s instead; miss it: −15 s; a new demand 30 s after each one ends. Not in training. Objective `deal_maker` (loyal).
- **Mobile phones** (#205): one civilian per real target carries a phone (`Level._pick_phone_carrier`, from the layout seed). Running for help, they call on the spot (4 s, the pay phone's head start), so cutting the line isn't enough. Tied and unfrisked, they sneak a call once nobody from the crew has been within 4 m for 12 s. **Frisk**: F on a held, tied or out-cold civilian, 1 s (`Takedowns`, kind `frisk`); the label shows "PHONE TAKEN" or "FRISKED". Objective `pickpocket` (loyal).
- **Planning board** (#206, `scripts/gameplay/planning.gd`): signs on the van's east side; in staging the host hires help with E. **Inside man** (15%: the office or staff door starts unlocked; not at the depot), **Phone tap** (5%: the pay phone starts cut), **Cleaner** (10%: the tapes are dealt with). The shares come out of every cut, only if the crew escapes (payout line "Hired help"); the brief lists the hires; a new target clears them; Play again keeps them. Not in training.
- **Bank nights** (`scripts/gameplay/bank_nights.gd`, one `BankNight` each in `scripts/gameplay/nights/`): every heist on the bank has ONE event on the map, picked from the layout seed (`BankNights.pick`: the same seed is the same night on every peer; the original layout and its mirror, seeds 0 and 1, have none; `--night=ID|none` forces one). Announced at staging on the brief panel's second line ("TONIGHT: …"). They replace the surprises below on the bank. Host-authoritative: `key` ("bank/4821/party") ties the night to a build of the level, and a client builds it in before acking the build; `stage`, `left` and `marks` are synced.
  - **Armoured delivery** (`delivery`): a courier van in the back lane's north-east corner, a cart with 3 bags of $1,500 (they count for the take, not for the score line), and a guard pacing an 8 m beat in front of it (about 3.7 s each way): one more (`GuardCourier`), or the layout's own alley or basement guard re-posted there when it has one (the 12-NPC budget). Staff-only ground and a dead end: greed against the clock.
  - **Power cut** (`power_cut`): 50–80 s in (seeded) the lights flicker for 4 s, then go out for 45 s. Light drops to 6 % (sun, ambient, ceiling panels, the bank's lamps); every camera is down; guards see 60 % as far (their torch cone shows it); nothing electric works: an offer that runs on the drill or the laptop reads "No power" and a hold in progress is lost. A window to cross the hall, a wait at the vault. Happens during the alarm too.
  - **Birthday party** (`party`): a table, a cake and balloons on the mezzanine's west wing; the bank's three customers and the executive floor's guard are up there, so the hall has no customers and the offices upstairs no guard. Six balloons (four at the party, two in the hall): hold E 0.4 s or hit one with a thrown item (0.6 m) and it bangs: a 12 m noise guards come to look at, and everyone idle within 7 m turns to stare for 4 s. Once each a heist; the event names who popped it. The cake is carryable loot worth $50 (not in the score line).
  - **Fire drill** (`fire_drill`): 50–80 s in (seeded), only while still sneaking, the bell rings and for 40 s everyone files out to the pavement west of the van, then walks back. Meanwhile an unmasked crew member who isn't carrying or grabbing anything passes for one of the crowd anywhere, staff-only rooms included (`spot_factor` 0); a masked one a civilian can see is noticed 1.75× as fast; 4 s in, every guard on his feet searches the far end of his own route once. An alarm cancels or ends it.
- **Surprises** (#207, `scripts/gameplay/surprises.gd`): one per real heist, picked at random at the start and fired 45–120 s in while the crew is still sneaking (skipped after the alarm). **Patrol car** (30 s: an alarm now gives half the police time), **shift change** (20 s: guards build suspicion at half rate), **power flicker** (every camera dark 15 s). Banner line with a countdown. Off for dev runs, the tutorial and training (`heist.surprises_enabled`). **Not on the bank** except its original layout (seeds 0 and 1): there a bank night takes its place.
- **Weapons** (#198; `scripts/gameplay/weapons.gd`, spec `docs/superpowers/specs/2026-11-29-weapons-design.md`): the pistol and the taser are on the van rack and use **F** (a weapon in hand means no takedown). Nobody gets hurt. Pistol at a person within 8 m: **hold them up** (0.6 s): a civilian, or a guard who isn't chasing, surrenders for 20 s ("HANDS UP"; a bod for other guards; a guard raises the alarm when it wears off unless tied). Pistol at nobody: a **warning shot** (0.3 s, 8 s cooldown): in stealth "Shots fired!" (the alarm), civilians within 20 m cower, chasing guards within 12 m take cover for 4 s. **Taser** at a person within 7 m: out cold 30 s, or 10 s for a chasing guard; 3 charges per heist; guards within 6 m hear it.
- **Pay phones** (#186; `scripts/gameplay/obstacles/pay_phone.gd`): one per target (bank: the hall's east wall; Jewelry Store: outside the front door; casino: by the bar; depot: on the guard booth; training: by the office). A civilian running for help goes to whichever is nearer, a working phone or an awake guard, and calls for 4 s ("CALLING…"; grab them or take them down to stop it). A finished call raises the alarm, "A civilian called the police!", with the police 20 s closer (event `police_called`). Cut the line first: bolt cutters, 1 s, quiet ("Cut the phone line"), or by hand, 2.5 s, heard within 8 m ("Rip out the phone"). Event `phone_cut`. Play again reconnects it.
- **Hostages** (`scripts/gameplay/hostages.gd`, created by heist.gd):
  - Grab a civilian: E, 0.5 s, then keep holding; they follow you.
  - Tie: 3 s, one person, on a civilian someone else is holding or one cowering in the alarm.
  - Untie: 3 s.
  - Drag: T on a tied civilian or tied player. It uses your hand slot and carry speed; G puts them down. A dragged tied player's own machine moves them, following the synced drags.
  - Hostage area: `Level.hostage_area()`, a red floor zone (bank: behind the counter; jewelry: the stock room). During the alarm, each tied civilian there adds +10 s the first time, capped at +30 s per heist. Untying a counted one there takes 10 s off, once. Tied players add no time.
  - Events: `civilian_grabbed`, `hostage_tied`, `hostage_untied`, `hostage_bonus`. Each level's sabotage tasks include untying a hostage.
- The teller and the manager stay separate keyholder NPCs (`teller.gd`); they don't witness.

### Desert Chemical Supply (#259, big maps section 5)

- The owner's homage to a TV heist, borrowing only its shape (two partners, a night watchman, a burned-through lock, a heavy drum on a hand truck); no names, characters or lines from the show. The cargo is a fictional catalyst, **Blue Ember**; the **thermal charge** is a game tool with no recipe.
- **Layout** (`scripts/levels/chemical_level.gd`, about 86 × 81 m of ground): a fenced yard (forecourt, west yard, pallet yard) with the gate and the **gatehouse** (the watchman, his TV, the pay phone; the front hatch is public); the warehouse (44 × 32 m, floor to roof 7.4 m): two padlocked **roll-up doors**, the alarmed glass front office door, a keycard side door, high shelving, the **hazmat cage** (four drums), the packing area; storey 1: the **mezzanine** (security office with the panel, tapes and the skylight; the lab store), catwalks over the racks to the cage roof, two flights down; storey 2: the **roof** (roof hatch from the mezzanine, pallet stairs from the lane); storey -1: the **basement** (pump room, tank hall with three tanks, a reserve drum), reached by stairs inside, cellar steps from the west yard and the **culvert** from a storm ditch on the street.
- **Ways in:** burn the loading door (crawl under the loose fence panel, thermal charge on the east roll-up door: quiet but bright), the mezzanine skylight (pallets up the lane to the roof, glass cutter, drop into the security office), the storm culvert (crawl from the ditch into the basement), the late delivery (unmasked at the gatehouse hatch, clone the watchman's card, swipe the side door), smash and run (force the gate, smash the front door: the alarm). All end at the cage (bolt cutters or force). Drums leave by a door: roll-up doors open by hand from inside.
- **Rules:** `RollUpDoor`: outside, the thermal charge (2 s to set, 8 s burn) or the drill (14 s, noise 16 m); inside, raise it by hand (3 s, noise 7 m). A guard or camera with the glow in view for 1.5 s (scaled by the tier's detect) raises the alarm; a guard who sees it walks over. A drum by hand moves at 1.7 m/s and can't be thrown; the **hand truck** (E to wheel it, G with empty hands to let go) moves at 3.9 m/s with a drum or nothing (other loot and dragged hostages go at the usual carry speed), no sprint or jump, and parks itself, short of any wall, if its pusher changes floor or crouches. The thermal charge is a kit, not a single use: it stays in your hands for the other door (a second try after a spotted burn). `AlarmedDoor`: a keycard door whose forcing raises the alarm.
- **People:** the watchman (staff civilian: cloneable card, the mobile), one yard guard (two seeded routes); Hard adds a guard on the floor and the mezzanine. Cameras: the dock pole (watches one roll-up door per seed), the forecourt, the cage, and the lane (when the lane isn't chained).
- **Variants:** `guards` (yard route), `dock` (which door the pole camera watches, lane gate or lane camera, where the hand truck waits), `loot` (the purest batch, the reserve drum's corner); odd seeds mirror.
- **Character** (Arch kit pass, `chemical_architecture.gd`): a sun-bleached desert warehouse. Sand-painted corrugated cladding with a dusty plinth and rust streaks (the fire exit painted on the breach, so it still hides), a corrugated sawtooth north-light block on the roof (solid, 1.5 m: cover nobody climbs), pipework along the walls, a faded name board; the gatehouse under a little pitched tin roof; chain-link and barbed wire on the fence; two rusty water tanks on stilts (solid legs, the tanks overhead); dust over the yard and lane, rocks and scrub (solid, below a jump's help), desert trees, a roadside sign; inside, steel trusses under the roof, painted aisles, a hazard border and placards at the cage, paint per room. Rooms, ways in, jobs and patrols are unchanged (`test_chemical_arch.gd`); new for play: the roof block is cover from the lane camera, and the tank legs and rocks are thin solids in the yard and street.

### The bank across four storeys (#259 rev. 2)

First National Bank is the multi-storey reference map (`scripts/levels/bank_level.gd`; ASCII plan at the top). The street-level bank keeps its rooms, coordinates, names and five ways in, so every dev run, scenario and test that knew it still works. What moved: the tapes went upstairs, two vault bags shifted off the new floor hatch, the antechamber's crates, the alley's dock crates and its camera made room for the stairs and the shed, and Hard's extra guard walks clear of the grand stair. The roof way in was rebuilt over the new floors. Around it:

- **Basement** (storey −1, staff only): the staff stairwell's foot; the **safe-deposit annex** under the vault behind a steel grille (bolt cutters, or force it) with three deposit bags ($1.5k–$2k) and the job's marked deposit box; the **vault hatch**, a flight up through the vault's floor behind a thin plug (the thermal drill: a way into the vault that never touches its door); a service corridor (camera at its east end, blind right under it); the **boiler room** under the alley.
- **Executive floor** (storey 1): a **mezzanine** (public) round the hall's double-height atrium, reached by the **grand stair** along the front wall (customers wander up; a hiding spot under its top). It's the casing vantage point: the teller, the counter and the hall guard below. Behind a staff door (open, or on some layouts a keycard door), the staff-only offices: a corridor with a **light-well** down to the antechamber (a drop), the **records room** (petty cash), the **security room** (server racks, the monitor wall and the **tapes**: the camera panel stays in the office downstairs, so tapes and cameras are two jobs on two floors), and the **manager's office** (his ledger, and a **safe**: 2 × $2k, the drill). The bank now deals the `safecracker` objective.
- **Roof** (storey 2): the **skylight** (glass cutter, or kick it in) over the records room or, on some layouts, the manager's office; the stairwell's **bulkhead** with a keycard door (propped open on a third of layouts); an air handler to hide behind. The **alley stairs** are two flights with a landing.
- **Links**: basement ↔ street level by the staff stairs, the utility steps (alley shed, chained: bolt cutters or force) and the vault hatch; street level ↔ upstairs by the grand stair, the staff stairs and two drops (the light-well, over the mezzanine railing); upstairs ↔ roof by the bulkhead flight and the skylight (a drop). Guards can walk every stair.
- **Drilling the vault's floor plug opens the vault** (`vault_open`, host): the door swings open from inside, so the HUD and the teller agree.
- **The staff door** (when locked) only guards the casing route from the mezzanine; the offices can still be reached by the staff stairs from the antechamber, past the vault guard and its camera. That's the trade: a quiet public detour or the guarded back way.
- **Seven ways in** (`approaches()`): the five originals, plus **Utility steps and the vault floor** (quiet: alley shed → boiler room → service corridor → drill the plug → up the hatch into the vault) and **Mezzanine and the staff stairs** (social: up the grand stair as a customer, through the staff door, down the staff stairs behind the vault guard). The roof way in now runs up both alley flights, across the roof, through the skylight into the offices and down the staff stairs.
- **The job** spans three floors: the deposit box in the annex (basement), the bonds behind the counter and the antechamber guard's key card (street level), the ledger in the manager's office (upstairs).
- **NPCs** (at most 12): the hall, vault and office guards, an upstairs guard (offices or mezzanine), on some layouts one more in the alley *or* the basement, Hard's extra guard; the teller; three customers (one on the mezzanine), the barista and a cafe customer.
- **Layout variants** (`choice()`; seed 0 is the reference): the hall guards' route set, the upstairs guard's post, the alley/basement guard, the staff door (open/keycard), the skylight (records/manager), the roof door (locked/propped open), the vault and annex loot, the phone carrier; odd seeds mirror it all.

### One More Thing: the Founder's Statue (bank)

A gold statue of the bank's founder, 3 m from coin to money sack, on a plinth just inside the front door (`scripts/gameplay/founder_statue.gd`). It's worth $7,500 (three ordinary vault bags) and the crew never needs it: it isn't in the score line or any objective. It's there so that someone says "we could take that".

- **Carrying.** Hold E for a second. One carrier; it's held across the chest and fills most of their view (they can peek round the edges and by looking up or down). 2.4 m/s, no sprint, no jump, no throwing. G puts it down anywhere, always.
- **It doesn't fit.** The front door is 2.1 m between the jambs and the portico columns stand 2.8 m apart. Face-on, the frame stops it; the carrier turns sideways and shuffles while a friend who can see calls directions. Turning into a wall stops (or pushes the carrier back a step), so the statue is never inside a wall and backing out always works.
- **Clang.** Hit something at 1.3 m/s or more (or swing an arm into it) and it clangs: guards within 9 m come and look, everyone sees it wobble, and a caption says who clipped what. Then a beat to react: stand still and it settles in 0.6 s; keep walking and it takes 2 s; a teammate pressing E on it (or on the carrier) steadies it at once.
- **Crash.** A second bump while it wobbles and it slips: twice the noise, a dent, $1,500 off (never below $3,000), and it lies where it fell to be picked up again.
- **The van.** Carried into the green zone it's secured like loot, at its dented value, jammed in the van's back doors, with its own line on the results screen.

Host-authoritative like all loot: the carrier's machine reports bumps, the host accepts only the carrier's, one per 0.4 s, and decides clang or crash. `--one-more-thing` starts a bank heist with the score line already met and the crew in the hall.

### The Jewelry Store across four storeys (#259 rev. 2)

Lumière Jewellers becomes a big map (`scripts/levels/jewelry_level.gd`; ASCII plan at the top). The shop floor keeps its rooms, coordinates and names (the gate, the six cases, the office door, the back office with the safe, panel and tapes, the manager, the stock room and its hostage area), so `--dev-tools-run --level=jewelry`, the `jewelry_heist` scenario and the old tests still work. What moved: the stock room's shelves went to its east wall (its west wall is now the tailor's drill wall), the boxes shifted, the second window-shopper became the tailor next door, and the room that holds the safe is called the back office (the manager's office is upstairs now). Around it:

- **Back extension** (storey 0, staff only): the **back hall** behind the stock room (the back stairs up and down side by side, a badge door to the rear lane) and the **manager's private stairwell** behind the back office (from his office down past a landing into the strongroom; no door on to the shop floor, so the office door still guards the safe alone).
- **Upstairs** (storey 1, staff only): the **gem-cutting workshop** over the showroom (the cutting wheel is its landmark; two benches of uncut stones, $1.2k each, light), reached by the **front stairs** up the showroom's south wall (public at the foot); the **stock landing** at the head of the back stairs (a sorting table); the **manager's office** behind a badge door (his desk with the client list, his private stairs down to the strongroom, and the stair up to the **roof hatch**).
- **Basement** (storey -1, staff only): the **cellar hall** at the foot of the back stairs (the boiler), the **passage** under the rear lane (the cellar hatch's stairs come down here) and the **strongroom** (landmark: its door; three velvet trays of the best pieces, $5k + 2 × $3.5k, light; the private stairs come down in its corner).
- **Roof** (storey 2, staff only): one roof over both shops; the padlocked **roof hatch** over the manager's office, the tailor's stair head, the shop's **sign** facing the street, air units to hide behind, the fire escape's top landing at the east edge.
- **Next door**: **Fitwell & Sons, Tailors** (public shop; the back room is staff only). The back room shares the stock room's west wall: a **drill wall**. Stairs go up to the tailor's flat and on to the roof.
- **Outdoors**: the back yard and gate (as before); the **side street** east with the **fire escape** (two flights and a landing, open); the **rear lane** north (the cellar hatch, the back hall's badge door, bins; staff only) and an alley west of the tailor's, so the outside loops.
- **Hatches** (`scripts/gameplay/obstacles/hatch.gd`, a flat `ChainedGate`): bolt cutters take the padlock off quietly (2 s), or force it (4 s, heard within 12 m), from above or from the stairs under the lid; the lid stands up when open. Guards never path through them (the stairs under them are off the navmesh at the top). Chained gates and hatches now name themselves in `gate_cut`/`gate_forced` (`data.gate`), so the effect plays at the one that was opened.
- **Six ways in** (`approaches()`): **Back gate to the cases** (quiet, the classic), **Through the tailor's** (quiet: public shop, back room, drill the wall, the back stairs down, the strongroom), **Roof hatch to the strongroom** (quiet: the fire escape, the hatch, the manager's office, his private stairs down), **Rear-lane cellar hatch** (quiet: the lane, the hatch, the passage, the strongroom), **Smash-and-grab** (loud: in the front door, smash the cases) and **Upstairs on a borrowed badge** (social: in as a customer, up whichever staff stair is open, the manager's badge door on a card cloned from a clerk, his private stairs down to the strongroom). The safe keeps its old ways: the office door (lockpicks or force) and the manager. The strongroom's own lock guards the basement routes; the manager's office (badge door or hatch) is the other way down, so both cost a gate.
- **Floors link in two places or more**: basement ↔ the floors above by the back stairs and the private stairs (plus the cellar hatch for players); shop ↔ upstairs by the front, back, private and tailor's stairs; upstairs ↔ roof by the tailor's terrace stairs, the fire escape and the hatch (players only).
- **The job** spans three floors: the tiara in the strongroom, the client list on the manager's desk upstairs, the Star in its marked case and the courier's package on the side street.
- **NPCs** (at most 12): the shop guard (two routes), the upstairs guard (stock landing and both ends of the workshop), a third guard (the basement, the roof or the lane, by layout), Hard's extra guard in the back office; the manager; two clerks, three customers, a window-shopper and the tailor (no badge: the cloner only copies the clerks').
- **Layout variants** (`choice()`; seed 0 is the reference): `star` (which case holds the Star: by the back door, or a back-row corner), `strongroom` (a chained grille, a badge door, or a door on a time lock: drill the wall beside it, by the back stairs), `posts` (the third guard), `stair` (the back or the front staff stairs locked at the top by a badge door), plus the old `guards` routes and `cases` jackpot; odd seeds mirror it all.
- **Character** (Arch kit pass, `jewelry_architecture.gd`): an upscale boutique street. Lumière is black lacquer and gold at street level under an ivory upper storey: black pilasters with gold capitals, a gold string course, framed shop windows under black-and-cream awnings, arched upstairs windows with gold keystones, a cornice and a parapet with copings, its name over the yard, wall lanterns, the yard's fence painted to match. Next door, Fitwell & Sons is red brick with cream quoins and dentils, a green shopfront, an oriel bay over the shop and a painted sign on the alley wall. The fire escape reads as wrought iron (stringers, nosings, balusters on the landings' own railing colliders, brackets); the roof has chimneys, a stair kiosk over the roof hatch (four thin iron posts and a pitched roof above the lid's swing: the hatch stays open on every side) and a wooden water tank on steel legs over the tailor's; the side street and the rear lane are cobbled, with lamps; the street front has a pavement, kerb, trees and lamps. Inside: a black-and-white marble showroom with a black border and a gold fillet, black plinths and gold trim under the cases, a gold picture rail; the workshop's bench mats, pegboards, task lamps and a safety square round the wheel; the manager's office panelled in wood; a riveted steel strongroom on chequer plate; every room its own paint, the tailor's shop on parquet. Gameplay is unchanged but for a little new cover on the roof (three chimneys, the tank's legs) (`test_jewelry_arch.gd`): the new solids (trees, lamps, chimneys, the tank's legs, the kiosk's posts) keep clear of every way in, guard route, spawn, the van and the rack.

### M9 implementation notes (variants and difficulty)

- Spec: `docs/superpowers/specs/2026-11-29-content-complete-design.md`.
- **Difficulty** (`scripts/gameplay/difficulty.gd`): Easy, Normal or Hard, picked by the host on the tier sign. It scales guard and camera detection (×0.7 / 1 / 1.35), the police timer (120 / 90 / 70 s), the witness meter (2 / 1.5 / 1 s) and the take and job-done payout (×0.75 / 1 / 1.5). Hard adds each level's extra patrol.
- **Layouts**: `heist.layout_seed` is synced. It's random each session and each Play again; `--seed=N` sets it, and the scripted dev runs use 0.
  - Odd seeds mirror the target. Every `Level` helper applies `_m()`, and level scripts placing nodes by hand must use it too.
  - `Level.choice(name, n)` picks the other options. Bank: 2 guard route sets × 2 loot spreads. Jewelry: 2 routes × 3 jackpot cases.
  - The results show "Layout N (mirrored) · Tier".
- **Four new tools** (10 on the rack, in two rows):
  - **Keycard cloner**: hold E (2 s) on a *staff* civilian who isn't watching you to load a card. A loaded card opens one `KeycardDoor` (1 s, quiet). Without one you can force the door (3 s, loud), or a keyholder opens it.
  - **Hydraulic spreader**: opens the Depot's trucks (#83).
  - **EMP**: thrown with Q. Within 6 m, cameras are jammed and a `LaserGrid` goes dark for 20 s.
  - **Smoke**: thrown with Q. A 5 m cloud for 15 s that guards, cameras and civilians can't see through.
  - The EMP and smoke are one use each until Play again. The effects are synced in `heist.effects`.
- **The Golden Ace** (`scripts/levels/casino_level.gd`):
  - **The floor**: 4 tables, slots and a bar; 2 guards; cameras on the floor, cage and count room; 2 dealers (staff) and the gamblers (6 before the big map, 3 since, with a high roller upstairs).
  - **The cash cage**: a `KeycardDoor`, with 4 × $2.5k behind it. The pit boss is the keyholder (12 s).
  - **The count room**: a `KeycardDoor`, then a `LaserGrid` in front of 2 × $8k carts. The panel or an EMP turns the lasers off.
  - **Doors**: the staff door is the generic locked door; the public entrance is watched.
  - **Variants**: 2 guard routes × 2 cage loot spreads × mirror. Hard adds a guard in the count room.
  - `--dev-tools-run --level=casino` runs it.
  - **Big map since 2026-11-30 (#259 rev. 2)**: the ground floor above is unchanged (rooms, names, coordinates). Around it, four storeys:
    - **Street level**: the **hotel lobby** west (public; the grand stairs up, an arch into the gaming floor, a badge door to the kitchen behind reception), the **kitchen** (a chained loading door on the rear lane, the service stairs down), the **service yard** behind the casino (the cash truck's bay), the **parking structure** east (the valet stand; a ramp down to the garage, a ramp up to the upper deck) and the outdoor loop: west alley, rear lane, yard, parking, street.
    - **Upstairs (storey 1)**: the **balcony** round an **atrium** over the gaming floor (railed: guards up here see the floor), the **high-roller salon** over the cage (badge door; the cashier's private stair goes down into the cage), the hotel corridor and a suite, the **eye in the sky** (surveillance) and the staff corridor (the staff stair from the staff room; a door out to the terrace). The **terrace** is the count room's roof, with the **skylight**, and joins the parking's **upper deck**.
    - **Basement (storey -1)**: the **service tunnel** (the kitchen stairs come down into it), the **reserve** under the count room (3 × $4k heavy cash, the counting table) and the **valet garage** (badge door into the tunnel).
    - **Roof (storey 2)**: the **helipad** over the hotel, the AC plant, a walkable **glass dome** over the atrium, the hotel's service stair and the parking's fire stair.
  - **Five ways in** (`approaches()`): **High roller: the salon's private stair** (social: the hotel, the grand stairs, the balcony, the salon on a cloned card, down into the cage), **Parking deck to the count room skylight** (quiet: up the ramp, across the terrace, cut the skylight: a one-way drop, so the lasers between the carts and the door still need the panel or an EMP on the way out, and on the by-the-door layout on the way in), **Valet garage to the reserve** (social: the valet's card on the garage door, then the reserve's lock), **Kitchen loading door** (quiet: the rear lane, bolt cutters, the service stairs down, the reserve's lock) and **Front doors: straight for the cage** (loud).
  - **Floors link in two places or more**: basement by the kitchen stairs and the parking ramp; upstairs by the grand stairs, the staff stair (up the staff room's east wall, its head by the terrace door), the parking ramp and the cashier's stair; the roof by the hotel's service stair and the fire stair.
  - **The job** spans all four floors: the chip plates (count room), the marker (the salon), the cage ledger (the reserve), the rigged deck (the helipad).
  - **NPCs** (at most 12): the floor and back-room guards (two route sets), a third guard (upstairs, the tunnel or the roof, by layout), Hard's extra guard in the count room; the pit boss; two dealers and the valet (staff: cards to clone), three gamblers and a high roller on the balcony. 7 cameras (floor, cage, count room, balcony, rear lane, tunnel, garage); police come in by the staff door, the security office or the rear lane. On a time-lock night the reserve's shut door is baked into the navmesh, so guards never path to it (like the count room, the reserve is then a room they don't enter).
  - **Character** (owner, 2026-11-30: not boxy): the plan is a U round the service yard (kitchen west, casino south, parking east); the hotel's front is set back behind a porte-cochere under its upper floor; the casino's grand entrance has a gold marquee on columns and a red carpet; the rooflines step (the parking's open decks, the single-storey kitchen, the hotel's plain parapet and stair tower with its beacon, the casino's stepped gold crown, the dome's lantern); each zone has its own wall palette and floor (cream and gold casino on red carpet, grey-blue hotel on marble, plum salon, white-tile kitchen, grey back of house, concrete basement and garage with bay lines, brick outside). A roulette pit sits under the chandelier. Railings and parapets are 1.25 m (all maps: a running jump clears 1.0 m).
  - **Architecture** (`casino_architecture.gd`, the Arch kit's casino pass, glitzy Vegas): a half-ellipse marquee on four round gold columns, ringed with three rows of bulbs, the name on its fascia and the red carpet to the kerb; a gold plinth, pilasters, show windows below and arched windows above, a string course and a cornice on a cream front; bulbs along both steps of the crown and a giant tilted ace of diamonds on top; palms, lamps and planters on a kerbed strip; the hotel's windows, bands and cornices and round porte-cochere columns; a slate gable cap and beacon on its stair tower. Inside: a two-tone checker carpet with a gold border, three slim round gold columns under the balcony's front edge (the one gameplay touch: a little cover from the floor camera and guards), an arch with gold pilasters into the lobby, a round roulette table and wheel, a curved bulb-lit hood, a mirrored back bar and a marble inlay at the bar (the counter itself stays straight: the guards' route and the count room's door are behind it), a tiered crystal chandelier, a marble checker lobby, black-and-white kitchen tiles, and per-room paint. On the roof a glazed barrel vault with half-domed ends, gold ribs and a lantern over the atrium (solid: walk round it; the flat glass stays under it, no longer walkable but for a strip round its foot). Otherwise gameplay is unchanged; `test_casino_arch.gd` keeps the solids off the ways in, spawns, van, rack and patrols.
  - **Layout variants** (`choice()`; seed 0 is the reference): `skylight` (over the carts, or by the door with the lasers in between), `reserve` (a badge door, a time lock: drill the wall beside it, or a chained grille), `posts` (the third guard), plus `guards` and `cage` as before; odd seeds mirror it all.
- **Ironclad Depot** (`scripts/levels/depot_level.gd`; expanded to four storeys in #259, see "Ironclad Depot across four storeys"):
  - **The yard**: a fenced yard and a `ChainedGate`; the booth, yard and garage guards; 2 cameras.
  - **The garage**: 3 hollow trucks. Each `ArmoredTruck` door opens with the spreader (10 s, quiet), the drill (12 s, loud) or the driver keyholder (10 s, only his loaded truck). The loaded one holds 4 × $6k heavy crates.
  - **The office**: the `DispatchBoard` (read it in 2 s: it lights up the loaded truck for everyone), the panel, and petty cash.
  - **The break room** is the hostage area.
  - **Variants**: which truck is loaded × 2 guard routes × mirror. Hard adds an office guard.
  - `--dev-tools-run --level=depot` runs it.
- **Objectives**: 35 in all (19 loyal, 16 chaos; stealth #193, weapons #198), each judged from heist events in `objective_tracker.gd`.
  - New events for them: `van_left`, `tool_taken`, `witnessed` (a civilian's meter passes half), `truck_opened.tool`, and `hostage_bonus.civilian`.
  - Each level's `objective_ids()` offers only what its layout makes possible, and a test checks every level can deal 4 loyal + 4 chaos.
- **Laser grids** (`LaserGrid`) trip the alarm when you step in while they're live. They're off while the cameras are off (the panel) or under an EMP.

### Field training (#280)

A main-menu button, "Field training", hosts the practice warehouse at **Part 4** (`Tutorial.PART4`, `--tutorial-part=4`), no bots, masked from the start. One short step each: hire help at the planning board (staging; starting without hiring moves on), punch the mannequin out ({fire}), frisk it for a phone, tie it (the knot), take the pistol and hold up the guard, then the alarm: drag the mannequin onto the street for the negotiator, and the police assault (from the street, either side of the roller door) ends in a getaway. `heist.training_extras` turns the planning board, the negotiator and the assault on for this part only. An early alarm is called off; getting busted before the assault restarts the course. No reward of its own.

### Advanced training (#232)

Spec: `docs/superpowers/specs/2026-11-29-advanced-training-design.md`. A main-menu button, "Advanced training", hosts the practice warehouse at **Part 3** (`Tutorial.PART3`, `Network.tutorial_part`), with no bots.

The steps:
1. Start unmasked: casing is switched on for this part only.
2. The pole camera puts you on the tapes. Mask up and take them from the recorder by the office panel.
3. A quiet takedown on the training guard.

Finishing gives tutorial XP once (`Profile.advanced_done`, kept separate from the tutorial's parts). Parts 1–2 are unchanged, except that Part 2's ending points to it.

### Police assault (#226)

Spec: `docs/superpowers/specs/2026-11-29-police-assault-design.md`.

- **Overtime.** When the police timer hits zero in a real heist (not training or the tutorial), the heist goes into `State.ASSAULT` instead of failing. `is_alarm()` stays true, and `is_assault()` tells the two apart.
- **The assault clock:** 75 / 60 / 45 s (Easy / Normal / Hard). When it runs out: "SWAT sealed the building", a fail, and the saboteur wins if there is one.
- **The van can leave with no loot** during the assault, but a getaway short of the score line (no job, under the line) is the saboteur's win (see §4): the escape saves the crew's skins, not the heist.
- **Hostages and the negotiator add no time** once it starts.
- **Officers** (`scripts/gameplay/police.gd`): waves of 2 / 2 / 3 every 20 s, starting at once, through each level's `police_entries()`, each at least 12 m from the van.
  - The bank gets two breach gaps (a fire exit behind the vault, a side door in the hall) that are blocked until the assault.
  - Officers are guards with `police = true`: black body, a hi-vis band and a POLICE tag. They're built on every peer by RPC and replayed to late joiners.
- **The flooded engine** (every real target): when the alarm rings the driver floods the engine, and the van can't leave for 5 s ("The driver panicked and flooded the engine!"); then the 0.75 s hold as before. No flood if the crew already has the score and someone's in the green zone when it rings. A saboteur's stall is separate (10 s from when it's pulled). A smash-and-grab by the van has to hold the street for it; an alarm tripped deep inside is over by the time you're out.
- **During the assault every guard chases only who it can see** (18 m, line of sight; smoke, walls and open-door panels block it). Losing someone, it hunts where it last saw them for 8 s; with nobody known, it heads for the van.
  - The taser and warning shot work on officers. Hold-ups and takedowns don't (they're off during the alarm), except on an officer busy cuffing someone.
- Music: the alarm at full, plus an `assault.ogg` sting. Caption "[Police burst in]". Barks "Police! Get down!" and others as officers arrive. Achievement HOT_EXIT; Photo Finish no longer counts assault escapes.

### Guards grab, then cuff (guard-catch)

A catch is a slapstick scramble, not an instant fail (`scripts/gameplay/guard_catch.gd`). The owner's direction: goofy co-op, failure that's funny.

- **The grab.** A chasing guard or officer who reaches you (1.2 m, line of sight, same floor) lunges to arm's length and bear-hugs you: you stop, the view jolts, he barks something heroic ("Wait till the pension office hears about this!"). Over his head: **GOTCHA!** and a cuff bar `[###-----]`; over yours, "(NABBED! Help!)".
- **The cuffs close over 2.5 s** (officers 1.8 s). A second guard with nobody else to chase **piles on** beside you: the cuffs close 1.5x faster (only one extra counts). When they close you're cuffed as before.
- **Wriggle free.** Mash **Jump or Interact**: 8 taps fill the bar (it slips back 0.1 a second, and taps faster than ~15 a second don't count). Free, the guard is shoved 1.2 m back and **pinwheels dizzy for 1.5 s** ("@#$%!"); for 1.5 s nobody can grab you, so sprint.
- **Diminishing returns.** Each break-free within 15 s of the last adds heat: the next grab needs 5 more taps and its cuffs close 25 % faster (8 taps / 2.5 s, then 13 / 1.9 s, then 18 / 1.4 s). Two wriggles are yours; the third time you need a friend. Pulling apart (more than 2 m, or a floor between) also breaks a grab and counts as heat, but without the stun.
- **Rescues.** A guard busy cuffing has his hands full, so even during the alarm a teammate can **take him down** or **hold him up** (out for 10 s; every knock-out in the alarm is capped at 10 s, like the taser), **tase** him, or **bonk** him with anything thrown at his chest (a bag, a tool; 3 s dizzy; your own throw doesn't count). A rescue gives the same 1.5 s slip and no heat. Teammates see "Mouse got nabbed! Bonk, tase or tackle that guard before the cuffs click!" on the banner.
- **Cuffed** is still a setback, but you can **waddle** (1.3 m/s, nothing else) to a teammate who can free you (hold E on you). You still don't count for the van.
- Clean exits: cuffed, broke free, the guard out or dazed, pulled apart, the player gone or caught another way, the heist ending (and Play again) clear every grab, heat and slip.

### The job (#227)

Spec: `docs/superpowers/specs/2026-11-29-the-job-design.md`.

- **One public job per real heist** (`scripts/gameplay/job.gd`), picked from the layout seed when the level is built: seed 0 always gets each level's first job. None in training or the tutorial.
- **The brief's first line** is "MAIN JOB: <name>, <where>". The HUD's stats show "Job: ✓/✗", and the results add "The job: <name> ✓/✗".
- **Four jobs per target** (`Level.jobs()`):
  - Bank: the deposit box (vault), the manager's ledger (security office), bearer bonds (behind the teller counter), the vault key card (frisk the antechamber guard while he's out cold or held up).
  - Jewelry: the tiara (the basement strongroom), the client list (the manager's office upstairs), the Star (the marked case, which moves by layout: cut it; smashing it loses the job), the courier's package (outside the front door).
  - Casino: chip plates (count room), the high-roller's marker (staff lockers), the cage ledger (cash cage), the rigged deck (security office).
  - Depot: the marked crate (heavy loot in the loaded truck, also the job), the route manifest (the control room upstairs), the driver's keys (the locker room), the GPS tracker (hold E 3 s on the gate booth).
  - Mansion: the vintage car keys (garage key cabinet), the '62 Château Fauxbourg (wine cellar), the head of security's lanyard (frisk the garden guard), the forged provenance papers (the study): one per storey.
  - Marina: the commodore's logbook (clubhouse, upstairs), the yacht's keys (frisk the deck guard), the harbour charts (boathouse loft), the owner's tender (hold E at the end of the piers to untie it).
- **Job items** are loot bags with `job = true` (light, $0, except the crate and the Star's case bag). Securing one in the green zone does the job.
- **Payout:** done → the full take plus `JOB_BONUS` ($1,500 × tier) for each crew member who escaped. Not done → the take ×0.5 (stacks with "left behind"). The finishing line "Job done" is now "Heist finished".

### City Museum, night gala (#259, big maps §6)

`scripts/levels/museum_level.gd`, id `museum`, on the job board after the depot (not in the demo). A 56 × 40 m building over five levels: basement, three storeys and the roof, plus a west alley (fire escape) and an east loading bay (a ramp down to the basement).
- **Landmarks:** the atrium (three storeys high, a glass lantern on the roof, the gala, the grand stair up to the L1 balcony); the antiquities hall (L0, six cases); the old masters gallery and the modern wing (L1); the sculpture hall under its skylight with lasers across the north end (L2); the restoration lab and the curator's office (L2); the archive, security office and strongroom (basement); the roof plant and the lantern.
- **Links between floors:** two stairwells (basement to L2, the east one to the roof) with switchback flights in two lanes, the grand stair (L0 to L1), the fire escape (street to roof), the skylight (roof to L2, a drop) and the loading ramp (street to basement).
- **Ways in** (`approaches()`): **Gala guest** (social: up the grand stair, through the staff door off the L1 balcony with the curator's cloned badge); **Roof skylight** (quiet: bolt the alley gate, climb the fire escape, cut the skylight; the lasers go dark with the cameras); **Loading bay** (quiet: down the ramp, cut the roller door's chain, up the east stairwell); **Fire door** (loud: force the antiquities' fire door, smash the cases beside the party, up the west stairwell).
- **Variants:** which gallery holds the marked painting (old masters, modern wing or the lasered sculpture hall), which stairwell's L1 door is locked (the `office_door`: lockpicks or force; the roof route takes the other stairwell; the loud and bay routes either open it or detour up to L2 and down the other stairwell), the balcony guard's post (south balcony or the ring), the upstairs guard (L2 or the roof), the gala's position (the atrium, or the balcony and the donors' hall), the antiquities' best case, the gala/archive patrol direction.
- **Job:** the marked painting (a case: cut it, don't smash it; labelled "THE PAINTING"), the curator's catalogue (L2), the loan papers (basement receiving), the master key on the balcony guard (frisk).
- **People:** 4 guards (gala floor, balcony, upstairs or roof, basement; Hard adds one on the L1 galleries), 7 civilians (4 guests, 2 waiters and the curator: staff, so their badges clone), the registrar (a keyholder who opens the strongroom, trips the alarm). 12 rigged bodies on Normal. 7 cameras. Hostages in the catering kitchen; the pay phone in the lobby; the panel and tapes in the basement security office.
- **Gates between the public floor and the rest:** the staff door (L1), the two stairwells' ground-floor badge doors (`stair_door_w`/`_e`: a cloned card, or forced loud), the fire door, the alley gate and the roller door. Nothing past them is reachable without opening one (`test_museum.gd` walks the known bypasses with every gate shut). One cloned card opens one door, so the badge buys one of: the staff door, a stairwell or the strongroom.
- **Police** (#226): the lobby, and two breaches kicked in at the assault (the cloakroom's side door, the receiving room's door off the bay).
- **Casing:** public are the lobby, the atrium, the donors' hall, the cloakroom and the L1 balconies; everything else is staff only, per storey.
- **Character** (Arch kit pass, `museum_architecture.gd`): a classical civic building. A two-storey portico of six columns on three broad steps (visual) under a pediment with urns and the museum's name; a stone front of giant pilasters, arched windows, string courses and a cornice; a glazed drum and a ribbed lead dome over the atrium (solid on the roof), seen from the gala floor as a coffered inner dome round a glowing oculus; the atrium banded (gilt-lined fascias under each balcony and the roof, pilasters on every storey, a marble medallion and star under the dome); stone arches over the galleries' doorways and an arcade down the sculpture hall's west side (an aisle along its paintings), niches opposite; each room its own walls and floor (sandstone and terracotta antiquities, salon-red old masters with a runner, white modern wing, stone-blue sculpture hall, a red donors' hall), picture rails and gilt frames; a paved plaza with trees, lamps, benches and planters. The gala: bunting across the atrium, velvet banners on the balcony and the facade, a red carpet from the steps through the lobby between two rope lines, a sign over the stage. Rooms, ways in, jobs and patrols are unchanged (`test_museum_arch.gd`); new for play: the rope lines in the lobby (solid to knee height only, so they hide nobody from a guard or a camera), the arcade's columns in the sculpture hall, the portico's columns and the plaza's furniture, and the dome over most of the atrium's glass (from the roof the gala shows through the glass round it).

### Hillside Mansion (#259 rev. 2)

A multi-storey target (`scripts/levels/mansion_level.gd`, id `mansion`; not in the demo): a private collector's party on a terraced hillside, about 80 × 70 m, five storeys at `Storey.y(k)`:

- **−1 cellar:** the wine cellar (racks, the tasting table) under the garage, and the pool's pump room under the pool house, one crawl duct apart through the old foundations (two vent grates).
- **0 lower terrace:** the street, the gate, the drive with the fountain and the valet's podium, guest parking, the pool. The garage (keycard door; stairs up to the kitchen and down to the cellar) and the pool house (stairs down to the pump room) are cut into the hill.
- **1 main terrace:** the house's main floor (foyer with the pay phone, the double-height ballroom with the grand stair, the party and the hostage area, kitchen, servery with the back stairs, dining room, the gallery's display cases, the security room's panel and tapes), the garden (east: hedges, fountain, gazebo, guards on dog-walk loops), the service yard (west) and the back lawn (north) round the house.
- **2 upper floor:** the mezzanine round the atrium, the hall, master bedroom (jewel box), guest room, library, the study (keyed door, wall safe, two cash drawers), two candidate safe rooms (the steel door, lasers wired to the panel, the collector's prize) and the balcony along the garden with stairs down to it and up to the sun deck.
- **3 roof:** the sun deck, with the skylight over the study.
- **Links:** 0↔1 four (front, garden and service stairs, the garage stairs), 1↔2 three (grand, back and balcony stairs), 2↔3 two (attic and deck stairs), −1↔0 two (cellar and pump-room stairs) plus the duct.
- **Ways in:** the valet's garage card (social: clone it, then the staff way up through the kitchen), the wine cellar vent (quiet, crouched), the garden and balcony (quiet, through whichever French door was left open), the sun-deck skylight (quiet: glass, then the study's keyed door), the front doors through the party (loud). The safe room opens with a drill or the collector (a keyholder: escort him there; the alarm goes off).
- **Seeded:** which room is the safe room (top of the grand stair, or off the mezzanine's south strip), which of three balcony doors is open, the party's layout (where the guests, bar, band and buffet are), two sets of guard loops, whether the cellar guard walks the garage and cellar or the pump room and pool house, the display cases' jackpot.
- **NPCs:** 5 guards (+1 on Hard, in the gallery), the valet and the waiter (staff), 3 guests, the collector: 11 (12 on Hard).
- **Character** (`mansion_architecture.gd`, the Arch kit's pass): a grand hillside villa. A slate mansard with dormers round the sun deck (its flat top) and chimney stacks on it; stucco fronts over a stone plinth with pilasters, arched windows and arches over every doorway (the garden's French doors and the balcony's); a four-column portico on the fountain drive carrying a balustraded balcony; stone balustrades on every terrace, deck and balcony edge; a colonnade under the garden balcony. Inside: a parquet ballroom with free and engaged columns, a coffered ceiling over the atrium, a tiered chandelier and solid balustrades up the grand stair; marble foyer and gallery, tiles in the kitchen, each room its own paint, brick walls, floor and arches in the wine cellar. The garage and pool house in the same stucco and stone; a pergola over the pool's loungers, topiary, lamp posts, low flower planters, gravel walks and a roofed gazebo. New cover is slim and deliberate: the ballroom's columns, three topiary by the gazebo.

### Marina Yacht Club (#259, big maps §8)

`scripts/levels/marina_level.gd`, id `marina`, on the job board after the mansion (not in the demo). A members' club on the harbour and the owner's yacht, the *Golden Parachute*, moored stern-to off the quay. About 92 × 80 m, four levels at `Storey.y(k)`:
- **−1, the water's level:** the catwalk under the boardwalk, two piers and the cross pontoon joining their ends (a loop round the yacht), the dinghy slip down from the west lane, and the yacht's lower deck (crew mess, two aft cabins, a lobby, the owner's suite forward behind a laser curtain). Under it all, the harbour floor at wading depth (`WADE`, y −5.4), walled in, with four ladders back up: anyone who goes in the water (a jump, a shove) lands there and climbs out. Nobody falls off the map with a bag (a fall reset puts you by the van).
- **0, the street's level:** the clubhouse ground floor (the public lounge and bar; the members' wing behind the members' door), the boat yard (cradled boats, a camera pole, the travel hoist), the boathouse workshop, the boardwalk, and the yacht's main deck (the aft deck, the salon, side decks, the foredeck).
- **1:** the clubhouse upstairs (the regatta room's three trophy cases, the commodore's office, the harbourmaster's office with the panel and tapes, the balcony over the members' terrace), the boathouse loft, the yacht's sun deck (jacuzzi) and wheelhouse.
- **2:** the clubhouse roof terrace and the boathouse roof (the skylight over the loft).
- **Landmarks:** the yacht (three decks, the landmark of the map), the clubhouse's bar and roof terrace, the boathouse loft under its skylight, the catwalk on stilts under the boardwalk, the cross pontoon and the owner's tender.
- **Links:** −1↔0 the two pier ramps, the slip, the yacht's crew stair and companionway (and a side gangway on some layouts); 0↔1 the clubhouse's staff stairs and east stairs, the boathouse's two loft stairs, the yacht's sun-deck stair and bridge stair; 1↔2 the clubhouse's staff and east stairs; the boathouse roof only by the kayak racks outside and the skylight (a drop).
- **Ways in** (`approaches()`): **Member's guest** (social: the front door, clone the member's card for the members' door, out on the terrace and aboard by whichever gangway is down, down the crew stair); **Under the boardwalk** (quiet: cut the slip lane's chain, down the slip to the catwalk, along it and up the moored pier to the hull's crew door: lockpicks); **Boathouse roof** (quiet: up the kayak racks in the alley, the skylight into the loft, down through the workshop and out of the harbour doors); **Storm the yacht** (loud: force the yard gate, cross the yard and through the salon door, down the companionway). Every way ends at the owner's safe (drill, or walk the owner there: he trips the alarm).
- **Variants:** which pier the yacht is tied to (the crew door and a lowered side gangway face it), which gangway is down (the passerelle from the quay to the stern, or the side gangway from the pier up to the main deck; the stowed one's gap is railed shut), which cabin holds the safe (the owner's suite, behind the lasers, or one of the aft cabins), the deck guard's post (aft deck and side decks, or the sun deck), the quay and pier patrols with a camera on the kayak racks or in the loft.
- **People:** 4 guards (the clubhouse on both floors, the quay and yard, the piers, the yacht's deck; Hard adds one in the boathouse), 5 civilians (the bartender, a member and the harbourmaster are staff, so their cards clone; a guest; the yacht's steward), the owner (a keyholder in the salon). 10 rigged bodies on Normal. 6 cameras. Hostages in the clubhouse lounge; the pay phone in the lobby.
- **Gates between the public and the rest:** the members' door, the slip gate, the yard gate and the boathouse skylight. The roof route's edges over private ground are 1.25 m barriers, not 1.0 m rails: a running jump clears a rail (`test_marina.gd` simulates the player's capsule jumping off the kayak landing and the boathouse roof).
- **Police** (#226): the boat yard, the east end of the boardwalk and the foot of the slip.
- **Casing:** public are the street and the clubhouse lounge; everything else is staff only, per storey (the water too).
- **Character** (Arch kit pass, `marina_architecture.gd`): a nautical club. The clubhouse reads as pitched-roofed (a slate mansard skirt outside the roof terrace's parapets, over nobody's head), a gabled cabana over the roof bar, arched windows upstairs and flat ones below, white trim and a navy plinth (never across a door), rope posts by the door; white balustrades on the balcony and the boardwalk's edge; a flagpole with a yardarm and signal flags on the deck; the boathouse in blue clapboard with white-trimmed gable fronts over its parapets, big red doors (slid open on the harbour side) and timber trusses; lamp posts and mooring bollards along the boardwalk, palms; the yacht with a curved bow (solid, short of the basin's ladder), a flared gunwale and gold sheer line (open over the crew door and beside the side gangway), a curved windscreen, an arched hardtop on struts over the sun deck, a radar arch and her name on the transom. Rooms, ways in, jobs and patrols are unchanged (`test_marina_arch.gd`); the solids are thin posts, palms and bollards, plus the bow, which waders can no longer walk through (it was a visual box).
- **Not built:** the spec's second exit (the harbour patrol's speedboat): the escape is heist.gd's van zone, shared by every target, so a second exit is a change to shared code for its own PR. The water has no slowdown (that needs a player-speed hook outside this level).

### Ironclad Depot across four storeys (#259 rev. 2)

The depot becomes a big map (`scripts/levels/depot_level.gd`; ASCII plan at the top). The original yard keeps its rooms, coordinates and names (the chained gate, the booth and its pay phone and GPS tracker, the garage with trucks A/B/C, the office with the dispatch board, panel, tapes and petty cash, the break room's hostage area, the driver, the three original guards and their routes, the two cameras), so `--dev-tools-run --level=depot`, `test_depot.gd` and seed 0 behave as before. What changed on the ground floor: the old inner fence lines went (the yard opens into a compound 88 × 50 m), the garage became a double-height hall, and the route manifest moved upstairs and the driver's keys to the new locker room. Around it:

- **Perimeter** (storey 0): a 2.5 m fence (no jump clears it) with the chained **yard gate** (the original), the **truck gate** (an `AlarmedDoor`: a cloned card opens it quietly, barging it trips the alarm), the **staff turnstile** (a keycard door), the **rail gate** in the west fence where the spur comes in, a **weak stretch** (a chained section: the west fence by the fuel yard, or the east fence behind the staff block, by layout) and the **drainage culvert** (a crawl under the south fence, grate on the street side). The neighbours' walls close the outside strip, so nobody walks off the map.
- **Ground floor**: the **fuel yard** (pumps under a canopy, a tanker) and the open-fronted **wash bay** (brush gantry) west; the **north lot** behind the garage (the rail spur and a **boxcar**, two bonus crates behind its chained door; pallets, a dumpster); the **staff block** east (**locker room** with stairs down; **canteen** with a till; a door between them and one each to the yard: a loop); the **vehicle ramp** down from the east yard (1.25 m barriers on its sides and head); the **guard tower** in the east yard.
- **Upstairs** (storey 1): the garage's **catwalk** along its north and west walls over the trucks' noses (stairs down to the bays, the roof stair up to a hatch); the **alley landing** (outdoor stairs up from the alley between the garage and the office, doors into the catwalk and the control room); the **control room** over the office (landmark: the wall of monitors; the radio desk with the manifest; an open window over the yard behind a 1.25 m sill; the roof stair to the second hatch; the outdoor **staff stairs** up its east side); the **tower deck**; the maintenance stairs' half landing behind the garage.
- **Basement** (storey -1): down the ramp to the **ramp bay**, the **counting room** (landmark: the coin sorter; the locker room's stairs come down here) and the **coin vault** (3 sacks, $3k each, heavy; a chained grille or a badge door by layout).
- **Roof** (storey 2): the **garage roof** (landmark: the comms mast and dish; cabinets to hide behind; the depot's name along its front), a plank bridge over the alley, the **office roof**. A padlocked **hatch** on each (bolt cutters or force), over each roof stair. The outdoor **maintenance stairs** (two flights) climb from the north lot to the garage roof's north edge.
- **Floors link in two places or more**: 0↔1 by the garage stairs, the alley stairs, the staff stairs, the tower stairs and the maintenance stairs; 1↔2 by the two roof stairs (through their hatches) and the maintenance stairs; −1↔0 by the ramp and the locker room's stairs. The catwalk, the alley landing and the control room make a loop with the yard; the two roofs join over the bridge.
- **Six ways in** (`approaches()`): **Cut the yard gate** (quiet, the classic), **The fence's weak stretch** (quiet: round the outside to whichever side is weak, through the fuel yard or down the alley), **The culvert to the coin vault** (quiet, crouched: under the fence by the tower, down the ramp, the vault's lock), **Rail spur and the comms roof** (quiet: the rail gate, the north lot, the maintenance stairs to the roof, the garage hatch, the catwalk and down to the bays: the rail gate is the lock; the hatch is the unseen way into the garage, since the bridge has barriers and jumping off a roof lands you in the guarded yard), **Shift change: the staff turnstile** (social: a card cloned from the trucker on his tea break in the street, the staff stairs, through the control room and along the catwalk) and **Barge the truck gate** (loud: the alarm from the start). The trucks keep their old ways: the spreader (quiet), the drill (loud), the driver (a keyholder).
- **The job** spans two floors: the marked crate in the loaded truck, the route manifest in the control room upstairs, the driver's keys in the locker room, the GPS tracker on the booth.
- **NPCs** (at most 12): the booth, yard and garage guards (two routes each, as before), the tower guard, the control-room guard (round the control room, across the landing and along the catwalk), a roving guard (the north lot, the basement or the roofs, by layout), Hard's extra guard in the office; the driver; two mechanics, the canteen cook and a trucker on his tea break in the street (staff: their cards clone). 11 on Normal, 12 on Hard. 5 cameras (yard, garage, fuel yard, north lot, ramp bay).
- **Layout variants** (`choice()`; seed 0 is the reference): `fence` (the weak stretch west or east), `vault` (the coin vault's grille or badge door), `post` (the roving guard's storey), plus the old `jackpot` (which truck is loaded) and `guards` routes; odd seeds mirror it all.
- **Edges:** the street meets the compound only at the 2.5 m fence and its gates; the ramp's sides and head, the control room's window, the tower deck (2 m from the east fence) and the roof bridge have 1.25 m barriers (`test_depot_storeys.gd` runs and jumps a player capsule at each, standing and crouched); the outside strip ends at walls.
- **Police** (#226): the east and west yard, the office, and the north lot.
- **Casing:** the street is public; everything inside the fence is staff only, on every storey (one tall restricted box).
- **Character** (Arch kit pass, `depot_architecture.gd`): gritty industrial. Security fencing (posts, rails, warning plates, razor wire, a sign gantry over the yard gate) and floodlight masts at the compound's corners; the garage in corrugated cladding with clerestory windows, a roller-shutter box, hazard-striped jambs, steel portal frames inside and a sawtooth north-light block on the comms roof (solid, 1.4 m: cover nobody climbs) beside a real dish (now solid); a lean-to on the parts store, a sawtooth over the wash bay, a pitched roof on the staff block, a hip roof on the guard tower; the fuel canopy with a striped fascia; the office's brick under a string course, flat windows and a framed, hooded control-room window; the vehicle ramp's curved walls (solid, 1.25 m: a wing flaring out of its mouth on the west, a fillet too tight to hide in on the east, where the culvert's path passes) and concrete ribs over its descent; floors, dados and markings per room (raised tiles upstairs, tread plate in the coin vault, oil stains in the bays); lamps and trees on the street. Rooms, ways in, jobs and patrols are unchanged (`test_depot_arch.gd`); what's new for play is cover: the 1.4 m north-light block and the solid dish on the comms roof (the roof guard walks round them), and thin masts, lamps and a bench in the yard and street.

### Visual effects (#119)

- `scripts/vfx/vfx.gd` (created by heist.gd) works like `Sfx`: the host maps each `heist_event` to an effect and a place (an obstacle, a camera, a player or a bag) and tells every peer to spawn it.
- The effects are CPU particle bursts built from primitives: sparks (drilling and forced doors), glass shards and a glint (display cases), splinters (broken doors and forced gates), chain bits (cut gates), static (jammed cameras), a "+$" pop on secured loot, an expanding flash for the EMP, and a drifting cloud for smoke. Smoke and the EMP come from the synced `heist.effects`.
- The art pass can swap the meshes and materials behind the same effect names.

### M11 implementation notes (tutorial)

- Spec: `docs/superpowers/specs/2026-11-29-tutorial-heist-design.md`. `scripts/gameplay/tutorial.gd` runs a host step machine over the `training` warehouse.
  - **Part 1** (11 steps): you're crew and the bot Rook is the saboteur.
  - **Part 2** (5 steps): you're the saboteur. The practice warehouse has no assault, so there the police arriving still wins; the last steps say how a real job differs (stall the van, tip off the cops, keep the crew short of the score). Part 1's reveal says some heists have no saboteur at all.
  - Steps finish on heist events made by a player (not a bot, unless the step is about the bot helping) or on checks. A hint shows after 20 s, and "[F2] skip" after 60 s.
  - An alarm that trips too early in part 1 is called off. A heist that ends early jumps to the reveal, so it never gets stuck.
- **Bots** (solo only): Rook, Ace and Mouse are host-local fake peers (`Network.bot_ids`) with real player bodies.
  - They act through the normal host requests: `Network.act_as_bot()` makes every request handler's `_sender()` return the bot.
  - Roles deal them in but never send them anything, and payouts skip them.
  - Idle bots wait on the street, out of the training guard's sight.
- `--tutorial` hosts it. `--dev-tutorial-run` plays both parts headless (about 60 s).
- **Getting there** (#153):
  - First launch asks once: "Play the training heist?"
  - The main menu has a **Tutorial** button (solo, with bots).
  - At staging, the host's pause menu offers **Training heist** for co-op (no bots).
  - The pause menu shows **Skip tutorial** during it.
- **Saving**: finishing a part saves `profile.tutorial_done` (1 or 2) and grants **500 XP** the first time. Part 1 also unlocks the **Graduate** mask (earned, not sold). Scripted dev runs use `profile_dev.json`.

## 6. Progression (meta)

Spec: `docs/superpowers/specs/2026-11-29-progression-economy-design.md`. Progress is **cosmetic and social only**: nothing you earn changes a gameplay number.

- **Payouts** (`scripts/gameplay/progression.gd`), computed by the host at the reveal and sent privately:
  - The crew split the secured cash; anyone left behind gets half. A getaway short of the score line pays a quarter.
  - **Quiet job:** crew who win a heist where the alarm never rang get +25 % of their cut.
  - A completed objective pays its bonus.
  - The saboteur gets a fixed $6k for a win or $1.5k for a loss.
  - Everyone gets $500 for finishing, and $0 for leaving early.
  - **A heist under 2 minutes** pays everything but your cut pro rata (the $500, the objective, the job bonus, the saboteur's pay, the finishing and win XP): a 25 s smash-and-grab or a quick bust isn't worth farming.
  - One heist pays at most $25k.
- **Crew rank**: XP = payout ÷ 10 + 100, + 150 for a win (the 100 and 150 pro rata under 2 minutes). Rank `r` needs `500 × r^1.6` XP, up to rank 50. It's shown next to names as `[12]`.
- **Unlocks** (`scripts/gameplay/unlocks.gd`): 24 cosmetics (8 masks, 8 outfits, 4 van paints, 4 tool skins), each gated by rank and bought with cash in the **Locker** (pause menu, staging only).
  - Masks and outfits sync to everyone. Each player also wears a band in their own colour, so they stay easy to tell apart.
  - The van shows the host's paint. Tool skins only show in your own hands.
  - The looks are programmer art for now; M7 replaces the meshes behind the same ids.
- **Save**: `user://profile.json` (`Profile` autoload). It's versioned and migrated, recovers from corruption, and is written atomically. Use `--profile=NAME` to keep separate saves on one machine. Steam Cloud comes with M6.
- No microtransactions, ever.

## 7. Tech plan

| Area | Choice |
|------|--------|
| Engine | Godot 4.7, GDScript |
| Networking | Host-authoritative, `MultiplayerSynchronizer` / RPCs. ENet for LAN/dev/CI; Steam (our own `SteamPeer` over Steam Networking Messages, relayed) for online — both behind `Network` autoload |
| GodotSteam | **GDExtension 4.24** (Steamworks SDK 1.65), pinned in `addons/godotsteam/` via Git LFS (`addons/godotsteam/VERSION`). Only `SteamService` touches it. App ID 480 (Spacewar) until we have our own |
| Lobby | Steam lobbies + friend invites (GodotSteam) |
| Procgen | Room-chunk graph with seeded RNG (seed shared by host so all clients build the same map) |
| Testing | GUT unit tests for objectives/procgen; multiple local instances for netcode |
| Art | Kenney placeholders → low-poly style pass later |

## 8. Milestones

The full production plan (phases, exit criteria, disciplines, risks) is in [`ROADMAP.md`](ROADMAP.md). Summary:

| # | Milestone | Done when… |
|---|-----------|------------|
| M1–M3 | Prototype | **Done**: LAN co-op, the bank heist, saboteur mode + reveal |
| M4 | Van tools | Six physical tools, one hand slot, tool-gated bank obstacles with dirty fallbacks, jammer, job brief |
| M5 | Levels + hostages | Level framework + Jewelry Store; civilians witness/panic; hostages and a hostage area |
| M6 | Online & voice | Steam lobbies/invites/P2P relay, proximity voice chat, smooth remote movement |
| M7 | Vertical slice | The bank at final art/audio/UI quality |
| M8 | Progression & economy | Payouts, rank, unlocks, save + Steam Cloud |
| M9 | Content complete | 4 targets with variants, ~10 tools, ~30 objectives, difficulty tiers |
| M10 | Steam page + demo | Store page, trailer, Next Fest demo, achievements, crash reporting |
| M11 | Beta & polish | Settings, accessibility, tutorial, localisation, performance, Steam Deck |
| M12 | Launch 1.0 | Release candidate, launch checklist, post-launch plan |

## 9. Open questions

- ~~Top-down vs first-person?~~ **Decided: first-person**, low-poly 3D. Consider a third-person "spectate" view for caught players.
- Proximity voice chat? Even more valuable in first-person and huge for streamer content, but adds scope — revisit after M3.
- Price point: $9.99–$14.99 with a 4-pack bundle discount.
