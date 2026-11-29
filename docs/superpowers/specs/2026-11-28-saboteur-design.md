# The Saboteur: roles, grab & tie — design

> Date: 2026-11-28 · Status: draft for approval · Replaces the old Roulette rules in `docs/DESIGN.md` §4

## Intent

Heist Roulette's hook is **one traitor in the crew**. Every heist (with 3+ players), one player is secretly the **saboteur**. The crew is trying to pull off the heist. The saboteur is trying to make it fail by getting the **alarm tripped**, which starts the police clock, and then **running the clock down** until the police arrive.

The crew has no vote. They deal with suspects **physically**: two players grab and tie up whoever they think it is. A wrong guess costs time, which is exactly what the saboteur wants. A tied-up player can still talk someone into quietly untying them.

The fun is paranoia. Every alarm could be an accident or sabotage, every grab is an accusation, and every untie is either mercy or collusion.

## Where this fits

The owner's full vision has three projects. This doc covers only the first:

1. **Saboteur, grab & tie** (this doc). It works in today's bank.
2. **Van loadout / tools**: the crew arrives in a van carrying tools, and the level decides which tools are needed. Needs its own design.
3. **Multiple levels + hostages**: different targets change how the robbery is done, with civilians/hostages and a hostage area where tied players are taken. Needs its own design.

## Goals

