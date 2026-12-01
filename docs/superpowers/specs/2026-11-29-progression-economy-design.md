# Progression & economy — design

> Date: 2026-11-29 · Status: approved (the owner delegated design calls to the team lead; anything marked **[call]** can be overruled in review) · Issue #75 · Builds on the saboteur spec (objectives, the reveal) and the levels spec

## Intent

Give players a reason to play the next heist, and the one after that, without touching what makes a heist fun: the bluffing, the plan going wrong, the clutch escape. Progress is **cosmetic and social**. A rank-40 player wears a better mask; they don't drill faster. The most fun play (a convincing saboteur, a crew that improvises when the drill goes missing) should also pay best.

## Goals

- A **payout** after every heist: what you earned and why, shown on a summary screen after the reveal.
- **Crew rank** from XP: a visible number next to your name, which unlocks cosmetics as it goes up.
- **Unlocks** bought with cash, gated by rank: masks, outfit colours, van paints, tool skins.
- A **saved profile** (versioned, recovers from corruption), synced through Steam Cloud once Steam lands (M6).
- An **economy sheet** with target hours per unlock tier.

## Non-goals

- Gameplay upgrades: faster drills, bigger bags, extra health. Never. Anyone can join anyone's heist on equal terms.
- Real-money purchases or loot boxes.
- Server-side accounts or anti-cheat. Saves are local (and Steam Cloud). Since everything is cosmetic, cheating your own save only hurts your own bragging rights.
- Seasonal or battle-pass structures (post-launch, if ever).

## Anti-goals

- **Paying to grief.** No payout rewards throwing the heist as crew. The saboteur's payout is fixed by the win or loss, not by how much damage they did.
- **Rank as a matchmaking wall.** Rank never gates which jobs you can play or join.
- **A grind that changes how people play** (farming one objective, skipping the heist to cash out). The heist outcome dominates every payout.

## Approaches

| | Approach | Trade-offs |
|---|---|---|
| **A** | **Cash + XP**: cash buys unlocks, XP sets your rank, and rank gates which unlocks are for sale. | Two clear numbers. Cash makes heists feel like heists ("we made $12k"). Rank shows experience. Choosing what to buy is a small, pleasant decision. Two currencies to balance. |
| B | XP only: each rank grants a fixed reward. | The simplest to balance, but there's no choice: everyone unlocks the same things in the same order. |
| C | Cash only: rank is your lifetime cash. | One number, but a bad run makes your rank feel stuck, and spending lowers nothing. Confusing. |

**Picked: A [call].** Cash is the fantasy; rank is the experience; spending is the choice.

## Rules

### Payouts (host-authoritative, computed at the reveal)

Everything is computed by the host from the heist outcome and the reveal, then sent to each player. **Crew** = every player who isn't the saboteur.

| Line | Who | Amount |
|---|---|---|
| **Take** | crew, if the heist ESCAPED | `cash secured ÷ number of crew` (rounded down to $10). Crew who **escaped** get 100%; crew left behind, caught or tied get **50%** [call]. |
| **Objective** | crew | The objective's `payout` from `Objectives.POOL` if it was completed, whatever the outcome. |
| **Saboteur** | the saboteur | **Win: $6,000. Loss: $1,500** [call]. Fixed, so griefing harder doesn't pay more. |
| **Job done** | everyone still in the game at the end | $500 for playing it out (no saboteur, or a solo or duo heist, still pays). |
| **Leaver** | anyone who left before the end | **$0** and no XP. |

