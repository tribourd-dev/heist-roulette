# Police assault (overtime) — design

> Date: 2026-11-29 · Status: approved (2026-11-29). Issue #226 (gameplay audit P4, `docs/audit/2026-11-29-gameplay-audit.md`). The owner chose **overtime** (approach B below) and **officers that reuse the guard code** (approach A). Anything marked **[call]** is the author's proposal and can be overruled in review.

## Intent

Going loud should be a second act, not an anticlimax. Today, when the police timer reaches zero, `heist.gd` calls `_end(FAILED, "The police arrived…")` and the round is over. Instead, the police **storm the building**: officers come through the entrances in waves and cuff whoever they catch, and the crew can still fight its way to the van.

The saboteur's goal is "trip the alarm, run out the clock". With overtime, the clock running out no longer wins the round on its own. The saboteur now wins only if the crew doesn't get out. The loud half matters to every role.

The feel to aim for is **desperate but doable**. A crew caught in the vault when the timer hits zero should rarely get out; a crew already near the van usually should.

## Goals

- When the police timer hits zero in a real heist, an **assault** starts in place of the fail.
- **Officers** arrive in **waves** through at least two **police entries** per level, hunt the nearest free player and **cuff** on contact, exactly as alerted guards do.
- A short **assault clock** caps it. When it runs out, "SWAT sealed the building" ends the round.
- The crew can still **escape in the van**. The van and the green zone stay reachable: no entry is next to them.
- The crew can fight back with what it has during an alarm: the taser, the pistol's warning shot, running, and freeing cuffed teammates. **Smoke and breaking line of sight shake pursuit** (owner's choice, below).

## Non-goals

- **Killing, wounding, health or guns for officers.** Officers cuff, like guards. That's the weapons spec's rule: the tone stays heist comedy.
- New art. Officers are greybox, like guards: a different colour and a POLICE label.
- Police vehicles, a perimeter outside, snipers, helicopters.
- Changing the casing or alarm phases, or the police timer's length.
- Officers in the tutorial or the practice warehouse.

## Anti-goals

- **An unwinnable last stand.** If overtime almost never ends in an escape, it's the old fail screen with extra steps.
- **A free extra minute.** If the assault is easy, the police timer stops mattering, and with it the saboteur's job.
- **A spawn trap at the van.** No officer appears where the crew is escaping to.
- **Hidden-information leaks.** Officers don't know or reveal roles; they cuff the saboteur too.

## Approaches

### When the timer runs out (chosen by the owner)

| | Approach | Trade-offs |
|---|---|---|
| A | The saboteur has already won at zero; the assault is a scramble where the crew only saves its own cut and objectives. | The saboteur's balance is unchanged, but the round is decided before the exciting part. |
| **B** | **Overtime.** Zero starts the assault. The saboteur wins only if the crew doesn't get out (everyone caught, or the assault clock runs out). | The loud half matters to everyone. The saboteur's job gets harder, so the numbers need tuning (below). |

**Picked: B (owner).**

### How officers are built (chosen by the owner)

| | Approach | Trade-offs |
|---|---|---|
| **A** | **A `Police` node spawns officers that are guards in a "police" mode** (no patrol, no suspicion meter: hunt and cuff). | The taser, the warning shot, freeing, barks, captions and the HUD's detection arcs all work on officers for free. `guard.gd` grows a mode. |
| B | A separate `officer.gd` NPC. | Cleaner to read, but every system that knows guards would need teaching about officers. |
| C | No new NPCs: existing guards turn into police. | Cheapest, but no "they're coming in" moment, which is the point. |

**Picked: A (owner).**

## Rules

### Phases

1. **ALARM**, as today: the police timer counts down (120 / 90 / 70 s on Easy / Normal / Hard).
2. **ASSAULT**, new: at zero, in a real heist (not training, not the tutorial), the heist enters a new state `State.ASSAULT` **[call]** instead of failing.
   - The banner says "THE POLICE ARE STORMING THE BUILDING! %d s" with the assault clock.
   - The music plays its alarm layers at full, plus a new `assault` stinger slot (`assets/music/shared/assault.ogg`; silent until music exists, like every stem).
   - A caption reads "[Police burst in]".
   - `is_alarm()` stays true during ASSAULT **[call]**, so everything that already reacts to the alarm keeps doing so: guards chase, civilians cower, cameras stand down, the negotiator, the lighting's lockdown. A new `is_assault()` tells the two apart.
