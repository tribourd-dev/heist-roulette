# Tutorial heist — design

> Date: 2026-11-29 · Status: approved by the owner (2026-11-29) · Issue: #95 · Milestone: M11 Beta & polish

## Intent

A new player should learn Heist Roulette in about ten minutes without a friend explaining it: how to move and use tools, grab and tie people, carry loot to the van, what the saboteur is and how the reveal works. The tutorial is a **short guided heist in a practice warehouse**, playable **solo with bot crewmates** or **with friends**, and it teaches the saboteur by letting you **play both sides**.

## Decisions (made by the owner in conversation)

- **Place: a small practice warehouse**, a crew training ground with a mock vault and cardboard cut-out guards. It doesn't spoil the bank.
- **Saboteur: play both sides.** Part 1 you're crew (and a bot crewmate is the secret saboteur); part 2 you're the saboteur and the bots are crew.
- **When: prompt on first launch** ("Play the training heist?"), skippable, with a **Tutorial** button in the main menu after that. Completion is saved.

## Goals

- Teach, by doing: move/look/sprint/jump, hold E to use, tools from the van, loot (pick up, carry, throw, hand over, secure in the van), grab/tie/untie, cameras and guards' tells, the alarm and police timer, objectives (loyal and chaos), the saboteur's tasks, and the reveal.
- Solo works fully offline with bots; co-op works for 2–4 players.
- Skippable at any time; completion saved in the profile; replayable from the menu.
- Uses the same systems as real heists (the Level framework from #53, tools, Heist rules), so it can't drift out of date.

## Non-goals

- Teaching every tool or target. The tutorial covers the core set; advanced tools get a one-line hint the first time they show up in a real heist (follow-up).
- Smart bots that play real heists. Tutorial bots are scripted.
- Rewards beyond a small one-off (a "Graduate" mask and XP, see Progress).

## Anti-goals (failure even if it "works")

- **Walls of text.** Each step is one short line ("Hold E on the door to pick the lock") plus the action itself; no slideshow.
- **A tutorial that can soft-lock.** Every step has a way forward: retries are instant, and a stuck step offers "Skip this step" after 60 s.
- **Bots that cheat the rules.** Bots use the same host requests as players, so what they do is what you can do.
- **Teaching that the saboteur is always a bot / always obvious.** The tutorial's saboteur is subtle enough that part 1's reveal is a small surprise, and part 2 shows how a careful saboteur stays hidden.

## Approaches considered

| | Approach | Trade-off | Decision |
|---|---|---|---|
| **A** | New practice warehouse level + a `Tutorial` step script on the host + scripted bot crew | A new small level, but self-contained, funny, and doesn't spoil the bank | **Chosen** |
| B | Scripted run of the real bank | No new level, but it spoils the bank and is long | Rejected |
| C | Cards only for the saboteur part | Cheapest, but players learn the best part of the game by reading | Rejected (owner: play both sides) |

## Design

### The warehouse

A new target in `scripts/levels/levels.gd`: id `training`, **not offered in the normal target picker**. A small warehouse with:

- A van bay (the van, tools on the van as usual).
- A **training course** in a loop: a locked office door (lockpicks), a mock security panel (laptop disables "cameras"), one real camera on a pole, a cardboard guard on a rail that patrols, a mock vault (drill), a cage gate (bolt cutters), a pallet of loot bags, and a "civilian" mannequin to grab and tie.
- Comic training-ground props per the art direction (#65): spray-painted arrows, a whiteboard with a hand-drawn plan, a coach's whistle sound when a step completes.

### Tutorial steps

A `Tutorial` node (host-side, like other heist rules) owns the step list and checks progress through the same `heist_event`s and synced state real heists use. Each step has: `id`, `prompt` (one line), `done_when` (an event or a state check), an optional `bot_action`, and an optional hint after 20 s.

**Part 1: you're crew** (a bot is secretly the saboteur)

1. Move, look, sprint, jump to the van.
2. Take the lockpicks from the van; pick the office door.
3. Use the laptop on the panel to turn off the camera. *Bot "Rook" turns it back on a bit later, while you're busy (the saboteur's move).*
4. Drill the mock vault; wait for the drill (guard tell: the cardboard guard goes "Hm?" if you're seen, and the step shows how to wait it out).
5. Carry a bag to the van; throw a bag to a bot; take a bag from a bot (hold T); secure bags.
6. Grab and tie the mannequin; untie a bot that "got tied" (by the saboteur bot, off-screen).
7. Your objective appears in the secret corner (a loyal one: "Secure 3 bags"); finish it.
8. The alarm trips (the camera "sees" someone because it was turned back on). Learn the police timer; escape in the van.
9. **Reveal**: the results screen shows Rook was the saboteur, what they did, and that the crew still won. One line: "Anyone can be the saboteur. Watch who's alone."

**Part 2: you're the saboteur** (bots are crew)

1. The role card lands on SABOTEUR; the secret corner shows your sabotage tasks.
2. Do one task without being seen (e.g. turn the camera back on while the bots are drilling).
3. Learn the win condition: get the alarm tripped, then run out the clock; or make the crew fail.
4. A bot gets suspicious if you're seen doing it ("Did you just turn that on?" caption), teaching that being seen matters.
5. Reveal: saboteur wins (or crew wins if you got caught out), with a closing line: "Now try it with friends."

Part 2 can be skipped on its own ("You've seen enough? Skip to the end").

**Update 2026-11-30 (tutorial-casing): part 1 matches the first real heist.** Real heists start unmasked and are guard-driven, so part 1 now does too (`tutorial.gd` PART1, 14 steps):

1. `start`: hold E on the van (the movement keys are in this prompt; the old "walk to the van" step is gone: you spawn facing it).
2. `case`: you start **unmasked**. Wander into the warehouse's new yellow **STAFF ONLY** bay (x 3..12, z -7..-2, the guard's beat and the pole camera's view). Done when a guard's or camera's meter reaches `CASE_NOTICED` (0.25) on you there. The HUD shows `STAFF ONLY — you're trespassing` (new banner headline, real heists too), the detection arc and the "?".
3. `mask`: get out of sight and hold the mask key. Masking up in view still counts but gets a "Bold." line; masking before the casing step skips it.
4. `lockpicks`, 5. `camera` as before (anyone still unmasked is masked on entering `lockpicks`, so a skip can't strand you).
6. `sightline`: the camera's off; let the guard see you, his "?" fills and he **warns**; get out of his sight. Done when he warned this step and every guard has calmed (no warning, suspicion < 0.5), with no alarm (an alarm, even called off, resets the step). Replaces the old one-off "?" tip.
7. `vault`, 8. `bag`: the prompt now teaches the **score line**: the practice warehouse shows `Secured: $0 / $2,500` in parts 1-2 (`heist.practice_score_line`), so a getaway short of it reads as short there too.
9. `take`, 10. `tie` as before.
11. `body`: Mouse "tidies up" by propping the tied mannequin at `BODY_SPOT` (-4, -5): in front of the guard's beat, out of the pole camera's 13 m range (Rook has switched it back on). Drag it (T) out of sight before his body warning fills. Done when a player dragged it, no guard could see it from anywhere on his rail (range and walls), and every guard has calmed.
12. `untie`, 13. `alarm`, 14. `reveal_1` as before.

Part 1 starts with the tapes already taken (the tapes stay Advanced training's lesson). Part 2 starts masked.

**Advanced training offered at the end.** When part 2 finishes, the prompt (or the results panel, when it's up: the tutorial now writes its words on the panel instead of under it) offers Advanced training: the results panel's **Advanced training** button or the skip key starts part 3 in the same session; the bots clock off.

Time budget (from the rules' own timings, not a stopwatch on a human): case about 10-15 s, mask 5 s, sightline 12-15 s (4 s to his warning on the rail, then about 2 s to calm), body 15-20 s; minus the walk-to-van step. About +45 s on part 1.

### Bots (solo)

- **Three tutorial bots** (owner's decision: a full four-player feel) with names ("Rook", "Ace", "Mouse") and normal crew looks (random novelty masks).
- Bots are real players on the host: the host spawns player bodies for them with **local fake peer ids** that the session treats as bots (no network peer), so all existing rules (tied, cuffed, carrying, escaped, roles, reveal) apply unchanged.
- Each bot follows a **scripted plan per step**: waypoints plus actions through the same host request functions players use (`request_interact`, `request_take_target`, grab/tie). No pathfinding beyond simple waypoints in the warehouse.
- Bots don't talk; their few lines are captions ("Rook: Got it!").

### Co-op

- With friends, the host starts the tutorial from the menu; **no bots**. Part 1 deals roles as normal (the roulette may or may not make someone the saboteur, so the step text explains both cases). Part 2 forces the saboteur onto a different player than part 1 (or the host, with 2 players), using the existing `--saboteur`-style override internally.
- Steps complete when **any** player does them; prompts show for everyone.
- A friend joining mid-tutorial spectates, like any heist (#60).

### Flow and saving

- First launch: after the main menu loads, a dialog asks "Play the training heist? (about 10 minutes)" with **Play** and **Not now**. It asks once (`profile.tutorial_prompted = true`).
- The main menu gets a **Tutorial** button (solo; the host's lobby has a "Training heist" choice for co-op).
- **Skip**: the pause menu has "Skip tutorial", which ends it and returns to the menu.
- **Completion**: finishing part 1 sets `profile.tutorial_done = 1`; finishing part 2 sets `2`. Completion grants a one-off **"Graduate" mask** unlock and a little XP (via the progression system, #79), only the first time.

### Progress (#79)

- One-off rewards only; replaying gives nothing more, so the tutorial can't be farmed.

### Telemetry (#91)

- With the stats consent on, the tutorial records which step was reached and whether it was skipped (anonymous), to find steps where players get stuck.

## Open questions

1. Should players be nudged into the tutorial before **hosting** online the first time ("Your friends will expect you to know the basics"), or is the first-launch prompt enough?

## Testing

- Unit tests: the step list (every step has a prompt and a completion check), the step machine (advances on the right events, offers skip after 60 s), profile flags and one-off rewards, bot fake peer ids never treated as network peers.
- A headless scripted run, like `--dev-tools-run`: `--dev-tutorial-run` drives both parts start to finish with bots and prints each step, added to `tools/check.sh` if it stays under ~30 s.
- A playtest with someone who has never played, timing each step.
