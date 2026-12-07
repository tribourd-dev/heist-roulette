# Pick up: one way to move a person (design)

Status: approved by the owner 2026-12-06 (decisions below). Issue #853. Replaces dragging
(#55, T on a tied person) and the player grab-and-hold (E on a standing
teammate, then a second player ties). Builds on the limp bodies (#409-#411).

## Why

Moving people had three systems with three controls and three looks:

| Before | Who | Key | Look |
|---|---|---|---|
| Grab and hold | a standing player | hold E (keep holding), a second player ties | they freeze next to you |
| Drag | a tied civilian, guard or player | T | they slide along behind you |
| Pick up | anyone limp (out cold, knocked down) | hold T | over your shoulder |

Players had to learn which applied when, and the grab-and-hold needed two
people for one tie. The goal is one rule: **if they're down or tied, hold T
and they're in your arms.**

## The rule

- **Pick up (hold T, 0.6 s)**: anyone who is **downed** (lying limp: out cold,
  knocked down, slipped) or **tied** (a civilian, a guard or a player) can be
  picked up by a free, empty-handed player. They are held **in front of you**,
  across your arms at chest height, so your view shows them. Carrying is
  carry speed, no sprint or jump (as before).
- **G** puts them down in front of you, **Q** throws them (as before). A
  tied person who lands gets up where they land, still tied.
- **Wriggle free** (players only): a carried player mashes Jump (8 taps, the
  human-pace cap from K15) to drop out of your arms and get up.
  - A **tied** player can't wriggle. They **work the ropes loose** first:
    hold Jump for 20 s (progress kept if they let go; on the floor or in
    someone's arms). Once untied they can wriggle as above.
  - A knocked-out player carried still stays out up to 10 s in all (#411),
    and can wriggle during it, as before.
- NPCs don't wriggle: a downed guard or civilian whose knock-out ends in your
  arms gets up and leaves them (as before); a tied one stays until put down,
  thrown or untied. Nobody ties or unties someone in another's arms (a tie or
  untie under way stops when they're picked up); if they're untied anyway,
  they drop out of your arms.

## What changes for players (restraints)

- **No grab of a standing player.** E on a teammate no longer grabs.
- **Tie only when downed**: E on a limp teammate ties them (2.5 s, anyone,
  as now). Not while someone carries them.
- **Untie** (E, 5 s, another player) unchanged; plus the self-untie above.
- "Held" now means **carried**: everything that asked `is_held` (can't act,
  guards don't chase you, the van count, the label "(carried)") keeps working.

Civilians keep their **standing grab** (hold E, they follow you): it's
hostage-taking, not moving a body, and the teller uses it.

## How it's built (preserve what works)

- `LimpBodies` is the only carry system. Picking up a tied person who isn't
  limp spawns a **held body** for them (a LimpBody flagged `held`, the same
  network path as a knocked-out body), so drop, throw, the synced position,
  the "rules ask where the body is" behaviour and the player's own machine
  riding the body all come for free. A held body never wakes while carried
  (players) and wakes as soon as it's put down and at rest, or untied (NPCs).
- `LimpBody.carried_transform`: in front (0.65 m ahead, 1.0 m up, crossways)
  instead of over the shoulder, pulled back short of a wall (a ray on layer 1)
  so a body never sits in or past one; anyone waking in someone's arms is put
  down on the carrier's side first.
- `Hostages`: the drags go (`drags`, `get_drag`, `start_drag`, `stop_drag`,
  `_step_drags`, `dragger_of_player`). `follow_step` stays (the standing grab
  and hold-ups use it).
- `Restraints`: the grab and the hold go; `held_by` becomes a host-written
  mirror of which players are carried (synced, as before); the struggle bar
  goes (the wriggle is `Punches.wriggle`, widened to an untied carried player);
  `loosen` (synced, 0..1) is the self-untie.
- Callers that asked "dragging?" ask `LimpBodies.carrying(peer)` instead.

## Acceptance criteria

1. Hold T on each of: an out-cold guard, an out-cold civilian, a tied
   civilian, a tied guard, a knocked-out player, a tied player: each ends up
   carried by you (unit tests, one per kind).
2. The carried body sits in front of the carrier (its centre within 1 m
   ahead, between 0.6 and 1.4 m up; unit test), and the carrier can walk
   forward (no self-collision: the carried body's layer isn't in the player's
   mask; unit test).
3. No player grab: `Restraints.get_interaction` never offers "Grab"; E on a
   limp player offers "Tie up"; on a standing untied player, nothing.
4. A tied player can't wriggle (taps ignored); holding Jump 20 s unties them
   (unit test with the host step); then 8 taps drop and wake them.
5. A tied NPC thrown or put down gets up where it lands and is still tied; a
   tied NPC untied while carried is dropped.
6. Nothing drags any more: no `drags` left in scripts; dev runs and the
   tutorial that dragged now pick up (`--dev-stealth-run`, `--dev-tutorial-run`
   part 4, `--dev-grand-run`, `--dev-restraint-run`, `--dev-informant-run`
   print `done` as before).
7. Two real peers (session check): a client picks up the host's tied or
   knocked-out body and every peer sees it in front of the carrier
   (`--dev-restraint-run` prints the positions).
8. `tools/check.sh` prints `CHECK PASSED`.

Not covered by tests (for the human playtest): whether holding someone in
front blocks too much of the view, and whether 20 s of self-untie feels fair
for the saboteur hunt.