- **Cap**: a single heist pays at most **$25,000** per player [call]. That's well above a great bank run, so it only stops exploits.
- **Difficulty multipliers** come with the difficulty tiers (M9, #85). The spec reserves `× difficulty` on the take and the job-done lines.

### XP and crew rank

- **XP per heist** = `payout ÷ 10` + **100** for finishing + **150** for winning (crew who escaped, or the saboteur on a saboteur win).
- **Rank** `r` needs a lifetime XP of `500 × r^1.6`, rounded to 50. Rank 1 is 0 XP, and the cap is **rank 50** [call]. A few points on the curve: rank 2 ≈ 1,500, rank 10 ≈ 19,900, rank 25 ≈ 86,250, rank 50 ≈ 261,600.
- Rank shows next to your name (in-world label, HUD and results) as `[12]`.

### Unlocks

- Every unlock has an **id**, a **kind** (`mask`, `outfit`, `van`, `tool_skin`), a **price** in cash and a **minimum rank**.
- Bought from an **equip screen at staging** (a "Locker" button in the pause menu during staging). Owned items are equipped there, too.
- What you equip is sent to the host, which syncs it to everyone, so the others see your mask and outfit. Van paint is the **host's** choice (it's their van); tool skins are per player and only change how a tool looks in **your** hand and on **your** pickups.
- For now the art is programmer art (mask shape and colour, outfit tint, van tint, tool colour). The M7 character work (#68) replaces the meshes behind the same ids.

**Launch tree** (24 unlocks) [call]:

| Kind | Items (rank / price) |
|---|---|
| Masks (8) | Plain (1/free) · Clown (2/$2k) · Skull (5/$6k) · Fox (8/$10k) · Gold (14/$20k) · Mirror (20/$32k) · Neon (28/$45k) · Crown (40/$75k) |
| Outfit colours (8) | Charcoal (1/free) · Navy (1/free) · Olive (3/$1.5k) · Maroon (6/$4k) · White (10/$8k) · Camo (16/$15k) · Gold trim (24/$30k) · Holo (35/$60k) |
| Van paints (4) | White (1/free) · Black (4/$5k) · Flower power (12/$15k) · Armoured grey (30/$40k) |
| Tool skins (4) | Gold drill (18/$25k) · Rainbow laptop (22/$20k) · Chrome lockpicks (9/$8k) · Camo jammer (26/$22k) |

### Economy sheet (targets)

Assumptions: a heist takes ~12 minutes, so about **5 heists an hour**. A typical crew payout is about **$4–6k**, and a saboteur averages **~$3.5k** (a ~40% win rate).

| Milestone | Target playtime | XP / cash it implies |
|---|---|---|
| First unlock bought (Clown mask) | < 30 min | rank 2, $2k |
| Rank 10 | ~6 h | ~20k XP: ~675 XP/heist ($5k payout → 500, +100 finished, +~75 average win bonus), ~3,400 XP/h |
| Rank 25 | ~25 h | ~86k XP |
| Rank 50, the whole tree | ~75 h | ~262k XP; tree total ≈ $444k ≈ 90 heists of cash (~18 h). Cash outpaces rank, so **rank is the real gate** and players can always afford what they've just unlocked |

The tuning knobs (`PROGRESSION` constants in one file) are checked against this sheet by a unit test that simulates a 5-heists-an-hour player with average payouts and asserts each milestone lands within ±30% of its target hours.

### Save data

- One JSON file, `user://profile.json`:
  ```
  {"version": 1, "name": "", "xp": 0, "cash": 0, "owned": ["mask_plain", ...],
   "equipped": {"mask": "mask_plain", "outfit": "outfit_charcoal", "van": "van_white", "tool_skins": []},
   "stats": {"heists": 0, "escapes": 0, "saboteur_games": 0, "saboteur_wins": 0, "cash_total": 0, "objectives_done": 0}}
  ```
- **Versioned**: `migrate(data) -> data` steps from any older version up to the current one, with a test per step.
- **Robust**: written to `profile.json.tmp`, then renamed. A file that won't parse is moved to `profile.corrupt-<time>.json` and a fresh profile starts, with a warning on the main menu. Nothing crashes.
- Unknown ids (from an older or newer build) are kept but ignored.
- **Steam Cloud** (M6): the same file, synced through the Steam API when Steam is present. Nothing changes when it isn't.

### The summary screen

It comes after the reveal, on the results screen. Each player sees **their own** lines (Take, Objective, Saboteur, Job done, Total), XP gained with a rank bar, and "RANK UP → 12" when it happens, plus the crew's total take. Other players' payouts aren't shown individually [call]: comparing cuts is fun, but showing them would reveal objectives to everyone.

## Gear perks (#231, added 2026-11-29)

There's one perk slot. Perks are bought and equipped in the locker like cosmetics (kind `perk`), and the numbers live in `scripts/gameplay/perks.gd`. Each perk changes a tactic, not your power. Perks are public (`public_profile.perk`), so they're never a tell.

| Perk | Rank | Price | Effect |
|---|---|---|---|
| Soft soles | 3 | $3,000 | Your walk is heard 1.5 m away instead of 3 m. A sprint is as loud as ever |
| Cool head | 5 | $5,000 | Civilians' "!" meter fills 25% slower on you |
| Smooth talker | 7 | $7,000 | Casing: staff-only rooms draw half the suspicion |
| Quick hands | 11 | $12,000 | Picking up loot takes 70% of the time |
| Pack mule | 15 | $16,000 | Heavy loot: 3.7 m/s instead of 3.4 (the owner applies it to its own movement, like all movement) |

A second press in the locker takes a perk off. Perks can't change once a heist has started, and the host ignores ids it doesn't know.

**Balance:**
- A typical crew cut is about $2–6k a heist, so the first perk comes after 1 or 2 heists and the last after about 6 to 10 more.
- None changes payouts, detection by guards or cameras, or the saboteur's tasks.
- The biggest stealth effect, Soft soles, still leaves sprinting at 9 m, so it rewards patience rather than removing a risk.

## Loud balance (added 2026-11-30)

The question: does a 25-second smash-and-grab beat careful play? Measured on seed 0, Normal, solo, no saboteur (`tools/playtest.sh jewelry_heist bank_grab`), and with `Progression.payout()` for the per-hour sums (`test_loud_balance.gd` pins them).

**The score line (#322) already stops a lone smash-and-grab from counting as a win on every target.** The biggest single bag a solo can grab fast is far under each line: bank $1,000 drawer / $9,000 line, jewellers $2,000–5,000 jewels / $8,500, casino $8,000 cart / $10,500, depot $6,000 crate / $8,500, chemical $7,500 drum / $8,000, museum $5,000 / $12,000, marina $5,000 / $7,500. The one outlier is the mansion's $12,000 prize bag (line $10,000), but it sits behind the safe room's steel door and lasers upstairs: a drill job, not a smash. What was left was the *payout*: a short getaway still paid the half cut and the full $500, and every flat reward was paid whatever the heist's length, so short loops farmed best.

| | Before (main, b0cb3a3) | After |
|---|---|---|
| Jewellers smash (case by the back door, jewels to the van) | van gone 3.3 s after the alarm, ESCAPED short, **$1,500, +250 XP** | standing at the van: caught 4.2 s after the alarm (guards jog 5.4 m/s; the engine needs 5 s). With a pistol stashed by the van for a warning shot: van gone 5.8 s after the alarm, ESCAPED short, **$580, +75 XP** |
| Bank smash (break the office door, a drawer, sprint out) | drawer secured 3.8 s after the alarm, caught holding E at the van: FAILED, **$500, +150 XP** | caught 2.0 s after the alarm at the back door: FAILED, **$80, +25 XP** |

**Per hour** (assumed, not measured: a smash loop is ~45 s with the results and Play again; a careful solo jewellers run ~9 min with $9,000 secured, the job and no alarm): smash **$48k / 6.4k XP** an hour against careful **$88k / 10.5k XP** (before: smash $120k / 20k XP). Careful wins by about 2x on both, per heist by 20x.

The numbers:

- **Chases** (`guard.gd`): `CHASE_SPEED` **5.4 m/s** with the target in sight (was 4.0), `HUNT_SPEED` **4.0** with nobody in sight (a corner, a wall, smoke, past the 18 m `TRACK_RANGE`), patrols 2.2 and searches 3.0 unchanged. Before the assault a guard jogs after the nearest player **he can see** (rechecked every 0.15 s), and with nobody in sight still heads for the nearest one (he heard the alarm) at 4.0; during the assault he hunts where he lost you, as before. 5.4 is a jog: 1.2x a walk (4.5), so a walking player or a bag carrier (3.4; Pack mule 3.7) in view is caught, and a sprinter (7.0) gains 1.6 m/s: from catch range to 18 m in ~10.5 s in the open, at once round a corner. 4.0 out of sight is under a walk, so breaking line of sight buys distance even walking; a carrier out of sight (3.4) is still slowly caught, so heavy loot needs cover.
- **The flooded engine** (`heist.gd` `ENGINE_WARMUP`): **5 s** after the alarm on a real target before the van can leave; the hold stays 0.75 s (K10). Measured at the jewellers: the first guard reaches the van 4.2 s after the alarm, and a smash-and-grab reaches it at 2.4 s. 5 s puts that guard on a lone grabber; one crewmate at the van (or a stashed pistol: the warning shot's 4 s of cover) covers it. An alarm tripped deep inside costs nothing extra: it's over by the time you're out. 3 s (the first idea) would let the lone grabber leave before that guard (by arithmetic: 2.4 s + 0.75 s hold < 4.2 s). Tried and dropped: 8 s and 6 s with a solo player sprinting laps round the van instead (caught at the end of the lap both times: the guards cut inside). No flood when the crew already has the score and someone is in the green zone as the alarm rings (a late spot, or the saboteur's warning shot, as they climb in): an honest getaway isn't stranded. The saboteur's stall is separate: its 10 s start when it's pulled, so pulled during the flood it overlaps, pulled after it's a fresh 10 s (as it would be at any other moment); the van leaves when both are done. The assault starts with the engine running.
- **Payouts** (`progression.gd`): **Quiet job +25 %** of the cut for crew who win with no alarm ever (`QUIET_BONUS`); **short of the score: a quarter of the cut** (`SHORT_SHARE` 0.5 on top of the job-missed half; the label only says "a quarter" when that's the share); no quiet bonus for a face on the tapes, or after an alarm the tutorial called off; **everything but your cut pro rata under 120 s** (`FULL_PAY_TIME`): the $500 "Heist finished"/"Consolation", the objective, the job bonus, the saboteur's pay and the finishing and win XP, shown as "Heist finished (over in N s)". Your cut needs real loot, so it's never scaled. 120 s: a tenth of the ~12 min heist the economy sheet assumes, so only loops, busts and very fast runs feel it. Measuring it found two more loops it closes: the jewellers' 12 s gate cut completes "quiet entry" ($1,500, paid whatever the outcome), so a smash-and-grab that got itself caught still paid **$1,580** (observed); and a colluding crew could hand the saboteur a $6,000 win in 20 s. The quiet bonus (a quarter of the cut) is big enough to notice on the results screen but smaller than the job's $1,500, so the job still comes first.

With the objective as well (the smash's best case): smash $910 / +111 XP a loop, careful $14,750 / +1,725 XP; per hour $73k / 8.9k XP against $98k / 11.5k XP.

## Testing

- `test_loud_balance.gd`: the chase speeds against the player's, the flooded engine (prompt, banner, wait, practice, assault, the stall alongside), the quiet bonus, the short cut, the pro-rata flat rewards and the smash-versus-careful sums.
- `test_payouts.gd`: every line of the table, the cap, leavers, the rounding, solo and duo heists.
- `test_progression.gd`: the rank curve, rank-ups across several ranks at once, and the economy-sheet simulation.
- `test_profile.gd`: round-trip, migration, a corrupt file, unknown ids kept, the atomic write.
- `test_unlocks.gd`: buy (rank and cash checks, no double buy), equip only owned items, the free starters owned on a new profile, equipped cosmetics synced through the host.

## Open questions (tune after playtests)

- Is 50% of the take for caught crew too generous, or not enough consolation?
- Should the saboteur's win pay scale with the target's value (the casino vs. the jewelry store)? It's fixed for now.
