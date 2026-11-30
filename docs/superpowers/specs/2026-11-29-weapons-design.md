# Weapons — design

> Date: 2026-11-29 · Status: approved. The owner asked for "weapons for the heists as you see fit" and delegated the details; anything marked **[call]** can be overruled in review. · Builds on the takedowns spec (takedowns, bodies, pay phones) and the van tools spec (the rack, the hand slot).

## Intent

Real robbers carry weapons mostly to **control people**, not to fight. A weapon here is a faster, riskier way to do what the crew already does by hand: make people stop, get down and stay quiet. Each one trades the quiet of a takedown for reach and speed, and each one can turn a quiet job loud in a second.

## Goals

- Two weapons on the van rack, carried in the hand slot like any tool:
  - **Pistol**: hold people up from a distance, and fire a warning shot.
  - **Taser**: knock someone out from a few metres away, even a guard who's chasing you.
- They use **F**, the takedown key. With a weapon in hand there's no takedown (that needs empty hands), so F means "use the weapon".
- New objectives and sabotage tasks that use them.

## Non-goals

- **Killing, wounding or blood.** Nobody is shot. The pistol is for hold-ups and warning shots only; the taser knocks people out, and everyone wakes up. The tone stays heist comedy.
- Guard weapons, health or player damage. Guards still catch (cuff) players.
- Ammo pick-ups or reloading. (Aiming down sights and hold-up lines came later: `2026-11-29-aim-and-holdup-lines-design.md`, #267.)
- New art: greybox shapes and labels.

## Anti-goals

- **Weapons as the answer every time.** A hold-up wears off; a warning shot trips the alarm; the taser runs out. A careful crew still sneaks.
- **Hidden-information leaks.** Who fired, held up or tased someone is visible in the world; roles are never revealed by these systems.

## Approaches

| | Approach | Trade-offs |
|---|---|---|
| **A** | **A `Weapons` node** next to `Takedowns`, with the same small API (`get_takedown`, `request_action_start/end`, `hold_status`, `actions`). The player's F channel asks Takedowns, then Weapons. Ranged aim through the existing `aim_target()` hook (as the jammer does). Weapons are ordinary tools (`Tools.DEFS`, the rack). | Reuses the host-timed hold, the rack, the hand slot and the out-cold state. Two small new things: a ranged aim, and a "surrendered" flavour of out cold. |
| B | Weapons as a new input and a separate HUD "weapon slot". | More controls to learn, and it breaks the one-hand-slot rule every tool follows. |

**Picked: A [call].**

## Rules

### The pistol

- **Hold up** (aim at a person within **8 m** with a clear line of sight, hold F **0.6 s**):
  - a **civilian** (free, not out cold) surrenders: hands up, on their knees, for **20 s**. They don't witness or run while surrendered. Tie them (E) to keep them;
  - a **guard** who isn't chasing (no alarm) surrenders the same way, from any angle, even if he's suspicious. When the 20 s run out he raises the alarm, like a guard who wakes up. Tie him to keep him;
  - Surrendered people count as **bodies**: other guards who see them get suspicious.
  - Alarmed guards can't be held up.
- **Warning shot** (aim at nobody, hold F **0.3 s**; 8 s cooldown):
  - during stealth it **raises the alarm** at once: "Shots fired!";
  - civilians within **20 m** panic (cower) at once;
  - guards within **12 m** who are chasing **take cover for 4 s**: they stop where they are. It buys the crew a moment.
- Events: `held_up {by, target}`, `warning_shot {by}`.

### The taser

- **Tase** (aim at a person within **7 m**, clear line of sight, hold F **0.3 s**): they're **out cold** like a takedown, **30 s** [call]. It works on **chasing guards** too, the only way to stop one; a chased guard is down for **10 s** [call].
- **3 charges** per heist, shown on the HUD. Spent: "Taser empty". Play again refills it.
- The crackle is heard: guards within **6 m** come to look (stealth).
- Event `tased {by, target}`.

### Being seen with one

- Carrying a weapon counts as **acting** (it's a tool), so civilians who see it fill their witness meter, as with any tool today.

### Objectives and sabotage

- **Loyal** `crowd_control`: "Hold up 3 people."
- **Loyal** `zapper`: "Tase a guard who's chasing the crew."
- **Chaos** `trigger_happy`: "Fire a warning shot."
- Sabotage tasks (every real target): "Fire a warning shot while the crew is sneaking.", "Waste the taser's charges."

## Testing

- `test_weapons.gd`: hold-ups (range, line of sight, civilians and calm guards only, 20 s then alarm, tie keeps them, they're bodies); warning shot (alarm in stealth, civilians panic, chasing guards stop 4 s, cooldown); taser (range, charges, works on chasing guards with the short time, noise, Play again refills); F with a weapon doesn't take down.
- Objective rules in the tracker tests. `--dev-stealth-run` and `--dev-tools-run` stay green.

## Open questions (playtests)

- Is 20 s of surrender too generous for an 8 m hold-up?
- Do 3 taser charges make chases too easy?
