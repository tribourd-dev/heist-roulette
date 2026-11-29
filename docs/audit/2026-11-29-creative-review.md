# Creative review (Phase 7, 2026-11-29)

> A senior-creative-director pass over the game as it is after Phases 2–6, with evidence from the input-driven scenarios (`docs/qa/phase3-capabilities.md`), the playtest report and the code. Automation can establish function, not fun: every "feels" claim here is a hypothesis for the human playtest at the end.

## The loop, by timescale

| Every… | What the player does | Verdict | Evidence |
|---|---|---|---|
| **5 s** | Walk, crouch, look, read a "?" or a temperament, hold E | **Good, now with feel.** The bob, landing dip, sprint FOV and forgiving jumps (Phase 5) give it texture. Lockpick pins and drill jams (#228) put a skill beat inside a hold. | `movement` scenario; #228 |
| **30 s** | Solve one obstacle, or recover from being noticed | **Good.** Guards now search and call each other (#224), and nervous or nosy civilians (Phase 6) change who to deal with first. | `bank_stealth`, `crowd_read` |
| **5 min** | A heist ends: escape or bust | **Loud half fixed for solo, climax missing.** A loud escape works now (K10: 4/4, was 0/4). The timer still ends in a results screen until the approved police assault (#226, owner-approved spec) lands. | `jewelry_heist` ×4 |
| **Between heists** | Reveal, payout, rank, cosmetics, next target | **Better.** Perks (#231) give rank and cash a use that changes play. The job (#227, approved spec) will change what each heist asks. | `test_perks.gd` |
| **Across sessions** | Rank to 50, unlocks | **Thin.** There are 5 perks, and cosmetics are programmer art. There are no achievements players see in game, no challenges, no crew reputation. | `unlocks.gd`, `achievements.gd` |

**Boring or confusing moments found by the bot:**
1. **Bank solo stealth.** The hall guard's loop covers the whole hall, so sneaking a drawer out solo was never achieved without a takedown. This may be right for 4 players and wrong for 1.
2. **The first seconds of a heist.** The role card, banner and prompts compete. Partly fixed in #225.
3. **A failed heist pays "Job done +$500".** It reads oddly.

## The pillars against the mechanics

| Pillar | Strongest | Weakest |
|---|---|---|
| Trust no one | Secret objectives, deniable sabotage, public perks (no hidden edge) | No in-heist way to accuse or vote; suspicion lives only in voice chat |
| Plan, then improvise | Casing now reads people (temperaments); hires; surprises | The plan has no artefact: nothing to mark on the map or ping |
| Readable systems | Guards' "?", arcs (#225), civilians' "!", the temperament read | Bold civilians have no visible tell (Phase 6 review); the overlay is dev-only |
| Caper | Barks, slapstick escapes; props and swinging doors (#229) | Few physical gags; no ragdolls; capsules |

## Signature mechanics

1. **The saboteur reveal.** It already exists and is unique among heist games. Protect it: every new mechanic must give the crew evidence or the saboteur cover, never both nothing.
2. **Casing unmasked → reading the crowd** (new in Phase 6). Look at people, learn who's dangerous, then decide whom to handle first. It turns the most passive beat into planning, and it's original.

## Ranked creative improvements

Ranked by player benefit × exposure ÷ effort; the owner column says who has it.

| # | Improvement | Why | Effort | Owner / status |
|---|---|---|---|---|
| 1 | **The police assault** (#226) | Turns the loud anticlimax into the game's climax | L | Approved spec (#242); build to follow |
| 2 | **The job** (#227) | A different reason to be in each room each night | M | Approved spec (#242) |
| 3 | **Ping or mark** (look plus a key: "guard here", "loot here") | The plan gets an artefact; it helps every team size, and the saboteur can mis-ping | S | Open: propose as an issue |
| 4 | **Temperament tells** (posture, bark, idle fidget per type) | Makes Phase 6 readable without the prompt | S | Open |
| 5 | **Solo tuning:** fewer or slower guard loops when 1 player | The bank is unwinnable quietly solo; most first sessions are solo | S | Open: needs a human solo playtest first |
| 6 | **Accuse at the van** (a vote before leaving; the majority leaves the accused behind) | Puts pillar 1 into the mechanics, not just voice | M | Open: needs a design spec and owner approval (major creative change) |
| 7 | **Challenges and visible achievements** ("escape with 3 hostages", "no alarm on Hard") | Long-term goals beyond rank | M | Open |
| 8 | **Results copy:** "Consolation +$500" instead of "Job done" on a failure | Small clarity fix | XS | Done in this phase |

**Removed or simplified:**
- I dropped my own police and contract plan in favour of the approved specs: two designs for one feature is complexity.
- Perks are capped at five, each a tactic, not a stat.
- No new systems were added in Phase 7 beyond perks.

## Vertical slice

**The bank**, the first target, the demo target and the most tested (stealth, tools and scenario runs).

Before it's the quality bar, it needs:
- the police assault (#226);
- the job (#227);
- ceilings and lighting (K2, Phase 8);
- the K12 caption overlap fixed (Phase 8);
- a human solo and 4-player playtest (protocol in `docs/PLAYTEST_REPORT.md`).

## Human playtest protocol

It's in `docs/PLAYTEST_REPORT.md` (4 players × 3 heists on the bank, plus interviews). Add three questions:
- Did you look at civilians while casing, and did it change what you did?
- Did you pick a perk, and did it change how you played?
- Solo: did the bank feel fair?