3. **The end**, one of:
   - **Escape:** the van leaves (hold E on the van, as today). The usual escape rules decide the winner.
   - **Everyone caught:** every non-saboteur is caught or tied at once. The saboteur wins, as today.
   - **Sealed:** the assault clock reaches zero → `_end(FAILED, "SWAT sealed the building. The crew is busted.")`. The saboteur wins if there is one.

### The assault clock and waves

| | Easy | Normal | Hard |
|---|---|---|---|
| Assault clock | 75 s | 60 s | 45 s |
| Officers per wave | 2 | 2 | 3 |
| Wave interval | 20 s | 20 s | 20 s |

**[call]**, in `difficulty.gd` alongside the police timer, so tuning lives in one place.

- The **first wave** arrives the moment the assault starts. Later waves follow every interval until the clock ends: Normal gives waves at 0, 20 and 40 s, so 6 officers.
- Each wave picks its entries round-robin from the level's police entries, so waves come from different sides.
- Officers stay until the round ends. Officers knocked out by a taser or takedown get back up when they wake, as guards do.
- **No negotiator time during the assault [call].** Releasing a hostage or meeting a demand no longer adds time to the assault clock (it would make overtime endless). The negotiator's lines stop at the assault.

### Officers

- An officer is a guard (`guard.gd`) with `police := true` **[call]**, created by the `Police` node at an entry. Like `on_rail` for the tutorial guard, the mode switches behaviour inside the existing guard code:
  - **No patrol and no suspicion meter.** From the moment it spawns it is alerted and runs `_chase`: the nearest catchable player, `CHASE_SPEED`, cuff within `CATCH_RANGE`.
  - **Same speed as a chasing guard** (4.0 m/s): slower than a walking player (4.5), faster than one carrying loot (3.4). Carrying a bag out under fire is the real risk.
  - **Looks:** a black greybox body (guards are already dark blue), a POLICE label above it, and a hi-vis yellow band **[call]**.
  - **Barks:** the existing police lines plus new "assault" lines ("Police! Get down!", "Hands where I can see them!") through `barks.gd`, captioned.
