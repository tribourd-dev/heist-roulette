# The job: one main objective per heist — design

> Date: 2026-11-29 · Status: approved (2026-11-29). Issue #227 (gameplay audit P5, `docs/audit/2026-11-29-gameplay-audit.md`). The owner chose the shape (jobs that change **where the crew goes**, four per level, half the take without it) and **approach A** (a `Job` node plus job items). Anything marked **[call]** is the author's proposal and can be overruled in review.

## Intent

Every run of a target is the same job today: "secure loot and leave". Layout variants only shift routes and bag values. **The job** gives each heist one specific thing to get, somewhere in the level the crew would otherwise skip. The same bank then sends the crew to different rooms on different nights.

The owner's answer to "what makes two runs different?" was **where the crew goes**. So every job is tied to a place: a room, a desk, a guard, a truck.

## Goals

- One **job** per real heist, picked from the layout seed (seed 0 always gets each level's first job).
- **Four jobs per level** (bank, jewelry store, casino, depot), each in a different part of the level.
- The **brief and job board** name the job and where it is. Everyone sees it, the saboteur included.
- Most jobs are a **job item** carried out and secured in the van. A few are an **action** done at a place.
- **Payout:** escaping with the job done pays the full take plus a job bonus. Escaping without it is still a crew win, at **half the take**.

## Non-goals

- The audit's optional **bonus target** on top of the main job. That comes later, once the main job feels right.
- New win or lose conditions. The crew still wins by escaping, and the saboteur's conditions are unchanged.
- New objectives (Loyal or Chaos) about the job. Possible later; not in this issue.
- New art. Job items are greybox props with a gold outline or label, like other loot.
- A job in the tutorial or the practice warehouse **[call]**.

## Anti-goals

- **A job that's just more loot in the same room.** If it doesn't change the route, it misses the point. (The bank's deposit box sits in the vault deliberately, as the one "classic" job; the other three go elsewhere.)
- **A job that can be lost for good by accident and silently.** If it fails, it says so on the banner ("The Star cracked: the job is off").
- **Hidden information.** The job is public. It never hints at roles.

## Approaches (chosen by the owner)

| | Approach | Trade-offs |
|---|---|---|
| **A** | **A `Job` node plus job items.** Each level lists its four jobs (`Level.jobs()`). `Job` picks one from the seed, places the item or action spot, shows it in the brief, and reports at the reveal whether it was done. Job items are ordinary carryables. | Carrying, throwing, dropping, handing over and securing in the van already work. One new node, one new carryable kind, a list per level. |
| B | Jobs as entries in the existing objectives system. | Reuses objective tracking, but objectives are secret and per player while the job is public and team-wide. It bends that system out of shape. |

**Picked: A (owner).**

## Rules

### Picking and showing the job

- When the level is built, `Job` picks `Level.jobs()[index]` from the layout seed: `index = 0` on seed 0, otherwise a hash of the seed modulo the count **[call]**. Every peer builds the level from the same seed, so every peer gets the same job. The pick happens at build time, not at `start_heist`, so the brief can show it at staging. Play again re-rolls the seed, and with it the job.
- The brief (`heist.brief()`, shown at staging and on the van's job board) gains a first line: **"THE JOB: the manager's ledger, security office"** (translated where shown, like every brief line).
- During the heist, the HUD's top-right stats block (#225) adds a line: "Job: ✗" or "Job: ✓" once it's secured or done.
- The results screen adds "The job: the manager's ledger ✓/✗" next to the take.

### Job items

- A job item is a **loot bag with `job := true`** (`loot_bag.gd`) **[call]**. Usually it's a **light** bag (one hand, no slowdown, like jewelry) worth $0. The marked crate and the Star's case bag are the exceptions: they carry value.
- It starts at the job's spot, which may sit behind the level's normal obstacles (a locked office, the vault, a keycard door, lasers). It can be picked up, carried, handed over, dropped and thrown like loot.
- **Secured** the moment its carrier brings it into the green zone, exactly like loot bags (`heist.gd _secure`). Event `job_done` {by, job}.
- Play again puts it back.

### Job actions

- An action is a hold-E interaction at a place. `Job` is an interaction provider, like the obstacles. When the hold finishes, the job is done (event `job_done`) and stays done even if the crew leaves without carrying anything.

### The jobs (placeholder names; the builder confirms spots against the layouts)

| Level | Job | Where | Kind |
|---|---|---|---|
| Bank | **The marked deposit box** | vault | item |
| Bank | **The manager's ledger** | security office desk | item |
| Bank | **Bearer bonds** | behind the teller counter, under the hall camera | item |
| Bank | **The vault key card** | on the antechamber guard: frisk him while he's out cold or held up | action → item |
| Jewelry | **The tiara** | stock room | item |
| Jewelry | **The client list** | manager's office | item |
| Jewelry | **The Star** | one marked display case: cut it, don't smash it | item (from the case) |
| Jewelry | **The courier's package** | outside the front door, on the east side street | item |
| Casino | **Chip plates** | count room cart (past the lasers) | item |
| Casino | **The high-roller's marker** | staff room locker | item |
| Casino | **The cage ledger** | cash cage | item |
| Casino | **The rigged deck** | security office | item |
| Depot | **The marked crate** | in the loaded truck | item (one of its crates) |
| Depot | **The route manifest** | office | item |
| Depot | **The driver's keys** | break room | item |
| Depot | **The GPS tracker** | pull it from the gate booth before you leave | action |

Special cases:
- **The vault key card:** frisking (F, `Takedowns`, kind `frisk`) works on civilians today; this job extends it to that one guard when he's out cold or surrendered. The frisk drops the key card as a job item at his feet.
- **The key card and the driver's keys are prizes to carry out. They don't open anything [call]:** the vault still needs the drill or the teller, and the truck its doors or the driver, so the tool gates stay as they are.
- **The Star:** the marked case looks different (a gold label). Cutting it (glass cutter) gives its jewelry bag *and* the Star. Smashing it cracks the Star: the job fails at once, with a banner line "The Star cracked: the job is off" and event `job_lost`.
- **The marked crate:** one of the loaded truck's crates is *also* the job item. It stays a heavy crate that counts as loot (its cash goes into the take), with a job flag and a gold label **[call]**. Carrying the heavy one out is the risk.
- Each level's four jobs keep working with its layout variants. Spots go through `Level._m()` for mirrored layouts.

### Payout

In `progression.gd` **[call]**:
- If the job was done, the take is as today, plus a **job bonus** line: `JOB_BONUS := 1500`, scaled by the tier's payout multiplier, for every crew member who escaped.
- If the job wasn't done, the take is halved: a line "Your cut (the job wasn't done: half)". `JOB_MISSED_SHARE := 0.5`, applied before the tape and hired-help lines. It **multiplies** with "left behind: half", so a left-behind player on a missed job gets a quarter **[call]**.
- The job bonus goes only to crew who escaped **[call]**.
- The saboteur's payout is unchanged.
- **Name clash:** the existing **"Job done"** line (`JOB_DONE`, $500 that every player gets for finishing a heist) would read like "the job was done". It becomes **"Heist finished"** **[call]**. The constant and amount stay; only the label changes, and its translations are updated.

### The saboteur

The job is public, so the saboteur knows it too. Working against it is deniable: drop or throw the item somewhere awkward, smash the Star's case, walk the crew the wrong way. New sabotage task suggestions (untracked) **[call]**: "Make sure the job doesn't make it to the van."

### Sync and events

- Synced on `Job`: `job_id` and `done: bool`. On the job item: the usual carryable state.
- Events:
  - `job_done` {by, job}: a chime, at the van or the action spot.
  - `job_lost` {job}: a crack, at the case.
  - Each gets an `Sfx.EVENTS` entry; `job_done` also gets an objective-tracker fact for later objectives.
- Telemetry (opt-in heist stats, `docs/privacy.md`): the job id and whether it was done go into the heist outcome event. This is outcome analytics only, already covered by the consent.

## Testing

- **Unit:**
  - the pick is deterministic per seed, and seed 0 gets job 0;
  - each real level lists exactly 4 jobs, and every spot is on the navmesh and inside the level, also when mirrored;
  - securing the job item sets `done`, and escaping without it halves the take;
  - each action job completes on its hold;
  - frisking the guard drops the key card;
  - smashing the Star's case loses the job, and cutting it gives the Star;
  - the payout lines, and the "Heist finished" label;
  - Play again resets everything.
- **Scripted run** (the playtest runner's scenarios or a dev flag, the builder's call): one heist per level on a seed for each job reaches the job's spot and completes it.
- **Human playtest** (not for Claude): do the jobs actually change the route, and is half the take the right stake?

## Left to the builder

- Exact spots per job, checked against each layout and its variants.
- The HUD and results wording within the lines above. The usual i18n rules apply to every new string.
- Whether the bank's "bearer bonds" spot under the hall camera needs anything extra to be fair while casing. Unmasked players can't pick up loot today; the same applies.
