# Robbery extras: tapes, negotiation, mobile phones, hired help, surprises — design

> Date: 2026-11-29 · Status: approved. The owner asked for "everything from the list that you think is meaningful to the game" and delegated the details; anything marked **[call]** can be overruled in review. · Builds on the casing, takedowns and weapons specs. Issues #203–#207.

## Intent

Make the choices a real crew faces cost something. Casing unmasked leaves your face on tape. Hostages are leverage you can spend. Cutting the pay phone isn't the end of it. Hiring help before the job costs a share of the take. And no two runs of the same target play the same.

Not in this batch: **staff disguises** [call]. The keycard cloner and casing already cover "walk where you shouldn't", and a disguise needs uniform art to read.

## 1. Security tapes (#203)

- While the cameras are on and not jammed, a camera that sees an **unmasked** player (in its cone, line of sight, no smoke) records their face. The host keeps `heist.taped_ids` (synced). Masks hide faces: masked players are never recorded.
- Every target except the training warehouse has a **tape recorder** (`obstacles/tape_recorder.gd`) by the security panel, in the staff-only area. Hold E 2.5 s: "Take the security tapes". After that nothing more is recorded, and the list is cleared. Event `tapes_taken {by}`.
- Turning the cameras off at the panel stops new recordings but doesn't erase old ones.
- **Cost:** a crew member whose face is still on tape when the crew escapes loses **half their cut** of the take (payout line "Your face is on the security tapes"). If the heist fails, nothing changes. The saboteur's payout doesn't change.
- HUD: "Your face is on the security tapes" while you're taped.
- Loyal objective `tape_thief`: "Take the security tapes." ($1,500). Sabotage task: "Make sure the security tapes stay behind."

## 2. Hostage negotiation (#204)

- During the alarm, **drag a tied civilian out of the building** (onto the street, z > 1) and leave them there: they're **released** to the police. Each release adds **+15 s** to the police timer. A released civilian leaves the level until Play again. If they had bought time in the hostage area, that bonus stays.
- **The negotiator:** 15 s after the alarm, if anyone is tied up, the police negotiator makes a demand: "Release a hostage within 30 s". Meet it (any release) and the release earns **+25 s** instead of +15. Ignore it and the police storm sooner: **−15 s**. While hostages remain, a new demand comes 30 s after the last one ends. HUD banner: "NEGOTIATOR: release a hostage (0:25), or they move in early".
- Lives in `scripts/gameplay/negotiation.gd` (created by heist.gd). The training level has no negotiator.
- Events `hostage_released {by, civilian, demanded}`, `demand_made`, `demand_failed`. Loyal objective `deal_maker`: "Release a hostage the negotiator asked for." ($2,000). Sabotage task: "Let the negotiator's deadline run out."

## 3. Mobile phones (#205)

- Each real target has **one** civilian with a mobile phone, picked from the layout seed (every peer agrees; players don't know who).
- When the phone carrier fills their witness meter while the crew is sneaking, they **call on the spot** instead of running to a guard or the pay phone ("CALLING…", 4 s, same head start as the pay phone). Grab them or take them down to stop it.
- A carrier who is **tied up and not frisked** sneaks a call once nobody from the crew has been within 4 m of them for **12 s** (the same 4 s call, "CALLING…").
- **Frisk:** F on a tied, held or out-cold civilian, empty hands, 1 s: "Frisk them". It takes the phone if they have one ("Took a phone" or "Nothing on them"). Event `frisked {by, civilian, found}`.
- Loyal objective `pickpocket`: "Find the phone on a hostage." ($1,500). Sabotage task: "Leave the phone on a hostage."

## 4. Planning board: hired help (#206)

- A second board on the van, during staging: the host toggles hires with E. Each hire costs a share of the **take** (taken before it's split), so nobody's saved cash is touched:
  - **Inside man**, 15%: the office or staff door starts unlocked. (Bank, jewelry, casino; the depot has no such door.)
  - **Phone tap**, 5%: the pay phone starts cut.
  - **Cleaner**, 10%: the tapes are taken care of, so nothing is recorded.
- The brief lists the hires. Shares add up, to 30% at most. Payout line "Hired help". A failed heist costs nothing. Hires reset when the target changes.
- Lives in `scripts/gameplay/planning.gd`. Not in the tutorial or the training level.

## 5. Mid-heist surprises (#207)

- One surprise per real heist **[call]**, picked at random when the heist starts, and fired between 45 and 120 s into it while the crew is still sneaking. If the alarm is already on, it's skipped. Banner for 6 s, then a HUD line while it lasts.
  - **Patrol car** (30 s): "A patrol car is cruising past." If the alarm goes off during it, the police arrive in half the usual time.
  - **Power flicker** (15 s): "Power flicker: the cameras are down." Every camera goes dark, like the jammer. (Replaces a planned "cash delivery" bag: an extra hidden loot item on every level would have shifted loot counts and the most-valuable-bag objective.)
  - **Shift change** (20 s): "Shift change: the guards are distracted." Guards build suspicion at half rate.
- Lives in `scripts/gameplay/surprises.gd`. Events `surprise {id}`. Off for dev runs and the tutorial (they need fixed timing).

## Testing

One GUT file per feature (`test_tapes.gd`, `test_negotiation.gd`, `test_mobile_phones.gd`, `test_planning.gd`, `test_surprises.gd`) for the rules above. The existing dev runs and smoke tests stay green.

## Open questions (playtests)

- Is half your cut for a taped face too harsh, or too soft to make casing feel risky?
- Do negotiator demands come too often for a short police timer (Hard)?
- Should hired help be visible to the whole crew in the role reveal, as a hint against a saboteur host?
