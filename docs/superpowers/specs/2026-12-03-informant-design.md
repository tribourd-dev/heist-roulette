# The Informant: the saboteur has to earn the win (design)

> Date: 2026-12-03 · Status: draft for approval · Changes `docs/DESIGN.md` §4 (the saboteur's goal, levers and win/lose) and the original rules in `2026-11-28-saboteur-design.md`. Build plan: [`../plans/2026-12-03-informant.md`](../plans/2026-12-03-informant.md).

## Why

The main threat in Heist Roulette should be the saboteur. Today it isn't:

- `Heist.decide_winner()` (`heist.gd`) gives the saboteur the win whenever the crew doesn't escape with the score, **for any reason**. A camera, a nervous civilian, SWAT or a short getaway all count as the saboteur's win.
- Getting caught is easy. A naive solo bot wins the bank 0 times in 35 (K25), and a full crew trips alarms on its own all the time.
- The saboteur's tasks (`sabotage_tasks.gd`) are only suggestions, nothing tracks them, and both levers (`saboteur_levers.gd`) open only *after* the alarm.

So the best saboteur play is often to do nothing and let the bank win for you. That makes the role passive, the deduction thin ("who did nothing?") and the reveal flat.

## Intent

The saboteur is an **informant**. They're working for the cops, and their deal needs the crew **caught red-handed with the loot**. To win, they must:

1. **gather evidence** (two tracked missions, done with normal heist actions, so a loyal crew member could plausibly be doing the same), then
2. **make outside contact**: a call from a pay phone that starts a **discreet police response** (a sting: no alarm, no banner), and
3. **be in the van** when it leaves, with the sting in place.

A crew that blows the heist on its own is **not** the saboteur's win: the bank wins. Now the saboteur wants the heist to go *well* until the very end. They carry bags, keep things quiet and blend in as a good heister, which is the paranoia this game is about.

## Pillars this serves

- **Fun first / the traitor is the main threat:** the saboteur has an active job, a plan and a climax (the call), and the crew has something to watch for.
- **Comedic caper, fictional abstractions:** the "evidence" is cartoon (a tracker in a bag, a florist van with a periscope), not real investigative procedure.
- **Deniability:** every mission and the repair can be done by an honest crew member for an honest reason.

## Anti-goals

- **A hard counter that shuts the saboteur out for good.** Every way of stopping the call can be undone or got around, at a cost. (Cutting a phone line can always be repaired: see "Phone lines".)
- **Anything that names the informant.** The call, the repair and the missions are never announced by name. The only tells are in the world: a warm receiver, a spliced cord, a florist van down the street, someone who wasn't where they said.
- **Leaking the role** through synced state, a node name, a client log or an in-world prompt only the saboteur gets. Mission progress travels by `rpc_id` to the saboteur only, like the role card.
- **A saboteur win the crew couldn't have seen coming.** The sting always has a visible tell outside before it is in place.

## Rules

### Win and lose (replaces DESIGN.md §4 "Win/lose")

Checked in this order when the van leaves or the heist ends:

| Situation | Result |
|---|---|
| The van leaves, **the sting is in place** (see "The sting"), and the informant is **aboard and free** | **Saboteur wins** ("Pulled over three blocks from the bank"), haul or no haul |
| The van leaves with a free non-saboteur aboard, the haul counts, and no sting is in place (never called, not set up yet, or the informant was left behind) | **Crew wins** |
| The van leaves short of the score | **Nobody wins** (a short getaway): escapers get the short-share cut, nobody gets win XP, the saboteur gets loss pay |
| SWAT seals the building, or the whole crew is tied or caught | **The bank wins**: nobody wins, the saboteur gets loss pay |
| No saboteur this heist | As today (crew win or fail) |

- "Aboard and free" means in the green zone, not tied, not held, not caught, the same test that fills `escaped_ids`.
- **Leaving the informant behind beats the sting.** The sting needs the wire in the van. If the crew ties up the right person and drives off, the crew wins even with the sting in place. If they tie up the wrong person, the informant rides along and the sting lands. This is the crew's accusation, made with the existing grab and tie, no voting screen. (The Lineup, #376, still runs after the heist, as today.)
- The departure rule ("half the free players aboard", and "a short getaway needs everyone aboard") stays as it is. A tied informant doesn't count as free, so the crew can leave without them.

### Evidence missions

- At the deal, the host gives the saboteur **2 missions** from the pool below, seeded like the rest of the deal, never two of the same kind. They show in the secret corner with ✓ as each one is done.
- Each mission completes on a host-side `heist_event`, re-checked by the host (who, where, what). Nothing is announced.
- Missions can be done **in any order and at any time from CASING on**, including after an alarm.
- Starter pool (generic, works on every target; per-level flavour can follow later):

| ID | Mission | Completes when | Deniable because |
|---|---|---|---|
| `tag_bag` | Slip a tracker into a loot bag, and get that bag secured | Hold T on a loot bag (2 s, like the confetti rig) **and** that bag is later secured in the van by anyone | Crew carry and secure bags all heist; T is only offered to the saboteur, nobody sees a prompt |
| `witness_job` | Be there when the job is done | Within 6 m, with line of sight, when the job's target opens (vault, safe, truck…: the `*_opened`/`*_cracked` events) | Half the crew stands around the vault anyway |
| `hands_on` | Get your prints on the tools | Personally use 2 different van tools on their obstacles (a `tool_*` use) | Someone has to use the tools |
| `face_time` | Be close to every crew member during casing | Within 4 m of each other player for 3 s total each, while the heist is in CASING | Casing is walking about together |
| `insider` | Take care of a member of staff | Personally hold up, grab or tie one member of staff (teller, manager, keyholder: `held_up`/`teller_grabbed`/`keyholder_*`) | It's a normal heist move |

Balance target (to tune): an engaged saboteur finishes both in **4 to 8 minutes** of a normal bank heist. The bot measures this with the dev run; human playtests judge whether it feels fair.

### The call

- Once both missions are done, a **working pay phone** offers the saboteur "Call your contact" (hold E, **4 s**). Before that, the saboteur gets the crew's normal phone prompts, so a prompt never gives anyone away.
- The call is **quiet but not silent**: anyone within 6 m hears the coin drop and dial (a sound, no text). The receiver stays warm for **30 s** (the existing `phone_warm()` label, "(the receiver's still warm)").
- One call is enough. A call can't be made during STAGING.
- A guard who sees a masked player on the phone treats it like any other suspicious act (no special rule).

### The sting

- The call starts a host-side clock, `STING_SETUP` (**75 s**, to tune). Nothing on the HUD.
- **The tell:** at **25 s** an unmarked florist van ("Petal Pushers", a periscope poking out of the roof) parks in sight of the getaway van, and stays there. Anyone near the van can see it. It's the crew's warning: someone made a call, and you have about 50 s.
- At `STING_SETUP` the sting is **in place**. From then on, the van leaving with the informant aboard is the saboteur's win.
- The alarm doesn't cancel the sting. A crew that gets loud still has to deal with the informant.

### Phone lines (cut and repair)

The saboteur's win depends on the call, so **no cut is permanent**. Cutting a line stays a strong crew move (it also stops civilians calling the police), but it now costs the informant time, not their whole game.

| Phone state | Got by | Repair |
|---|---|---|
| Working | (start) | — |
| **Cut** (quiet) | Bolt cutters, 1 s (as today) | **Splice it**: anyone, hold E **5 s**, no tool, quiet |
| **Ripped out** (loud) | No tool, 2.5 s, guards within 8 m hear (as today) | **Rewire it**: anyone, hold E **10 s**, no tool, makes a small noise (3 m) at the end |

- A repaired phone **works again for everyone**: civilians can use it to call the police. So repairing is a risk for the informant too, since an alarm makes everything harder.
- A repaired phone **looks repaired**: its label reads "PAY PHONE (spliced)" or "PAY PHONE (taped together)" for the rest of the heist, and a bit of tape shows on the cord. That's a clue (someone wanted that phone), not proof. An honest player has reasons too: see the Chaos objective below.
- Lines can be cut and repaired any number of times. A crew that keeps watching one phone can keep it dead, but someone has to stay there to do it.
- **A new Chaos objective**, `call_home` ("Call your mum from a pay phone: you promised"): hold E on a working pay phone for 3 s. It gives honest players a reason to repair lines and be seen on phones. It's in the normal Chaos pool and uses the same prompt wording as the informant's call ("Make a call").
- Every target has at least one pay phone today (`level.gd` and each level). The acceptance check below makes sure none can end up out of reach.

### What happens to today's levers

- **Call in a tip (alarm lever): retired.** Shortening the police timer only helps the bank, and the bank's win is no longer the saboteur's. `tip_off` events and the "tip came in" banner go.
- **Stall the van: kept, moved.** It's available once the call has been made (not on the alarm), still once a heist, still announced ("THE VAN STALLED!"). It's the informant's way to hold the van back until the sting is in place, and using it proves there's a call out.
- **Slapstick sabotage** (#341, lemon swap and confetti rig): kept as they are. They're fun and they slow the crew without wrecking the heist.
- **Sabotage task suggestions** (`sabotage_tasks.gd`): rewritten for the new goal: blend in, finish your missions, get to a phone, be on the van. Lines that only help the bank (trip the alarm, untie hostages to give the police time) go.

### UI

- **Role card / secret corner** (saboteur): "INFORMANT — only you can see this", the win line ("Get the evidence, call it in, and be on the van when it leaves."), the 2 missions with ✓, then "Call your contact from a pay phone" once both are done, then "The sting is in place" once it is.
- **Results / reveal:** the saboteur's line becomes "X was the informant". New result lines: "Pulled over three blocks from the bank: the informant wins", "The informant was left behind: the crew wins", "The bank wins". The blooper reel gets the call ("X called the florist").
- New text goes through `tr()` / `I18n`, then `python3 tools/i18n/extract.py`.

### Assets (record in `docs/ASSET_MANIFEST.md`, don't generate)

- The florist van (placeholder: a recoloured `DispatchVan` box with a periscope cylinder and a sign).
- Tape on a spliced cord (placeholder: a small coloured box on the cord mesh).
- Sounds: coin drop + dial (the call), a splice twist, a rewire clunk. Placeholders or silence until made.

## Measurable acceptance criteria

Automated (unit tests and a dev run, `tools/check.sh` → `CHECK PASSED`):

1. `decide_winner` returns the result in the table above for every row, with and without a sting, with the informant aboard, tied or left behind (`test_informant_rules.gd`).
2. The crew failing on its own (SWAT seals, all caught, short getaway) **never** returns `"saboteur"`.
3. Missions: each pool mission completes on its event and not on a near miss (wrong peer, out of range, out of sight, wrong state). Progress reaches the saboteur's peer only, never a synced var (a test like the existing role-secrecy ones).
4. The call is offered only to the saboteur, only with both missions done, only on a working phone. The crew sees "Make a call" only with `call_home` and its normal prompts otherwise.
5. Cut → splice and rip → rewire restore `works()`, a repaired phone takes civilian calls again, and the label shows the repair. Repeated cut/repair cycles work.
6. The sting: no florist van before 25 s, the van at 25 s on every peer, in place at 75 s, and none of it before the call.
7. A dev run, `--dev-informant-run` (host + 2 bots, bank, seed 0), plays: missions → cut a line → splice → call → stall → van leaves → `[informant-run] winner=saboteur`; then a restart where the crew ties the informant and leaves → `winner=crew`; then one where the alarm leads to SWAT → `winner=none`. Ends `[informant-run] done: 3/3`. Works on a joined client too (the florist van and the repaired label seen on the client).
8. Every real target: every pay phone can be reached by a player capsule from the street once the heist runs (the dev route check, or a new `[phone] <level> reachable` line).
9. The tutorial's part 2 teaches the new loop (missions, the phone, the van) and still passes `--dev-tutorial-run`.

For humans (playtest items: label them for humans, don't simulate or tick them):

- Does the informant feel like the main threat? Do crews talk about phones, the florist van and who's been where?
- Saboteur win rate in 4-player bank games, target **35–50 %**.
- Is 4–8 minutes for the missions right? Is the 25 s/75 s sting window fair to both sides?
- Do crews actually leave someone behind, and how often do they get it wrong?

## Open questions

- **The practice warehouse** (`training`) has no assault, and there "the police arriving" still wins it for the saboteur. Keep that for the tutorial's part 1, or move part 1 to the new loop too? (Proposed: move both parts; one rule set to learn.)
- **Duo games** (50 % no saboteur): 2 missions might be too much with only one other player to watch. Maybe 1 mission in a duo.
- **The Grand Bank** is much bigger: the phones may be far from the missions. Check the timing with `--dev-grand-run` before tuning.
- **Payouts:** a saboteur win stays at $6k. Should the bank's win pay the saboteur less than today's $1.5k loss pay, so "nobody wins" really feels like a loss to them?