- A **staging phase at the van** before every heist. The crew gathers, and the host starts the heist when everyone's ready.
- Exactly **one saboteur** per heist with 3+ players, chosen at random by the host when the heist starts (and again on each Play again).
- Every **crew** member also gets a secret personal **Loyal or Chaos objective** (the existing pool from #14), so honest players have their own reasons to act oddly.
- The saboteur's identity reaches **only the saboteur's machine** until the heist ends.
- Saboteur gets a short list of **suggested sabotage tasks** that tend to trip the alarm or waste time.
- **Grab, tie, untie, struggle** as physical, in-world interactions that any player can do to any other player.
- A **reveal** at the end that says who the saboteur was.
- Works the same in any level, so roles and restraints **do not live in the bank's script**.

## Non-goals (for this project)

- Van tools/loadout, new levels, NPC hostages, a hostage area (projects 2 and 3).
- Scoring or tracking the saboteur's tasks: they are suggestions only. The saboteur wins or loses on the clock.
- New crew objectives. This project reuses #14's Loyal/Chaos pool as it is, apart from the draw changes below.
- Voice/text chat. Players talk however they already do (Discord, proximity chat later).

## Anti-goals (failure even if it "works")

- **Anything that names who tripped the alarm.** The alarm message stays anonymous ("A camera spotted the crew!"). Naming the player would out the saboteur instantly.
- **The saboteur's role leaking**: synced to every peer, visible in a log, or given away by UI that only the saboteur gets *in the world* (for example, a prompt only they can use on an object).
- **One player alone can restrain someone.** Grabbing freezes the target only while held, and tying needs a *second* person.
- **A tied player stuck forever with no recourse.** One person can always untie them.
- **Stalling the game with UI.** Nothing pauses the heist; the clock never stops.

## Rules

### Session flow: staging at the van

- Hosting or joining puts you in **staging**. Everyone spawns by the van, and the heist is frozen:
  - Guards and cameras are idle: no patrols, no detection, no alarm.
  - There's no police timer.
  - Heist interactions (vault, panel, loot, van) are off.
  - Grab/tie are also off, so nobody gets tied up before the heist.
- The HUD shows "STAGING: N/4 crew at the van". The host sees **"Hold E on the van: Start heist"**, which only the host can use. Later, project 2's tool loadout happens here.
- Starting the heist (host only, at least 1 player):
  1. The host deals roles and objectives.
  2. Every player sees their **role card**.
  3. The state goes to `CASING`, and guards and cameras come alive.
- **Play again** at the end returns everyone to staging at the van, not straight into a new heist. Roles are dealt fresh on the next start.
- Players who join **during staging** are part of the next deal. Players who join **mid-heist** are crew with no objective. They spawn at the van.

### Roles and objectives

- When a heist starts with **3 or more** players, the host picks one at random as saboteur. With **2 players there is no saboteur**: a straight co-op heist for practice and testing. 1 player: solo heist, no saboteur.
- Every **non-saboteur** player gets one secret **Loyal or Chaos objective** from #14's pool. The draw changes:
  - The saboteur comes from the 3+ rule above instead of `SABOTEUR_CHANCE`.
  - The pool's `SABOTEUR` objectives are retired. The saboteur's goal is the clock, plus the task list.
  - The Loyal:Chaos 2:1 weighting and "no duplicates" stay.
- Every player gets a **role card** for about 5 seconds at the start. Everyone gets a card, so getting one gives nothing away. It's a short spin, then:
  - **Crew**: "You are CREW: pull off the heist, and watch your back." Plus their objective, in green (Loyal) or yellow (Chaos).
  - **Saboteur**: "You are the SABOTEUR: get the alarm tripped, then run out the clock." Shown in red.
- During the heist, a corner of the HUD shows your **objective** if you're crew, or your **task list** if you're the saboteur. Tab toggles it.
- If the **saboteur disconnects**, the heist continues with no saboteur, and the reveal says they left.

### Saboteur tasks (suggestions, bank level)

Shown as a short checklist. Nothing tracks them in this project. They are written so that each one is **deniable**: a crew member could plausibly do the same thing by accident.

1. Get the alarm tripped: be seen by a guard or a camera.
2. Turn the security cameras back **on** after someone disables them. This needs the panel to work both ways; see *Changes to existing systems*.
3. Get an innocent crew member tied up.
4. After the alarm: slow the crew down. Drop loot, lead guards toward teammates, untie the wrong people.
5. Make the crew wait at the van (be the last one there).

### Grab, hold, tie, untie, struggle

All are hold-E interactions on another player, using the existing prompt and progress bar. The host runs them and re-checks every request.

| Action | Who / on whom | How | Effect |
|---|---|---|---|
| **Grab** | Anyone → a free, standing player who isn't grabbed, tied or caught by a guard | Hold E for 0.5 s within 2 m | Target is **held**: can't move, sprint, jump or use things. Lasts while the grabber keeps holding E and stays within 2.5 m. |
| **Tie** | A *second* player → a player who is held by someone else | Hold E for 4 s | Target is **tied**. The grab ends. |
| **Untie** | Anyone (one person) → a tied player | Hold E for 5 s | Target is free. |
| **Struggle** | The held player | Tap Space repeatedly | Fills a struggle bar, about 12 taps. Full = break free. The bar only fills while **no tie is in progress**, so a two-person team beats a struggle. |

- The grabber can't use anything else while holding someone. If they release E or walk away, the target is free.
- Struggle progress decays slowly when not tapping, and resets when the grab ends.
- After breaking free or being untied, a player can't be grabbed again for 3 s, so they can't be chain-grabbed.
- A **tied** player can't move or use things, and **can't be grabbed**. They can still look around (mouse look), so they can watch and talk.
- Guards **don't chase or catch held or tied players**. Guards and cameras **can still see them**, though, and spot them as usual: getting yourself grabbed or tied in front of a camera is a deniable way to trip the alarm. *(Builder's call.)* `guard.gd` and `security_camera.gd` therefore need two lists: "visible to the alarm" (every non-guard-caught player) and "can be chased/caught" (players who aren't held, tied or caught).
- For the **end conditions**, only **tied** and **guard-caught** players count as *not free*. A merely *held* player still counts as free. Otherwise the saboteur could end the heist instantly with a single grab. *(Builder's call.)*
- Being **caught by a guard** stays a separate state with its existing rule: one teammate frees them with a 3 s hold. Tied and guard-caught never apply at the same time. You can't grab a guard-caught player, and a guard can't catch a held or tied player.
- Name tags over tied players read **TIED**; over guard-caught players they still read **CAUGHT**.

### The clock and the end of the heist

- The police timer still starts **only when the alarm trips** (today's 90 s). There is no other heist timer.
- **The van can only leave after at least one bag is secured.** Otherwise the saboteur could hold E on the van in the first second and end the heist. Before that, the van prompt reads "Secure some loot first".
- Win and lose with a saboteur:
  - **Crew wins**: the van leaves with **at least one free non-saboteur** player in the green zone. The saboteur escaping with them doesn't change that.
  - **Saboteur wins**: the police timer runs out, **or** every non-saboteur player is tied or caught at the same time.
  - The van leaving with only the saboteur in it counts as a saboteur win ("The van left without the crew").
- Without a saboteur (1–2 players): grab/tie/untie/struggle, the panel toggle, "van needs ≥1 secured bag" and the TIED status **all still apply**. Only the role pick, role card, tasks and saboteur win conditions are skipped. That way every new rule is general and 2-player tests cover it. *(Builder's call.)*

### The reveal

- At the end, the host sends everyone the reveal in one RPC:
  - who the saboteur was, or "none";
  - every crew member's objective, and whether they completed it;
  - who won.
- The results screen shows:
  - **who won: CREW or SABOTEUR**;
  - each player's outcome (escaped/caught/tied/left behind; "tied" is new);
  - their objective with ✓/✗;
  - **"The saboteur was: Crew 790"** in red, or "There was no saboteur this time."
- Tracking whether objectives were completed is #11's job. If #11 hasn't landed yet, the reveal shows the objective text without ✓/✗.

## Approaches considered

| | Approach | Trade-off | Decision |
|---|---|---|---|
| **A** | **Separate `Roles` and `Restraints` systems as nodes in `main.tscn`, outside any level.** Levels tell them about the alarm and the end of the heist. | A little wiring between systems, but roles and tying work in every level, and new code lives in new files, which follows CLAUDE.md's collision rules. | **Chosen by the owner.** |
| B | Add everything to the bank's `heist.gd`. | Fastest, but `heist.gd` is the biggest file, every future level would need a copy, and it collides with everyone's work. | Rejected. |
| C | Keep held/tied state on each Player node. | Each player's own machine owns its Player node, so host-controlled state there needs a second synchronizer per player. A tied player's machine must never be the one deciding they're tied. More complexity for no gain over A. | Rejected. |

## How it's built (decided parts)

### New files

- `scripts/gameplay/roles.gd` + a `Roles` node in `main.tscn`:
  - Picks the saboteur on the host and draws crew objectives through `Objectives.draw()`.
  - Sends each peer **only its own role** by `rpc_id`: crew + objective id, or saboteur + task ids.
  - Keeps the saboteur id and everyone's objectives **only on the host** until the end, then broadcasts the reveal.
  - The pick lives in `Objectives.draw()`, which is pure and unit-tested.
- Staging phase: a new `STAGING` value at the front of `heist.gd`'s `State` enum, the start of every session and every Play again.
  - Guards (`guard.gd`) and cameras (`security_camera.gd`) already do nothing unless `is_active()`, which only counts `CASING`/`ALARM`.
  - The host's "Start heist" is a van interaction that's only offered to peer 1 during `STAGING`.
  - `heist.gd` emits `heist_started`, and Roles deals on that signal.
- `scripts/gameplay/restraints.gd` + a `Restraints` node in `main.tscn`: host-authoritative held/tied state for every player, synced to everyone (held/tied **is** public; only the role is secret). Runs grab/tie/untie/struggle rules and timers. Rule checks (who can do what to whom) are pure functions with GUT tests.
- `scripts/gameplay/sabotage_tasks.gd`: the task text per level (bank list above), keyed by level id. Pure data.
- `scenes/ui/role_card.tscn` + `scripts/ui/role_card.gd`: the start-of-heist card with a short spin (what #10 called the spin screen). `scripts/ui/hud.gd` gets `set_secret(lines, color)` for the objective or task corner.

### Interaction routing

Today `player.gd` asks `heist.get_interaction(target, peer)` and sends `heist.request_interact`. With two systems handling interactions, this becomes a small **provider** pattern: any node in group `interaction_providers` implements `get_interaction(target, peer) -> Dictionary` and a host-side `request_interact(target)` RPC. `player.gd` asks providers in order (Restraints first, then the level) and uses the first non-empty answer, remembering which provider to send the request to. The level (`heist.gd`) joins the group. No behaviour change for existing interactions.

Holding a grab is a continuous hold, not a one-shot request, so grab uses `request_grab_start(target)` / `request_grab_end()` RPCs from the grabber's machine. The host also ends a grab itself if the grabber moves out of range or disconnects.

### Hooks into existing systems (minimal)

- `heist.gd`:
  - Emits `alarm_raised` and `heist_ended(outcome)` signals.
  - Asks Restraints whether a player is free (`get_free_players` excludes held and tied players).
  - Checks the "≥1 bag secured" rule for the van.
  - Asks Roles for the saboteur when deciding the winner. Host-only: `Roles.is_saboteur(id)` exists only on the host.
  - The panel interaction becomes a toggle (disable/enable cameras).
- `player.gd`:
  - Movement and interaction are blocked while held or tied.
  - Space taps are sent as struggle input while held.
  - Uses the provider routing.
  - The name tag shows TIED.
- `guard.gd` / `security_camera.gd`: spot from a "visible" list (everyone not guard-caught); chase/catch from a "catchable" list (not held, tied or caught). `heist.gd` provides both.
- `game.gd`: forwards the role card, tasks and reveal to the UI. Kept to a few lines, as CLAUDE.md asks.
- `results_screen.gd`: the reveal line, the winner, and the "tied" status.

### Secrecy rules

- The role is **never** put in a `MultiplayerSynchronizer`, a synced variable, a group name, a node name, or a `print` on a client.
- The host may log the saboteur id **only** with `--log` (dev).
- The reveal is a single RPC at the end.

### Testing

- GUT:
  - Saboteur pick: exactly one for 3–4 players, none for 1–2, deterministic for a seed.
  - Restraint rule table: every action × state combination allowed or refused correctly, including the "second person" rule for tying.
  - Win/lose decision with and without a saboteur.
- Dev flags, added to `Network.parse_dev_args()` with tests, per CLAUDE.md:
  - `--saboteur=PEER|none` forces the pick for testing.
  - `--dev-restraint-run` (host) scripts a grab → tie → untie → struggle sequence with bot clients and prints the states.
- Smoke test still passes. `--shot` screenshots of the role card, a TIED name tag, and the reveal go in the PRs.

## Changes to existing systems and issues

- `docs/DESIGN.md` §3–4 is rewritten to these rules:
  - The loop: staging at the van → role card → heist → reveal.
  - The saboteur replaces the "0–1 saboteur objective".
  - The "Accuse vote" goes.
- **#14 `objectives.gd` (merged)**: kept for crew objectives.
  - `draw()` changes to exactly one saboteur with 3+ players and none with 1–2. `SABOTEUR_CHANCE` goes.
  - The `SABOTEUR` objectives go. The saboteur gets no pool objective.
  - Its tests are updated.
  - `alarm_raiser` ("be the one who sets off the alarm") stays. A crew member with that Chaos objective tripping the alarm is great cover for the real saboteur. It's only revealed at the end.
- **#12 Accuse vote**: superseded by grab & tie. Close, pointing to the new issues.
- **#10 Spin screen**: reshaped into the role card (spin → crew + objective, or saboteur).
- **#11 Objective tracking**: still needed for crew objectives. Unchanged except that there are no saboteur objectives to track.
- **#13 Reveal**: reshaped to reveal the saboteur, who won, and each crew objective ✓/✗.
- **#8 Van leave-timer after the vault opens**: conflicts with "the clock starts when the alarm trips". Recommend closing.
- #6 (throw bags) and #7 (take a carried bag): unaffected, and they fit the saboteur well (stealing or throwing loot is deniable sabotage).

## Left to the builder

- Exact UI layout of the role card, task list and struggle bar (follow `scripts/ui/*.gd` style).
- Tuning numbers above (grab range, tie/untie/struggle times, cooldown). Keep them as named constants in `restraints.gd`, and record final values in `docs/DESIGN.md`.
- How a held player's camera behaves (free look is fine).
- Issue breakdown and order. Suggested: staging phase → objectives draw change + roles core → restraints core → routing + player hooks → role card/HUD corner → end conditions + reveal.
