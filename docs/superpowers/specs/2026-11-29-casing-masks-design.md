# Casing the joint: masks off, masks on — design

> Date: 2026-11-29 · Status: approved. The owner asked for "any other features you would like to see" toward a heist that feels like a real robbery, and delegated the details; anything marked **[call]** can be overruled in review. · Builds on the takedowns spec and the weapons spec.

## Intent

Real crews **case the target** before they do anything: they walk in as customers, count the guards, find the cameras and the phone, then put their masks on. Today the heist starts with the crew already "wanted": any guard who sees you gets suspicious. This adds the first beat of a real robbery: a quiet scouting phase, and a clear moment when it becomes a crime.

## Goals

- Every heist starts with the crew **unmasked**. Unmasked, you're a member of the public:
  - guards and cameras **ignore you in public areas** (the bank hall, the shop floor, the casino floor, the street);
  - in **restricted areas** (back rooms, offices, the vault, the depot yard) they get suspicious at **half** the usual rate, and a full meter raises the alarm: "A guard caught someone snooping!";
  - you **can't do anything criminal**: no tools, loot, takedowns, weapons, grabbing or tying. You can walk, look and talk.
- **Mask up**: hold **X** (gamepad: D-pad up) for **1 s**. It's one-way for the heist. Masked, everything works as it does today, and guards are suspicious of you anywhere.
- The HUD says which you are: "UNMASKED — you're a customer. Hold X to mask up." The mask on your character shows only when masked.

## Non-goals

- Disguises, uniforms or stolen keycards from casing.
- Guards who escort trespassers out or talk to you.
- Masks in the tutorial (the practice warehouse): it starts masked, and so do the dev runs and unit tests.

## Anti-goals

- **A free scouting phase.** The police clock already runs from the start, so time spent casing is time lost.
- **Hidden-information leaks.** Masking up is visible to everyone and says nothing about roles. (A saboteur who masks up early and walks into a guard is just "a bad crew member".)

## Approaches

| | Approach | Trade-offs |
|---|---|---|
| **A** | **A synced `unmasked_ids` list in `heist.gd`.** Empty means everyone is masked, which is what tests, dev runs and the tutorial get. `can_act()` refuses unmasked players, so every provider's gate already covers "nothing criminal". Guards and cameras ask `heist.spot_factor(player)`: 0 in public, 0.5 trespassing, 1 masked. Levels list their restricted areas. | One rule in one place for actions; one factor for spotting. Tests keep working because the default is "masked". |
| B | A per-player "masked" flag, owned by each player's peer. | Clients could fake it, and every provider would need its own check. |

**Picked: A [call].**

## Rules

- `heist.casing_enabled`: set by the game for real sessions; off for dev runs, the tutorial and the training level. When on, `start_heist()` puts every player in `unmasked_ids`.
- `request_mask_up()` (any peer, after holding X for 1 s locally): the host removes them from `unmasked_ids` and emits `masked_up {by}`.
- Restricted areas per target [call]:
  - bank: the back rooms (office, vault, antechamber);
  - Jewelry Store: the stock room and the manager's office, and the fenced back yard;
  - casino: the back rooms and the cash cage;
  - depot: the whole fenced yard.
- Joining mid-heist spectators are unaffected. A player who's caught stays as they were.

## Testing

- `test_casing.gd`: unmasked can't act (pick up, takedown, weapon); public areas are ignored by guards and cameras; restricted areas build suspicion at half rate and alarm with the snooping text; masking up restores everything; `casing_enabled` off = everyone masked; Play again unmasks everyone again.
- The dev runs and the tutorial stay green (they run with casing off).

## Open questions (playtests)

- Is half-rate suspicion in restricted areas too lenient?
- Does casing slow the start of the heist too much for repeat runs? (A host option to skip it could follow.)