- **What works against officers** (owner's choice: B):
  - **Taser:** works as on any chasing guard. Out cold for `TASE_CHASE_TIME` (10 s), 3 charges per heist, as today.
  - **Warning shot:** officers duck for cover (4 s), as chasing guards do.
  - **Smoke and line of sight (new):** officers, and chasing guards during ASSAULT, only chase someone they can **see** (`can_spot`, so smoke, walls and the open-door panels from #229 block them).
    - When they lose sight, they go to the **last place they saw you** and search there (the #224 search, 8 s). Then they pick the nearest player they can see, or keep sweeping toward the nearest player's last known area.
    - Today a chasing guard heads for the nearest catchable player anywhere, with no sight check; this rule replaces that during ASSAULT **[call: only during ASSAULT, so the ALARM phase plays as it does now]**.
  - **Pistol hold-ups and takedowns stay off** during the alarm and the assault, as today (`weapons.gd _can_hold_up` and `takedowns.gd _can_be_taken_down` both refuse during the alarm). Charging police aren't pushovers.
- The detection arcs: an alerted officer that can see you shows a red arc. Bodies: nobody cares in ALARM.
- Officers ignore civilians and staff, and don't take part in the hostage or negotiation systems.
- Officers are host-simulated and synced like guards. They spawn on the host only, and their nodes replicate through the existing guard sync. **How exactly they appear on clients is the builder's call** (a spawner, or an RPC that builds the same node on every peer); guards are built by the level on every peer today, and officers can't be.

### Police entries (per level)

Each level declares `police_entries() -> Array[Vector3]` **[call]**: at least two floor points where officers appear. Each must be **at least 12 m from the van's green zone** and reach the building's interior on the navmesh.

Proposed spots (builder to confirm against the navmesh):
- **Bank:**
  - a fire exit in the north wall behind the vault;
  - a side door in the east wall of the main hall.
  - Both are new wall gaps that stay closed (solid wall) until the assault, then open with a "door kicked in" visual. The bank's only entrance today is the back door by the van.
- **Jewelry Store:** the front door on the east side street, and the stock room.
- **Casino:** the staff door and the security office. The main entrance is too close to the van.
- **Depot:**
  - breach gaps in the east and west yard fences;
  - the office door.
- **Training:** none (no assault).

### Freeing, escaping, payouts

- **Freeing a cuffed teammate** works as today: hold E, `FREE_TIME`. Officers cuff the freer if they reach them.
- **The van can leave with no loot during the assault [call].** Today the van needs some secured cash ("Secure some loot first"), so a saboteur can't end the heist in the first second. That reason doesn't apply in overtime, and keeping the rule would make the assault unwinnable for a crew that tripped the alarm before banking anything. An empty escape pays as today ("got away with nothing").
- **Escaping during the assault** is a full escape: same payouts, same rules for left-behind teammates. No extra penalty **[call]**; the danger is the cost.
- The **results screen** says how it ended: "Escaped during the assault!" or "SWAT sealed the building." The reveal flow is otherwise unchanged.

### Saboteur

- The saboteur keeps their win conditions, with the timer one replaced: they win if **every non-saboteur is caught or tied at once**, if the **assault clock runs out**, or if the van leaves with only them.
- Officers cuff the saboteur like anyone else. Their overtime job is stalling: standing in doorways, throwing loot, leading teammates into officers. That's all deniable.
- New sabotage task suggestions (untracked, like the others) **[call]**: "During the assault, keep the crew from reaching the van."

### Objectives and achievements

- Existing objectives keep working: "the crew escapes" and the alarm-related ones read the same events.
- **Photo Finish** (escape with under 10 s on the police timer) counts only escapes **before** the assault **[call]**. `time_left` sits at 0 during the assault, so its check needs `not is_assault()`.
- New, optional for this issue **[call]**: an achievement "Hot exit: escape during the police assault", and an event `assault_started` for telemetry and objectives. If they make the PR too big, they go in a follow-up issue.

## Events and sync

- New heist events:
  - `assault_started` {}
  - `officers_arrived` {entry, count}
  - `assault_sealed` {}
  - Each gets a `Sfx.EVENTS` entry: `assault_started` → a siren/breach sting, global; `officers_arrived` → a door kick at the entry.
- New synced state on `heist.gd`: `state` gains ASSAULT, and `assault_left: float`. `Network.PROTOCOL_VERSION` bumps.
- `time_left` stays at 0 during the assault. HUD, captions and music read `assault_left`.

## Testing

- **Unit:**
  - the phase change at zero (and no assault in training);
  - the wave schedule per tier;
  - the entry rules (≥ 2 per real level, ≥ 12 m from the green zone, on the navmesh);
  - officers spawn alerted and cuff on contact;
  - the taser and warning shot work on officers, and hold-ups and takedowns don't;
  - an officer that loses sight of you (smoke, a wall) goes to your last known spot instead of homing in;
  - the van can leave with no loot during the assault;
  - the end conditions (escape, everyone caught, sealed) with and without a saboteur;
  - the negotiator stops adding time.
- **A scripted check** (a `--dev-assault-run` flag, or a scenario in the playtest runner, `scripts/dev/scenarios.gd`, the builder's call):
  - the timer is forced to zero, waves arrive from two entries (`--log`);
  - a player near the van escapes after the timer;
  - a player deep in the vault is caught before reaching it.
- **Human playtest** (not for Claude): does overtime feel desperate but doable, and are the clock and wave numbers right?

## Left to the builder

- How officers replicate to clients (see Officers). Officers are removed on Play again and on a level change.
- ASSAULT goes at the **end** of the `State` enum: `objective_tracker.gd` and `progression.gd` hard-code `STATE_ESCAPED := 3`.
- The hostage area's time bonus and the negotiator stop adding time once the assault starts (`hostages.gd`, `negotiation.gd`).
- The navmesh is baked once when the level is built, so the bank's new entry gaps must be in it from the start (closed by a non-navmesh blocker until the assault).
- The exact entry positions and the "door kicked in" visual.
- Whether ASSAULT is a new enum value (proposed) or a flag inside ALARM, as long as `is_alarm()` stays true and every reader of `state` (music, captions, lighting, results, telemetry, the HUD) is checked.
- Bark lines beyond the two examples. The usual i18n rules apply to every new string.
