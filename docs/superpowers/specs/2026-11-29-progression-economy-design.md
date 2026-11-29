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

## Testing

- `test_payouts.gd`: every line of the table, the cap, leavers, the rounding, solo and duo heists.
- `test_progression.gd`: the rank curve, rank-ups across several ranks at once, and the economy-sheet simulation.
- `test_profile.gd`: round-trip, migration, a corrupt file, unknown ids kept, the atomic write.
- `test_unlocks.gd`: buy (rank and cash checks, no double buy), equip only owned items, the free starters owned on a new profile, equipped cosmetics synced through the host.

## Open questions (tune after playtests)

- Is 50% of the take for caught crew too generous, or not enough consolation?
- Should the saboteur's win pay scale with the target's value (the casino vs. the jewelry store)? It's fixed for now.
